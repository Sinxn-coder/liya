"""Bake the reviewed KinemIQ glTF subset onto a T-pose VRoid skeleton."""
import json
import math
import struct
from pathlib import Path

Q = tuple[float, ...]
identity = (0., 0., 0., 1.)


def mul(p: Q, q: Q) -> Q:
    x,y,z,w = p
    a,b,c,d = q
    return (w*a+x*d+y*c-z*b, w*b+y*d+z*a-x*c, w*c+z*d+x*b-y*a, w*d-x*a-y*b-z*c)


def inv(q: Q) -> Q:
    return (-q[0],-q[1],-q[2],q[3])


def unit(v: Q) -> Q:
    length = math.hypot(*v)
    return tuple(x/length for x in v)


def rotate(q: Q,v: Q) -> Q:
    return mul(mul(q,(*v,0)),inv(q))[:3]


def align(a: Q, b: Q) -> Q:
    x,y,z = unit(a)
    i,j,k = unit(b)
    return unit((y*k-z*j,z*i-x*k,x*j-y*i,1+x*i+y*j+z*k))


def load(file: Path) -> tuple[dict,bytes]:
    raw = file.read_bytes()
    length = struct.unpack_from("<I",raw,12)[0]
    return json.loads(raw[20:20+length]), raw[28+length:]


def frames(path: Path) -> list[dict]:
    doc,buf = load(path)
    anim = doc["animations"][0]
    nodes = doc["nodes"]
    tracks = {}
    for c in anim["channels"]:
        sampler = anim["samplers"][c["sampler"]]
        acc = doc["accessors"][sampler["output"]]
        view = doc["bufferViews"][acc["bufferView"]]
        start = view.get("byteOffset",0)
        key = c["target"]
        fmt = "<4f" if key["path"]=="rotation" else "<3f"
        tracks[key["node"],key["path"]] = list(struct.iter_unpack(fmt,buf[start:start+view["byteLength"]]))
    count = max(map(len,tracks.values()))
    result = []
    for frame in range(count):
        world: dict = {}
        def visit(idx: int, parent: Q, pos: Q) -> None:
            node = nodes[idx]
            def sample(key: str, default: Q) -> Q:
                values = tracks.get((idx,key))
                if not values:
                    return tuple(node.get(key,default))
                return values[min(frame,len(values)-1)]
            q = unit(mul(parent,sample("rotation",identity)))
            p = tuple(a+b for a,b in zip(pos,rotate(parent,sample("translation",(0,0,0)))))
            world[node["name"]] = (q,p)
            for child in node.get("children",[]):
                visit(child,q,p)
        visit(doc["scenes"][0]["nodes"][0],(0,1,0,0),(0,0,0))
        result.append(world)
    return result


def sub(a: Q,b: Q) -> Q:
    return tuple(x-y for x,y in zip(a,b))


def palm(frame: dict, nodes: dict, side: str) -> Q:
    def finger(key: str) -> Q:
        return frame[key+"_01_"+side][1]
    def knuckle(key: str) -> Q:
        return nodes["J_Bip_"+side.upper()+"_"+key+"1"]["translation"]
    axis = unit(sub(finger("middle"),frame["hand_"+side][1]))
    swing = align(knuckle("Middle"),axis)
    initial = rotate(swing,sub(knuckle("Index"),knuckle("Little")))
    target = sub(finger("index"),finger("pinky"))
    def project(v: Q) -> Q:
        return unit(sub(v,tuple(k*sum(a*b for a,b in zip(axis,v)) for k in axis)))
    return mul(align(project(initial),project(target)),swing)


def bake(extended: bool=False) -> None:
    data,_ = load(Path(".local/free3.glb" if extended else "desktop/liya.glb"))
    nodes = {n["name"]: n for n in data["nodes"] if "name" in n}
    mapping = {"pelvis":"C_Hips","spine_01":"C_Spine","spine_02":"C_Chest",
               "spine_03":"C_UpperChest","neck_01":"C_Neck","Head":"C_Head"}
    children = {}
    parents = {"pelvis":None,"spine_01":"pelvis","spine_02":"spine_01","spine_03":"spine_02",
               "neck_01":"spine_03","Head":"neck_01"}
    for side in ["l","r"]:
        for chain,parent in [([("thigh","UpperLeg"),("calf","LowerLeg"),("foot","Foot"),("ball","ToeBase")],"pelvis"),
                             ([("upperarm","UpperArm"),("lowerarm","LowerArm"),("hand","Hand")],"spine_03")]:
            for i,(src,dst) in enumerate(chain):
                key = src+"_"+side
                mapping[key] = side.upper()+"_"+dst
                parents[key] = parent
                if i+1<len(chain):
                    children[key] = chain[i+1][0]+"_"+side
                parent = key
    # Keep original leg indices stable for contact IK, evaluate in hierarchy order.
    for side in ("l","r"):
        shoulder = "clavicle_"+side
        mapping[shoulder] = side.upper()+"_Shoulder"
        parents[shoulder] = "spine_03"
        parents["upperarm_"+side] = shoulder
        children[shoulder] = "upperarm_"+side
        for finger,dst in (("index","Index"),("middle","Middle"),("ring","Ring"),("pinky","Little"),("thumb","Thumb")):
            for j in range(1,4):
                key = f"{finger}_0{j}_{side}"
                mapping[key] = side.upper()+"_"+dst+str(j)
                parents[key] = "hand_"+side if j==1 else f"{finger}_0{j-1}_{side}"
                children[key] = f"{finger}_0{j+1}_{side}" if j<3 else finger+"_04_leaf_"+side
    order = list(mapping)
    for side in ("l","r"):
        order.remove("clavicle_"+side)
        order.insert(order.index("upperarm_"+side),"clavicle_"+side)
    base = Path(".local/motion/GLB")
    neutral = frames(base/"Idle_relaxed.glb")[0]
    clips = {}
    files = {"rest":"Idle_relaxed","walk":"Walk_forwards","sit":"Action_sit_down",
                     "stand":"Action_stand_up_from_sitting","chair":"Idle_sitting","talk":"Idle_talking",
                     "reach":"Action_interact","run":"Run_jog_forwards","wait":"Idle_arms_folded_waiting"}
    if extended:
        files={"dance":"Action_dance","crouch":"Idle_crouching","low_walk":"Walk_crouched_forwards",
               "carry":"Walk_carrying","sprint":"Run_sprint","lift":"Action_pick_up_from_a_table",
               "formal":"Walk_formal","rise":"Move_get_up_from_the_ground"}
    travel=("walk","run","low_walk","carry","sprint","formal")
    for tag,file in files.items():
        clip = frames(base/(file+".glb"))
        stride = clip[0]["pelvis"][1][2]-clip[-1]["pelvis"][1][2]
        print(tag,len(clip),round(stride,3),[tuple(round(v,3) for v in clip[0][k][1]) for k in ("pelvis","hand_l","foot_l")])
        baked = []
        for i,frame in enumerate(clip):
            orientations: dict = {None:identity}
            x,y,z = frame["pelvis"][1]
            if tag in travel:
                z += stride*i/(len(clip)-1)
            row = [x,y-0.9135,z]
            rotations = {}
            for key in order:
                parent = orientations[parents[key]]
                if key in children:
                    child = children[key]
                    src = tuple(a-b for a,b in zip(frame[child][1],frame[key][1]))
                    if key.startswith(("thigh","calf")) and tag not in travel:
                        src = (src[0]*.34,src[1],src[2])
                    target="J_Bip_"+(mapping[child] if child in mapping else mapping[key]+"_end")
                    rest = nodes.get(target,nodes["J_Bip_"+mapping[key]])["translation"]
                    local = align(rest,rotate(inv(parent),src))
                elif key.startswith("hand"):
                    local = mul(inv(parent),palm(frame,nodes,key[-1]))
                elif key.startswith("ball"):
                    local = identity
                else:
                    world = mul(frame[key][0],inv(neutral[key][0]))
                    local = mul(inv(parent),world)
                if key.startswith("clavicle"):
                    local = unit((*[v*.32 for v in local[:3]],1+(local[3]-1)*.32))
                orientations[key] = mul(parent,local)
                digit = key.split("_")[0]
                if digit in {"thumb","index","middle","ring","pinky"}:
                    # The source walks with fists. Relax the hand progressively
                    # from index to little finger while preserving timed flexion.
                    amount = {"thumb":.52,"index":.26,"middle":.34,"ring":.40,"pinky":.46}[digit]
                    amount *= (1.,1.16,.65)[int(key[-3])-1]
                    local = unit((*[v*amount for v in local[:3]],1+(local[3]-1)*amount))
                rotations[key] = local
            for key in mapping:
                row.extend(rotations[key])
            baked.append([round(v,6) for v in row])
        clips[tag] = {"samples":baked,"stride":stride}
    result = {"bones":["J_Bip_"+name for name in mapping.values()],"clips":clips}
    if extended:
        from .travel import add_travel
        add_travel(result, nodes)
        Path(".local/world/extra-poses.json").write_text(json.dumps(result,separators=(",",":")))
        return
    from .capture import retarget
    clips["walk"] = retarget("07_01",nodes,result["bones"],clips["walk"]["samples"])
    for key,take,span in (("hello","141_16",(0,265)),("left","69_16",(208,381)),("right","69_18",(125,302))):
        clips[key] = retarget(take,nodes,result["bones"],clips["rest"]["samples"],span)
    Path("desktop/poses.json").write_text(json.dumps(result,separators=(",",":")))


if __name__ == "__main__":
    import sys
    bake("--extended" in sys.argv)
