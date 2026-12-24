"""Blender refine the reviewed avatar in bind pose. Keep the original UVs and rig."""
from math import exp, sin
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector


def articulate(rig: bpy.types.Object, body: bpy.types.Object) -> None:
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones
    for side in ("L","R"):
        prefix = f"J_Bip_{side}_"
        wrist = bones[prefix+"Hand"]
        palm = bones.new(prefix+"Midcarpal")
        palm.parent = wrist
        palm.tail = bones[prefix+"Middle1"].head
        palm.head = wrist.head.lerp(palm.tail,.24)
        for digit in ("Index","Middle","Ring","Little","Thumb"):
            finger = bones[prefix+digit+"1"]
            finger.use_connect = False
            if digit=="Thumb":
                finger.parent = palm
                continue
            metacarpal = bones.new(prefix+digit+"Metacarpal")
            metacarpal.parent = palm
            metacarpal.head = palm.head.lerp(finger.head,.16)
            metacarpal.tail = finger.head
            finger.parent = metacarpal
    bpy.ops.object.mode_set(mode="OBJECT")
    for side in ("L","R"):
        prefix = f"J_Bip_{side}_"
        source = body.vertex_groups[prefix+"Hand"]
        dest = body.vertex_groups.new(name=prefix+"Midcarpal")
        palm = rig.data.bones[dest.name]
        axis = (palm.tail_local-palm.head_local).normalized()
        transform = rig.matrix_world.inverted() @ body.matrix_world
        digits = ("Index","Middle","Ring","Little")
        rays = [rig.data.bones[prefix+d+"Metacarpal"] for d in digits]
        groups = [body.vertex_groups.new(name=r.name) for r in rays]
        count = 0
        for v in body.data.vertices:
            weight = next((g.weight for g in v.groups if g.group==source.index),0.)
            if weight<.00001:
                continue
            d = (transform @ v.co-palm.head_local).dot(axis)
            t = min(1.,max(0.,.5+d/.036))
            amount = t*t*(3-2*t)
            if amount>0:
                point = transform @ v.co
                distances = [(point-r.tail_local).cross(axis).length for r in rays]
                ids = sorted(range(4),key=distances.__getitem__)[:2]
                spread = max(0.,min(1.,(d-.005)/.031))
                share = spread*spread*(3-2*spread)*max(0.,min(1.,(.037-distances[ids[0]])/.017))
                mix = [exp(-.5*(distances[i]/.009)**2) for i in ids]
                for i,q in zip(ids,mix):
                    if share>0:
                        groups[i].add([v.index],weight*amount*share*q/sum(mix),"REPLACE")
                dest.add([v.index],weight*amount*(1-share),"REPLACE")
                source.add([v.index],weight*(1-amount),"REPLACE")
                count += 1
        print(dest.name,tuple(palm.head_local),count)
        assert count>50


def refine(rig: bpy.types.Object, output: Path) -> None:
    body = next(o for o in bpy.context.scene.objects if o.type=="MESH" and o.name=="Body")
    mesh = body.data
    skin = next(i for i,m in enumerate(mesh.materials) if "Body_00_SKIN" in m.name)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    from body_form import silhouette
    top = next(i for i,m in enumerate(mesh.materials) if "Tops" in m.name)
    shorts = next(i for i,m in enumerate(mesh.materials) if "Onepiece" in m.name)
    # Coincident UV borders on the shins need identical skin weights and
    # normals when the knees turn outwards. Keep UVs on their face corners.
    legs = [v for v in bm.verts if .18<v.co.z<.685 and v.link_faces
            and all(f.material_index==skin for f in v.link_faces)]
    bmesh.ops.remove_doubles(bm,verts=legs,dist=.000025)
    silhouette(bm,top,shorts)
    from sleeves import tailor
    tailor(bm,body,top)
    def hand(v: bmesh.types.BMVert) -> bool:
        return abs(v.co.x)>.534 and 1.19<v.co.z<1.31
    # Imported UV islands have duplicate boundary vertices. Weld them before
    # subdivision so skinning cannot pull the palm apart along texture seams.
    bmesh.ops.remove_doubles(bm,verts=[v for v in bm.verts if hand(v) and
        all(f.material_index==skin for f in v.link_faces)],dist=.000025)
    original = len(bm.verts)
    for iteration in range(2):
        edges = [e for e in bm.edges if all(hand(v) for v in e.verts)
                 and all(f.material_index==skin for f in e.link_faces)]
        if not edges:
            raise ValueError("Missing hand region")
        bmesh.ops.subdivide_edges(bm,edges=edges,cuts=1,use_grid_fill=True)
        active = [v for v in bm.verts if hand(v) and v.is_manifold and
                  all(f.material_index==skin for f in v.link_faces)]
        layer = bm.verts.layers.deform.active
        for _ in range(2):
            bmesh.ops.smooth_vert(bm,verts=active,factor=.14,use_axis_x=True,use_axis_y=True,use_axis_z=True)
            # Diffuse along mesh edges only, never across adjacent fingers.
            weights = []
            for v in active:
                values = {k:w*.66 for k,w in v[layer].items()}
                for e in v.link_edges:
                    for k,w in e.other_vert(v)[layer].items():
                        values[k] = values.get(k,0)+.34*w/len(v.link_edges)
                best = sorted(values.items(),key=lambda item:-item[1])[:4]
                total = sum(w for _,w in best)
                weights.append([(k,w/total) for k,w in best if w>.00001])
            for v,items in zip(active,weights):
                v[layer].clear()
                for k,w in items:
                    v[layer][k] = w
    # Add loops across the knee and ankle and blend skin weights only
    # along connected skin. Keep the original sole height and toe lengths.
    def bending(v: bmesh.types.BMVert) -> bool:
        return abs(v.co.z-.501)<.094 or .043<v.co.z<.151
    edges = [e for e in bm.edges if all(bending(v) for v in e.verts)
             and all(f.material_index==skin for f in e.link_faces)]
    bmesh.ops.subdivide_edges(bm,edges=edges,cuts=2,use_grid_fill=True)
    joints = [v for v in bm.verts if bending(v) and v.is_manifold and
              all(f.material_index==skin for f in v.link_faces)]
    bmesh.ops.smooth_vert(bm,verts=joints,factor=.16,use_axis_x=True,use_axis_y=True,use_axis_z=False)
    for _ in range(3):
        updates = []
        for v in joints:
            values = {k:w*.58 for k,w in v[layer].items()}
            for edge in v.link_edges:
                for k,w in edge.other_vert(v)[layer].items():
                    values[k] = values.get(k,0)+.42*w/len(v.link_edges)
            updates.append(sorted(values.items(),key=lambda pair:-pair[1])[:4])
        for v,items in zip(joints,updates):
            total = sum(w for _,w in items)
            if total>0:
                v[layer].clear()
                for k,w in items:
                    v[layer][k] = w/total
    print("Leg bend vertices",len(joints))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    print("Body vertices",original,len(mesh.vertices))
    color = mesh.color_attributes.new(name="SkinDetail",type="FLOAT_COLOR",domain="POINT")
    mesh.color_attributes.active_color = color
    # Rest coordinates in millimetres give both hands the same anatomical landmarks.
    fingers = [(6,609,642,662,686),(23,610,647,669,694),(39,609,643,663,686),(54,604,636,654,673)]
    def bell(x: float) -> float:
        return exp(-x*x)
    for v in mesh.vertices:
        x,y,z = abs(v.co.x)*1000,v.co.z*1000,-v.co.y*1000
        tint = Vector((1,1,1))
        if x>535 and 1210<y<1295:
            back = max(0.,min(1.,v.normal.z*1.55))
            palm = max(0.,min(1.,-v.normal.z*1.6))
            center,base,mid,end,tip = min(fingers,key=lambda d:abs(d[0]-z))
            thumb = z<0 and x<624
            if thumb:
                x,z = 574+(x-574)*.79-(z+16)*.613, (x-574)*.613+(z+16)*.79
                center,base,mid,end,tip = 0,557,580,613,635
            lateral = z-center
            warmth = .16+.30*palm+.42*bell((tip-x)/13)+.4*bell((x-base)/8)
            crease = 0.
            for pivot in (base,mid,end):
                t = x-pivot-.034*lateral*lateral
                warmth += .32*bell(t/4.2)
                crease += (.23*palm+.12*back)*(bell(t/1.1)+.48*bell((t-2)/.72))
            if x<605 and not thumb:
                crease += palm*.14*(bell((x-589+.13*(z-26))/1.35)+bell((x-578-.008*(z-12)**2)/1.2))
            nail = back*max(0.,min(1.,(1.15-((x-tip+8)/6.6)**4-(lateral/4.65)**4)*3))
            # Painted gradients in linear colour. Gentle blush at finger pads
            # and knuckles, translucent rose nail beds with a small ivory glint.
            blush=bell((tip-x)/15)+.39*bell((mid-x)/7)+.24*palm
            shade=Vector((1.,.99,.991))-Vector((.002,.056,.035))*warmth
            shade-=Vector((0.,.095,.056))*blush
            polish=Vector((1.,.683,.728))
            crescent=bell((x-tip+3)/1.65)*.66+.24*bell((x-tip+12)/2.2)
            glint=bell((x-tip+7)/2.65)*bell((lateral+1.25)/1.1)
            polish=polish.lerp(Vector((1.,.979,.956)),min(1.,crescent+glint*.92))
            shade=shade.lerp(polish,nail)
            shade*=1.-crease*.048-.011*(1.-abs(v.normal.z))
            tint = tint.lerp(shade,min(1.,max(0.,(abs(v.co.x)*1000-535)/32)))
        if v.co.z<.142:
            welt = bell((v.co.z-.137)/.0028)
            stripe = bell((v.co.z-.126)/.0018)+.7*bell((v.co.z-.12)/.0015)
            knit = .05*bell((v.co.z-.1)/.027)
            tint = Vector((.985,.952,.935))*(1-knit-.09*welt)
            tint -= Vector((.045,.46,.33))*stripe
        color.data[v.index].color = (*tint,1.)
    material = mesh.materials[skin]
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    base_input = next(n for n in nodes if n.type=="BSDF_PRINCIPLED").inputs["Base Color"]
    attr = nodes.new("ShaderNodeVertexColor")
    attr.layer_name = color.name
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1
    if base_input.is_linked:
        links.new(base_input.links[0].from_socket,mix.inputs[1])
    links.new(attr.outputs[0],mix.inputs[2])
    links.new(mix.outputs[0],base_input)
    articulate(rig,body)
    from articulation import refine as refine_joints
    refine_joints(rig,body)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(output/"HandSkin.glb"),use_selection=True,export_animations=False,
        export_materials="PLACEHOLDER",export_vertex_color="ACTIVE",export_all_vertex_colors=True,export_format="GLB")
