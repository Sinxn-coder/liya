"""Target-space contact and greeting passes baked onto the Free3 skeleton."""
from math import sin, sqrt
from mathutils import Matrix, Quaternion, Vector


def smooth(a: float, b: float, time: float) -> float:
    v = min(1., max(0., (time-a)/(b-a)))
    return v*v*(3.-2.*v)


def curve(keys: list[tuple[float,float]], time: float) -> float:
    for (x,a),(y,b) in zip(keys,keys[1:]):
        if time < y:
            return a+(b-a)*smooth(x,y,time)
    return keys[-1][1]


def read(row: list, i: int) -> Quaternion:
    x,y,z,w = row[3+i*4:7+i*4]
    return Quaternion((w,x,y,z)).normalized()


def write(row: list, i: int, q: Quaternion, strength: float=1.) -> None:
    q = read(row,i).slerp(q.normalized(),strength)
    row[3+i*4:7+i*4] = [q.x,q.y,q.z,q.w]


def pitch(angle: float) -> Quaternion:
    return Quaternion((1,0,0),angle)


def yaw(angle: float) -> Quaternion:
    return Quaternion((0,1,0),angle)


def roll(angle: float) -> Quaternion:
    return Quaternion((0,0,1),angle)


def wave(data: dict) -> None:
    # Retain the CMU timing and counterbalance, replace the ambiguous palm
    # orientation and use separate elbow, wrist and fingertip reversals.
    rows=data["clips"]["hello"]["samples"]
    rest=data["clips"]["rest"]["samples"][0]
    keys=[(0.,0.),(.47,.08),(.69,-.22),(.995,.215),(1.31,-.195),
          (1.6,.154),(1.86,-.088),(2.15,.03),(2.52,0.)]
    for f,row in enumerate(rows):
        t=f/26.
        lift=smooth(.026,.666,t)*smooth(2.5,1.86,t)
        fold=smooth(.073,.594,t)*smooth(2.48,1.94,t)
        present=smooth(.162,.615,t)*smooth(2.374,1.916,t)
        for i in [0,1,2,3,4,5,10,11,12,20,36]:
            write(row,i,read(rest,i),.82 if i not in [4,5] else .97)
        row[:3]=[row[0]*.38-.018*lift,row[1]*.3,row[2]*.3]
        write(row,3,read(row,3)@yaw(-.079*lift))
        write(row,4,read(row,4)@roll(.065*lift))
        write(row,5,read(row,5)@pitch(-.059*smooth(.18,.41,t)*smooth(.81,.44,t))@yaw(.06*lift))
        write(row,36,read(row,36)@roll(.127*lift)@yaw(.107*lift))
        elbow=curve(keys,t+.092)
        swing=curve(keys,t)
        palm=curve(keys,t-.052)
        # The forearm is in front of the face and clear of the head silhouette.
        upper=Vector((.179+.035*elbow,-.111+.048*elbow,-.081))
        fore=Vector((.189*(swing-.044),.195,-.065))
        qu=Vector((1,0,0)).rotation_difference(upper)
        qf=Vector((1,0,0)).rotation_difference(fore)@pitch(1.23)
        hand=roll(-palm*1.58-.018)@yaw(.095+.33*swing)@pitch(-.054+.102*elbow)@Matrix(((0,0,1),(1,0,0),(0,1,0))).to_quaternion()
        base=read(row,0)@read(row,1)@read(row,2)@read(row,3)@read(row,36)
        # A hanging elbow leads a loose wrist via the front of the ribs.
        # Avoid crossing a straight horizontal arm halfway up.
        upper_mid=Vector((1,0,0)).rotation_difference(Vector((.105,-.188,-.071)))
        fore_mid=Vector((1,0,0)).rotation_difference(Vector((.048,.047,-.202)))@pitch(.49)
        hand_mid=Vector((1,0,0)).rotation_difference(Vector((.048,.011,-.15)))@pitch(.57)
        def sweep(idx: int, mid: Quaternion, end: Quaternion, amount: float) -> None:
            start=read(rest,idx)
            p=start.slerp(mid,amount)
            q=mid.slerp(end,amount)
            write(row,idx,p.slerp(q,amount))
        sweep(17,base.inverted()@upper_mid,base.inverted()@qu,lift)
        sweep(18,upper_mid.inverted()@fore_mid,qu.inverted()@qf,fold)
        sweep(19,fore_mid.inverted()@hand_mid,qf.inverted()@hand,present)
    data["clips"]["hello"]["greeting"]=True


def retrieve(data: dict, rig: object) -> None:
    # Build the motion in the scaled Godot frame. Keep IK contacts editable
    # as FK rotations, then let Godot adapt the wrist to the actual prop.
    bones=rig.data.bones
    names=data["bones"]
    def origin(i: int) -> Vector:
        p=bones[names[i]].head_local
        return Vector((p.x,p.z,-p.y))*1.115
    rest=data["clips"]["rest"]["samples"][0]
    rows=[]
    for frame in range(256):
        t=frame/30.
        low = smooth(.33,1.79,t)*smooth(3.96,2.49,t)+smooth(4.74,6.18,t)*smooth(8.29,6.93,t)
        fold = smooth(.19,1.89,t)*smooth(3.85,2.49,t)+smooth(4.58,6.23,t)*smooth(8.22,6.9,t)
        gaze = smooth(0,.65,t)*smooth(3.98,3.23,t)+smooth(4.38,5.22,t)*smooth(8.49,7.72,t)
        stance = smooth(.09,.58,t)*smooth(8.47,7.93,t)
        row=rest.copy()
        root=Vector((-.023*stance+.021*low,.988-.518*low,.009+.158*low))
        row[:3]=list((root-origin(0))/1.115)
        hips=pitch(-.995*fold)
        write(row,0,hips)
        for i,bend in [(1,-.225),(2,-.17),(3,-.112)]:
            write(row,i,pitch(bend*fold)@yaw(.006*fold))
        write(row,4,pitch(.221*fold-.155*gaze))
        write(row,5,pitch(.257*fold-.123*gaze)@yaw(-.075*gaze))
        chest=hips@read(row,1)@read(row,2)@read(row,3)
        for side in range(2):
            s=2*side-1
            leg=6+side*7
            hip=root+hips@(origin(leg)-origin(0))
            shin=origin(leg+1)-origin(leg)
            foot=origin(leg+2)-origin(leg+1)
            step=sin(stance*3.14159265) if side else 0.
            ankle=Vector((s*(.121+(.104 if side else .048)*stance),
                          .115+.043*step+.016*low, .025-.054*stance*side))
            axis=(ankle-hip).normalized()
            distance=min((ankle-hip).length,shin.length+foot.length-.001)
            d=(distance*distance+shin.length_squared-foot.length_squared)/(2*distance)
            pole=Vector((s*(.11+.432*low),0,-1))
            thigh=axis*d+(pole-pole.project(axis)).normalized()*sqrt(max(0.,shin.length_squared-d*d))
            qa=shin.rotation_difference(thigh)
            qb=foot.rotation_difference(axis*distance-thigh)
            write(row,leg,hips.inverted()@qa)
            write(row,leg+1,qa.inverted()@qb)
            write(row,leg+2,qb.inverted()@yaw(-s*(.08+.22*stance))@pitch(-.109*low))
            write(row,leg+3,pitch(.097*low))
            arm=10+7*side
            shoulder=36 if side else 20
            extra=Vector((s*.062,-.183,.064 if side else -.018))
            fore=Vector((-.036*s,-.145,-.156))
            upper_dir=origin(arm+1)-origin(arm)
            lower_dir=origin(arm+2)-origin(arm+1)
            qu=upper_dir.rotation_difference(extra)
            qf=lower_dir.rotation_difference(fore)
            write(row,arm,(chest@read(row,shoulder)).inverted()@qu,fold)
            write(row,arm+1,qu.inverted()@qf,fold)
        rows.append(row)
    data["clips"]["retrieve"]={"pose":True,"one_shot":True,"stride":0,"samples":rows}
