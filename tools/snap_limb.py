"""Blender Text Editor. Select an IK_ control in Pose Mode and Run Script.

Choose an action first. This keys the current frame and the previous blend
value one frame earlier. Run on a copy if you want to preserve the take.
"""
from math import pi
import bpy
from mathutils import Vector


def refresh(rig: bpy.types.Object) -> None:
    rig.update_tag()
    bpy.context.view_layer.update()


def switch(rig: bpy.types.Object, label: str, key: bool = True) -> float:
    """Match one two-link limb. Return maximum joint displacement in metres."""
    if label not in ("L_Hand","R_Hand","L_Foot","R_Foot"):
        raise ValueError("Select an IK hand or foot target")
    frame=bpy.context.scene.frame_current
    bones=rig.pose.bones
    target=bones["IK_"+label]
    pole=bones["Pole_"+label]
    middle=bones["J_Bip_"+label[0]+("_LowerArm" if label.endswith("Hand") else "_LowerLeg")]
    upper=middle.parent
    constraint=middle.constraints["Two link "+label]
    refresh(rig)
    before=[b.matrix.copy() for b in (upper,middle)]
    a,b,c=upper.head.copy(),middle.head.copy(),middle.tail.copy()
    if (c-a).length<.001:
        raise ValueError("Degenerate limb")
    enable=target["IK"]<.5
    old=target["IK"]
    old_angle=constraint.pole_angle
    old_ctrl=(target.matrix.copy(),pole.matrix.copy())

    def mismatch() -> float:
        return max((middle.head-b).length,(middle.tail-c).length)

    if enable:
        normal=(b-a)-(b-a).project(c-a)
        if normal.length<.0001:
            normal=Vector((0.,-1.,0.)) if label.endswith("Hand") else Vector((0.,1.,0.))
        target.location=target.bone.matrix_local.inverted()@c
        pole.location=pole.bone.matrix_local.inverted()@(b+normal.normalized()*.35)
        target["IK"]=1.
        refresh(rig)
        best=(mismatch(),old_angle)
        # Correct the rotation of the bend plane in rig coordinates.
        for step in (pi/8,pi/64,pi/512,pi/4096):
            if best[0]<.000035:
                break
            center=best[1]
            for i in range(-8,9):
                angle=(center+i*step+pi)%(2*pi)-pi
                constraint.pole_angle=angle
                refresh(rig)
                best=min(best,(mismatch(),angle))
        constraint.pole_angle=best[1]
        refresh(rig)
    else:
        target["IK"]=0.
        refresh(rig)
        for bone,matrix in zip((upper,middle),before):
            bone.matrix=matrix
            refresh(rig)
    error=mismatch()
    if error>.001:
        target["IK"]=old
        constraint.pole_angle=old_angle
        target.matrix,pole.matrix=old_ctrl
        refresh(rig)
        raise ValueError(f"Switch cancelled, residual {error*1000:.2f} mm")
    if key:
        # Insert the old blend first so a distant preceding key cannot
        # unintentionally start fading an entire section of the action.
        target["IK"]=old
        target.keyframe_insert(data_path='["IK"]',frame=frame-1)
        target["IK"]=float(enable)
        target.keyframe_insert(data_path='["IK"]',frame=frame)
        if enable:
            for control in (target,pole):
                control.keyframe_insert(data_path="location",frame=frame)
            constraint.pole_angle=old_angle
            constraint.keyframe_insert(data_path="pole_angle",frame=frame-1)
            constraint.pole_angle=best[1]
            constraint.keyframe_insert(data_path="pole_angle",frame=frame)
        else:
            for joint in (upper,middle):
                joint.keyframe_insert(data_path="rotation_quaternion",frame=frame)
        refresh(rig)
    return error


if __name__=="__main__":
    selected=bpy.context.active_pose_bone
    if selected is None or not selected.name.startswith("IK_"):
        raise ValueError("In Pose Mode select IK_L_Hand, IK_R_Hand, IK_L_Foot or IK_R_Foot")
    print("Switch error in metres",switch(bpy.context.object,selected.name[3:]))
