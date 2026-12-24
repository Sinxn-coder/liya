"""Free3 corrective skin layers and non-exported Blender animator controls."""
from math import pi
import bpy
from mathutils import Vector

SEGMENTS = {"UpperArm":"LowerArm","LowerArm":"Hand","UpperLeg":"LowerLeg","LowerLeg":"Foot"}

def smooth(t: float) -> float:
    s=min(1.,max(0.,t))
    return s*s*(3.-2.*s)

def refine(rig: bpy.types.Object,body:bpy.types.Object) -> None:
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode="EDIT")
    bones=rig.data.edit_bones
    helpers=rig.data.collections.new("Deform | roll and hinge")
    for side in "LR":
        for segment,end in SEGMENTS.items():
            prefix=f"J_Bip_{side}_"
            b=bones[prefix+segment]
            target=bones[prefix+end]
            b.tail=target.head
            for mode in (("Roll","Hinge") if segment.startswith("Lower") else ("Roll",)):
                h=bones.new(f"DEF_{side}_{segment}_{mode}")
                h.head,h.tail,h.roll=b.head,b.tail,b.roll
                h.parent=b if mode=="Roll" else b.parent
                helpers.assign(h)
    bpy.ops.object.mode_set(mode="OBJECT")
    helpers.is_visible=False
    groups=body.vertex_groups
    spans={}
    hinges=[]
    for side in "LR":
        for segment,end in SEGMENTS.items():
            name=f"J_Bip_{side}_{segment}"
            bone=rig.data.bones[name]
            aux=f"DEF_{side}_{segment}_Roll"
            group=groups.new(name=aux)
            axis=bone.tail_local-bone.head_local
            spans[groups[name].index]=(group.index,bone.head_local.copy(),axis/axis.length_squared)
            # Subtract part of axial rotation proximally. Preserve swing completely.
            pose=rig.pose.bones[aux]
            pose.rotation_mode="XYZ"
            drv=pose.driver_add("rotation_euler",1).driver
            var=drv.variables.new()
            var.type="TRANSFORMS"
            var.name="roll"
            tgt=var.targets[0]
            tgt.id=rig
            tgt.bone_target=name
            tgt.transform_type="ROT_Y"
            tgt.transform_space="LOCAL_SPACE"
            tgt.rotation_mode="SWING_TWIST_Y"
            drv.expression="-0.72*roll"
            if segment.startswith("Lower"):
                name2=f"DEF_{side}_{segment}_Hinge"
                h=groups.new(name=name2)
                hinges.append((h.index,groups[bone.parent.name].index,groups[name].index,
                               bone.head_local.copy(),axis.normalized(),.055 if end=="Hand" else .078))
                c=rig.pose.bones[name2].constraints.new("COPY_ROTATION")
                c.target=rig
                c.subtarget=name
                c.owner_space="LOCAL"
                c.target_space="LOCAL"
                c.influence=.5
    transform=rig.matrix_world.inverted()@body.matrix_world
    counts={i:0 for i in range(len(groups))}
    for v in body.data.vertices:
        p=transform@v.co
        row={g.group:g.weight for g in v.groups if g.weight>.00001}
        original=list(row)
        for gid,upper,lower,origin,axis,radius in hinges:
            portion=row.get(upper,0)+row.get(lower,0)
            if portion<.52:
                continue
            blend=.56*smooth(1.-abs((p-origin).dot(axis))/radius)
            if blend>0:
                row[gid]=portion*blend
                for i in (upper,lower):
                    if i in row:
                        row[i]*=1.-blend
        for i in original:
            if i not in spans:
                continue
            gid,start,axis=spans[i]
            fraction=(p-start).dot(axis)
            blend=.84*smooth((.90-fraction)/.82)
            if blend>.001:
                row[gid]=row[i]*blend
                row[i]*=1.-blend
        strongest=sorted(row,key=row.get,reverse=True)[:4]
        total=sum(row[i] for i in strongest)
        assert total>.5
        for i in original:
            if i not in strongest:
                groups[i].remove([v.index])
        for i in strongest:
            groups[i].add([v.index],row[i]/total,"REPLACE")
            counts[i]+=1
    for g in groups:
        if g.name.startswith("DEF_"):
            print("Skin",g.name,counts[g.index])
            assert counts[g.index]>20
    assert all(abs(sum(g.weight for g in v.groups)-1)<.0001 and
               sum(g.weight>.00001 for g in v.groups)<=4 for v in body.data.vertices)
    for mod in body.modifiers:
        if mod.type=="ARMATURE":
            mod.use_deform_preserve_volume=True

def controls(rig:bpy.types.Object) -> None:
    """Place effectors and poles at the current action. FK remains the default."""
    ctx=bpy.context
    ctx.view_layer.objects.active=rig
    ctx.view_layer.update()
    controls=rig.data.collections.new("Animator | IK and poles")
    pairs=[]
    for side in "LR":
        prefix="J_Bip_"+side+"_"
        for joint,end in [("LowerArm","Hand"),("LowerLeg","Foot")]:
            middle=rig.pose.bones[prefix+joint]
            upper=middle.parent
            a,b,c=upper.head.copy(),middle.head.copy(),rig.pose.bones[prefix+end].head.copy()
            normal=b-a-(b-a).project(c-a)
            if normal.length<.0001:
                normal=Vector((0,-1,0))
            pole=b+normal.normalized()*.35
            pairs.append((prefix+joint,side+"_"+end,c,pole,upper.matrix.copy(),middle.matrix.copy()))
    bpy.ops.object.mode_set(mode="EDIT")
    for _,label,c,pole,_,_ in pairs:
        for tag,p in [("IK_",c),("Pole_",pole)]:
            bone=rig.data.edit_bones.new(tag+label)
            bone.use_deform=False
            bone.head=p
            bone.tail=p+Vector((0,0,.084))
            bone.color.palette="THEME04" if tag=="IK_" else "THEME03"
            controls.assign(bone)
    bpy.ops.object.mode_set(mode="OBJECT")
    for name,label,c,pole,upper,mid in pairs:
        target=rig.pose.bones["IK_"+label]
        target["IK"]=1.
        target.id_properties_ui("IK").update(min=0.,max=1.,description="Blend from action FK to target IK")
        joint=rig.pose.bones[name]
        ik=joint.constraints.new("IK")
        ik.name="Two link "+label
        ik.target=ik.pole_target=rig
        ik.subtarget=target.name
        ik.pole_subtarget="Pole_"+label
        ik.use_stretch=False
        ik.chain_count=2
        # Calibrate the pole roll to the bind axes in this pose.
        ctx.view_layer.update()
        ref=joint.parent.matrix.to_3x3()
        delta=(ref.inverted()@upper.to_3x3()).to_quaternion().to_swing_twist("Y")[1]
        best=(float("inf"),0.)
        for step in (pi/8,pi/64,pi/512,pi/4096):
            center=best[1]
            for i in range(-8,9):
                angle=(center+i*step+pi)%(2*pi)-pi
                ik.pole_angle=angle
                ctx.view_layer.update()
                err=(joint.head-mid.translation).length+(joint.tail-c).length
                if err<best[0]:
                    best=(err,angle)
        ik.pole_angle=best[1]
        print("IK calibration",label,round(best[0]*1000,2),"mm")
        d=ik.driver_add("influence").driver
        variable=d.variables.new()
        variable.name="mix"
        variable.targets[0].id=rig
        variable.targets[0].data_path=target.path_from_id()+'["IK"]'
        d.expression="mix"
        target["IK"]=0.
        rig.update_tag()
        ctx.view_layer.update()
    rig.show_in_front=True
    rig.data.display_type="OCTAHEDRAL"
