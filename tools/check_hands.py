"""Run inside Blender after building the local Free3 motion file."""
import bpy
from math import tau

rig = next(obj for obj in bpy.context.scene.objects if obj.type=="ARMATURE")
assert len([a for a in bpy.data.actions if a.name.startswith("Hands_")])==9
bpy.context.scene.frame_set(33)
count = 0
for side in ("L","R"):
    wrist = rig.pose.bones[f"J_Bip_{side}_Hand"]
    for label, suffix in (("Forearm roll","LowerArm"),("Wrist flexion","Hand"),
                          ("Wrist deviation","Hand"),("Midcarpal flexion","Midcarpal"),
                          ("Midcarpal deviation","Midcarpal")):
        joint = rig.pose.bones[f"J_Bip_{side}_{suffix}"]
        before = joint.matrix.to_quaternion()
        wrist[label] = 9.
        rig.update_tag()
        bpy.context.scene.frame_set(33)
        angle = before.rotation_difference(joint.matrix.to_quaternion()).angle
        assert .15<min(angle,tau-angle)<.16, (joint.name,label,angle)
        wrist[label] = 0.
        rig.update_tag()
        bpy.context.scene.frame_set(33)
        count += 1
    for digit in ("Thumb","Index","Middle","Ring","Little"):
        if digit!="Thumb":
            joint = rig.pose.bones[f"J_Bip_{side}_{digit}Metacarpal"]
            label = digit+" palm bend"
            before = joint.matrix.to_quaternion()
            wrist[label] = 8.
            rig.update_tag()
            bpy.context.scene.frame_set(33)
            angle = before.rotation_difference(joint.matrix.to_quaternion()).angle
            assert .13<min(angle,tau-angle)<.15
            wrist[label] = 0.
            rig.update_tag()
            bpy.context.scene.frame_set(33)
            count += 1
        for segment in range(1,4):
            joint = rig.pose.bones[f"J_Bip_{side}_{digit}{segment}"]
            label = f"{digit} bend {segment}"
            before = joint.matrix.to_quaternion()
            wrist[label] = 20.0
            rig.update_tag()
            bpy.context.scene.frame_set(33)
            angle = before.rotation_difference(joint.matrix.to_quaternion()).angle
            angle = min(angle,tau-angle)
            if angle<.32:
                for c in joint.constraints:
                    print(c.name,c.target.rotation_axis_angle[:],c.target.animation_data.drivers[0].is_valid,c.target.animation_data.drivers[0].driver.variables[0].targets[0].data_path)
            assert .32<angle<.38, (joint.name,angle)
            wrist[label] = 0.0
            rig.update_tag()
            bpy.context.scene.frame_set(33)
            count += 1
print("Verified hand and forearm sliders",count)
