"""Editable arm contacts for Free3, expressed in the Godot bind axes."""
from math import sin, sqrt, tau, radians, pi
from pathlib import Path
import struct
from mathutils import Matrix, Quaternion, Vector
from gestures import read, write, pitch, roll, yaw, smooth
from motion import load


def frame(across: Vector, back: Vector) -> Quaternion:
    x = across.normalized()
    z = x.cross(back).normalized()
    return Matrix((x, z.cross(x), z)).transposed().to_quaternion()


def arm(row: list[float], side: int, upper: Vector, fore: Vector,
        hand: Quaternion, base: Quaternion) -> None:
    start = 10+7*side
    axis = Vector((2*side-1,0,0))
    first = axis.rotation_difference(upper)
    # Rotate the forearm around its long axis to carry wrist pronation.
    second = (hand @ axis).rotation_difference(fore) @ hand
    write(row,start,base.inverted() @ first)
    write(row,start+1,first.inverted() @ second)
    write(row,start+2,second.inverted() @ hand)


def seated(data: dict, rig: object, name: str) -> None:
    clip = data["clips"][name]
    row = clip["samples"][0].copy()
    def rest(i: int) -> Vector:
        v = rig.data.bones[data["bones"][i]].head_local
        return Vector((v.x,v.z,-v.y))
    lean = {"floor":.67,"crossed":.62,"recline":1.025}[name]
    row[1] = .1335-rest(0).y
    for i, weight in enumerate((.84,.15,.01,-.49,-.36),1):
        write(row,i,pitch(lean*weight))
    supports = []
    for side in range(2):
        s = 2*side-1
        start = 10+7*side
        write(row,20+16*side,Quaternion())
        shoulder = Vector(row[:3])+rest(0)
        parent = Quaternion()
        last = 0
        for i in (1,2,3,start):
            shoulder += parent @ (rest(i)-rest(last))
            if i != start:
                parent = parent @ read(row,i)
            last = i
        wrist = Vector((s*.212,.0321,.266+s*.012))
        delta = wrist-shoulder
        upper = (rest(start+1)-rest(start)).length
        lower = (rest(start+2)-rest(start+1)).length
        if delta.length > upper+lower-.004:
            raise ValueError(f"{name} wrist outside reach {delta.length}")
        along = (delta.length_squared+upper**2-lower**2)/(2*delta.length)
        pole = Vector((s*.36,0.,1.))
        first = delta.normalized()*along+(pole-pole.project(delta)).normalized()*sqrt(upper**2-along**2)
        palm = yaw(s*.78) @ roll(-s*.268)
        arm(row,side,first,delta-first,palm,parent)
        supports.append([*wrist,palm.x,palm.y,palm.z,palm.w])
        for digit in range(4):
            slot = 21+16*side+digit*3
            write(row,slot,yaw(s*radians([10,3,-4,-13][digit])) @ roll(s*.109))
            write(row,slot+1,roll(-s*.051))
            write(row,slot+2,roll(-s*.029))
        write(row,33+16*side,pitch(.287) @ yaw(s*.076))
        write(row,34+16*side,roll(s*.08))
        write(row,35+16*side,roll(-s*.04))
    clip["palms"] = supports
    clip["samples"] = [row.copy() for _ in clip["samples"]]


def footwear(side: int, ankle: Vector) -> list[Vector]:
    """Reference the actual sole and upper at the extreme roll of a tucked foot."""
    source = Path(__file__).resolve().parents[1]/".local/world/Chappals.glb"
    if not source.is_file():
        return [Vector((x,-.086,z)) for x in (-.043,.043) for z in (-.17,.053)]
    model, buffer = load(source)
    name = "RightShoe" if side else "LeftShoe"
    mesh = next(n["mesh"] for n in model["nodes"] if n["name"]==name)
    points = set()
    for primitive in model["meshes"][mesh]["primitives"]:
        acc = model["accessors"][primitive["attributes"]["POSITION"]]
        view = model["bufferViews"][acc["bufferView"]]
        offset = view.get("byteOffset",0)+acc.get("byteOffset",0)
        for j in range(acc["count"]):
            points.add(struct.unpack_from("<fff",buffer,offset+j*view.get("byteStride",12)))
    return [Vector(p)-ankle for p in points]


def leg_track(data: dict, rig: object) -> None:
    """Fold from extended sitting, keeping forward knee axes in the bend plane."""
    def rest(i: int) -> Vector:
        v = rig.data.bones[data["bones"][i]].head_local
        return Vector((v.x,v.z,-v.y))
    clips = data["clips"]
    rows = [clips["floor"]["samples"][0].copy() for _ in range(61)]
    for side in range(2):
        k = 6+7*side
        s = 2*side-1
        hip = rest(k)+Vector(rows[0][:3])
        thigh = rest(k+1)-rest(k)
        shin = rest(k+2)-rest(k+1)
        shoe = footwear(side,rest(k+2))
        for f, row in enumerate(rows):
            t = f/30.
            # The inside heel clears the other calf before the front leg lowers.
            u = smooth(.02 if side else .74,1.16 if side else 1.97,t)
            opening = smooth(.0,.94,u)
            tuck = smooth(.16,1.,u)
            turn = smooth(.15,.94,u)
            toe = yaw(s*(.13+.40*turn)) @ roll(-s*(.07+turn*(pi/2-.07))) @ pitch(.95*(1.-turn))
            floor = .0029-min((toe @ p).y for p in shoe)
            x = s*(.153+.054*sin(pi*u))*(1.-tuck)+(-.020 if side else .137)*tuck
            z = -.747+(.531 if side else .405)*u
            lift = (.039 if side else .062)*sin(pi*u)**2
            delta = Vector((x,floor+lift,z))-hip
            if delta.length > thigh.length+shin.length:
                raise ValueError(f"Unreachable seated ankle on frame {f}")
            line = delta.normalized()
            along = (delta.length_squared+thigh.length_squared-shin.length_squared)/(2*delta.length)
            pole = Vector((s*(.17+opening*.86),1.-opening*(.58 if side else .43),-.57*opening))
            upper = line*along+(pole-pole.project(line)).normalized()*sqrt(thigh.length_squared-along**2)
            lower = delta-upper
            # The two bones share one hinge axis. Avoid independent short-arc
            # rotations which twist the kneecap as the leg turns outward.
            hinge = lower.cross(upper).normalized()
            qa = frame(hinge,-upper) @ pitch(.021)
            qb = frame(hinge,-lower) @ pitch(.060)
            write(row,k,qa)
            write(row,k+1,qa.inverted() @ qb)
            write(row,k+2,qb.inverted() @ toe)
            write(row,k+3,Quaternion())
    for name in ("floor","recline","crossed"):
        sample = rows[-1] if name=="crossed" else rows[0]
        for row in clips[name]["samples"]:
            for i in (6,13):
                row[3+i*4:3+(i+4)*4] = sample[3+i*4:3+(i+4)*4]
    clips["tuck"]={"samples":rows,"pose":True,"transition":True,"one_shot":True,"stride":0.}


def folded(data: dict) -> None:
    clip = data["clips"]["wait"]
    clip["folded"] = True
    for i, row in enumerate(clip["samples"]):
        pulse = sin(tau*i/(len(clip["samples"])-1))
        for side in range(2):
            s = 2*side-1
            write(row,20+16*side,Quaternion())
            if side == 0:
                # Over the right biceps, thumb uppermost.
                upper = Vector((-.016,-.080,-.204))
                fore = Vector((.214,-.007,.006))
                palm = frame(Vector((-.83,.13,-.545)),Vector((.56,.18,-.81)))
                curl = [(17,33,16),(19,37,18),(22,37,18),(24,34,16)]
            else:
                # Turn the lower hand palm up beneath the other elbow.
                upper = Vector((.017,-.172,-.136))
                fore = Vector((-.203,.023,-.066))
                palm = frame(Vector((-.977,.05,.20)),Vector((-.09,-.97,-.23)))
                curl = [(12,32,13),(14,34,17),(17,37,20),(20,36,21)]
            arm(row,side,upper,fore,palm,Quaternion())
            for digit in range(4):
                k = 21+16*side+digit*3
                for j, degrees in enumerate(curl[digit]):
                    spread = (4,1,-2,-6)[digit] if j==0 else 0
                    write(row,k+j,yaw(s*radians(spread)) @ roll(-s*radians(degrees+.8*pulse)))
            for j, angle in enumerate((7,10,7)):
                write(row,33+16*side+j,yaw(-s*radians(angle)) @ roll(-s*radians(angle*.42)))
