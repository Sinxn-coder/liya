"""Check isolated lower limb controls on a fresh Blender file without saving."""
from math import radians, tau
import bpy

rig = next(obj for obj in bpy.context.scene.objects if obj.type=="ARMATURE")
bpy.context.scene.frame_set(33)
count = 0
for side in ("L","R"):
    prefix = "J_Bip_"+side+"_"
    controls = rig.pose.bones[prefix+"Foot"]
    for label, target in (("Hip flexion","UpperLeg"),("Hip abduction","UpperLeg"),
                          ("Hip rotation","UpperLeg"),("Knee flexion","LowerLeg"),
                          ("Ankle dorsiflexion","Foot"),("Ankle roll","Foot"),
                          ("Foot turn","Foot"),("Toe bend","ToeBase")):
        joint = rig.pose.bones[prefix+target]
        before = joint.matrix.to_quaternion()
        controls[label] = 12.
        rig.update_tag()
        bpy.context.scene.frame_set(33)
        angle = before.rotation_difference(joint.matrix.to_quaternion()).angle
        assert abs(min(angle,tau-angle)-radians(12))<.002, (label, side, angle)
        controls[label] = 0.
        rig.update_tag()
        bpy.context.scene.frame_set(33)
        count += 1
print("Verified leg sliders",count)
