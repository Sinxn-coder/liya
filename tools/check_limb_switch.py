"""Blender background regression. No changes are saved to the authoring file."""
from pathlib import Path
import sys
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
from snap_limb import switch

rig=next(obj for obj in bpy.context.scene.objects if obj.type=="ARMATURE")
maximum=0.
count=0
for name,frame in [("hello",24),("retrieve",67),("walk",12),("chair",17)]:
    rig.animation_data.action=bpy.data.actions["LIYA_"+name]
    bpy.context.scene.frame_set(frame)
    for side in ("L","R"):
        for kind in ("Hand","Foot"):
            for _ in range(2):
                error=switch(rig,side+"_"+kind,key=False)
                count+=1
                maximum=max(error,maximum)
    print("Switched",name,round(maximum*1000,4),"mm")
print(count,"limb switches, peak mm",maximum*1000)
# Exercise the animator-facing key path in memory on a disposable copy.
rig.animation_data.action=bpy.data.actions["LIYA_hello"].copy()
bpy.context.scene.frame_set(24)
on=switch(rig,"R_Hand")
bpy.context.scene.frame_set(27)
off=switch(rig,"R_Hand")
print("Keyed greeting at frames 24 and 27",on,off)
