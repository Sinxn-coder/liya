"""Author target-space floor poses for the Free3 Blender action library."""
from mathutils import Vector, Quaternion
from math import pi

def add_poses(data:dict,rig:object)->None:
    names=data["bones"]
    bones=rig.data.bones
    def origin(i:int)->Vector:
        v=bones[names[i]].head_local
        return Vector((v.x,v.z,-v.y))
    def put(row:list,i:int,q:Quaternion)->None:
        row[3+4*i:7+4*i]=[q.x,q.y,q.z,q.w]
    def chain(row:list,base:int,points:list,tip:Quaternion)->None:
        last=Quaternion()
        for j,point in enumerate(points):
            direction=origin(base+j+1)-origin(base+j)
            rot=direction.rotation_difference(Vector(point))
            put(row,base+j,last.inverted()@rot)
            last=rot
        put(row,base+2,last.inverted()@tip)
    for name in ("kneel","crossed","floor","recline","squat","balance","overhead","behind"):
        row=data["clips"]["rest"]["samples"][0].copy()
        for index in range(22):
            put(row,index,Quaternion())
        height={"kneel":.459,"crossed":.147,"floor":.146,"recline":.15,"squat":.563}.get(name,.89)
        row[:3]=[0.,height-origin(0).y,0.]
        for side in range(2):
            s=1 if side else -1
            thigh=(s*.018,-.35,-.047)
            shin=(0,-.41,.043)
            foot=Quaternion()
            upper=(s*.064,-.209,.011)
            lower=(s*.032,-.19,-.092)
            palm=Vector((s,0,0)).rotation_difference(Vector(lower))
            if name=="kneel":
                thigh=(s*.018,-.35,-.068)
                shin=(s*.024,-.002,.41)
                foot=Quaternion((1,0,0),-2.35)
                upper=(s*.043,-.217,-.041)
                lower=(-s*.047,-.145,-.142)
            if name=="crossed":
                thigh=(s*.202,.002,-.29)
                shin=(-s*.37,-.027,.159 if side else .036)
                foot=Vector((0,-.063,-.11)).rotation_difference(Vector((-s,.03,.06)))
                upper=(s*.092,-.198,-.012)
                lower=(s*.045,-.119,-.172)
            if name in ("floor","recline"):
                thigh=(s*.057,.014,-.35)
                shin=(s*.018,-.02,-.412)
                foot=Quaternion((1,0,0),.87)
                upper=(s*.082,-.19,.073)
                lower=(s*.079,-.188,.076)
            if name=="squat":
                thigh=(s*.077,-.142,-.314)
                shin=(s*.009,-.288,.294)
                upper=(s*.055,-.158,-.14)
                lower=(-s*.087,.005,-.21)
            if name=="balance" and side:
                thigh=(.063,-.094,-.333)
                shin=(0,-.377,.176)
                foot=Quaternion((1,0,0),-.35)
            if name=="overhead":
                upper=(s*.117,.17,-.07)
                lower=(-s*.035,.208,.021)
            if name=="behind":
                upper=(s*.092,-.173,.093)
                lower=(-s*.114,-.117,.13)
            chain(row,6+7*side,[thigh,shin],foot)
            palm=Vector((s,0,0)).rotation_difference(Vector(lower))
            chain(row,10+7*side,[upper,lower],palm)
        if name=="recline":
            for slot in (1,2,3):
                put(row,slot,Quaternion((1,0,0),.49))
            put(row,4,Quaternion((1,0,0),-.22))
        if name=="squat":
            for slot in (1,2,3):
                put(row,slot,Quaternion((1,0,0),-.163))
            put(row,4,Quaternion((1,0,0),.24))
        if name=="balance":
            row[0]=-.068
        data["clips"][name]={"stride":0,"samples":[row.copy() for _ in range(31)],"pose":True}
    from support import seated, folded, leg_track
    for label in ("floor","crossed","recline"):
        seated(data,rig,label)
    leg_track(data,rig)
    folded(data)
    from studio_motion import perform
    perform(data,rig)
    from gestures import wave, retrieve
    wave(data)
    retrieve(data,rig)
