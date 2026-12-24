"""Offline CMU ASF/AMC reader. XYZ axes, degree input, 120 Hz."""
from pathlib import Path
import math
from .motion import identity, mul, inv, rotate, unit, align, sub


def xyz(values):
    q = identity
    for i,deg in enumerate(values):
        t = math.radians(deg)*.5
        axis = [0.,0.,0.,math.cos(t)]
        axis[i] = math.sin(t)
        q = mul(axis,q)
    return q


def read(take):
    folder = Path(".local/cmu")
    text = (folder/(take.split("_")[0]+".asf")).read_text()
    bones,hierarchy = text.split(":hierarchy")
    offsets = {}
    for block in bones.split(":bonedata")[1].split("begin")[1:]:
        fields = {r.split()[0]:r.split()[1:] for r in block.splitlines() if r.strip()}
        offsets[fields["name"][0]] = (tuple(float(x)*float(fields["length"][0])*.056444 for x in fields["direction"]),
                                      xyz(map(float,fields["axis"][:3])),fields.get("dof",[]))
    parents = {child:r.split()[0] for r in hierarchy.splitlines() for child in r.split()[1:]}
    frames = []
    for line in (folder/(take+".amc")).read_text().splitlines():
        if not line or line[0] in ":#":
            continue
        if line.strip().isdigit():
            frames.append({})
        else:
            name,*values = line.split()
            frames[-1][name] = tuple(map(float,values))
    result = []
    flip = (0,1,0,0)
    for f in frames:
        root = f["root"]
        q = {"root":mul(flip,xyz(root[3:]))}
        p = {"root":rotate(flip,tuple(v*.056444 for v in root[:3]))}
        for name,parent in parents.items():
            offset,basis,channels = offsets[name]
            angles = dict(zip(channels,f.get(name,())))
            local = xyz(angles.get(k,0) for k in ("rx","ry","rz"))
            q[name] = mul(q[parent],mul(basis,mul(local,inv(basis))))
            p[name] = tuple(x+y for x,y in zip(p[parent],rotate(q[name],offset)))
        result.append((q,p))
    return result


def cycle(take):
    frames = read(take)
    # Compare poses and velocities on both sides of the seam over 9 samples.
    def feature(i):
        p = frames[i][1]
        return tuple(v for name in ("lfoot","rfoot","ltibia","rtibia","lwrist","rwrist","head")
                     for v in sub(p[name],p["root"]))
    features = [feature(i) for i in range(len(frames))]
    def score(pair):
        a,b = pair
        return sum(math.dist(features[a+k],features[b+k])**2 for k in range(-4,5))
    start,end = min(((i,i+d) for i in range(24,len(frames)-118) for d in range(110,159)
                     if i+d<len(frames)-8),key=score)
    print(take,len(frames),start,end,"seam",round(score((start,end)),4))
    return frames[start:end+1]


def retarget(take: str, nodes: dict, bones: list[str], glove: list,
             segment: tuple[int, int] | None = None, *, aligned: list | None = None) -> dict:
    if aligned is not None and segment is not None:
        raise ValueError("Use either an aligned cycle or a turn segment")
    frames = aligned if aligned is not None else (cycle(take) if segment is None else read(take)[slice(*segment)])
    yaw = []
    if segment:
        normalized = []
        for q,p in frames:
            x,_,z = rotate(q["root"],(0,0,1))
            angle = math.atan2(-x,-z)
            if yaw:
                angle = yaw[-1]+math.remainder(angle-yaw[-1],2*math.pi)
            yaw.append(angle)
            basis = xyz((0,-math.degrees(angle),0))
            origin = p["root"]
            positions = {k:rotate(basis,sub(v,origin)) for k,v in p.items()}
            positions = {k:(v[0],v[1]+origin[1],v[2]) for k,v in positions.items()}
            normalized.append(({k:mul(basis,v) for k,v in q.items()},positions))
        frames = normalized
    count = round((len(frames)-1)/4)
    start = frames[0][1]["root"]
    delta = sub(frames[-1][1]["root"],start)
    stride = -delta[2]
    result = []
    for i in range(count+1):
        t = i/count
        q,p = frames[round(t*(len(frames)-1))]
        offsets = sub(sub(p["root"],start),tuple(v*t for v in delta))
        row = [v*.95 for v in offsets]
        source = glove[round(t*(len(glove)-1))]
        world = identity
        for name in ("root","lowerback","upperback","thorax","lowerneck","head"):
            rotation = mul(q[name],(0,-1,0,0))
            row.extend(mul(inv(world),rotation))
            world = rotation
        def copy(index):
            return source[3+index*4:7+index*4]
        for j,side in enumerate(("l","r")):
            base = 6+j*7
            for k,chain in enumerate((("hipjoint","femur","tibia","foot"),("clavicle","humerus","radius"))):
                parent = mul(q["root" if k==0 else "thorax"],(0,-1,0,0))
                if k:
                    parent = mul(parent,copy(20+16*j))
                for n,(a,b) in enumerate(zip(chain,chain[1:])):
                    rest = nodes[bones[base+k*4+n+1]]["translation"]
                    vector = sub(p[side+b],p[side+a])
                    local = align(rest,rotate(inv(parent),vector))
                    row.extend(local)
                    parent = mul(parent,local)
                if take=="141_16" and k and side=="r":
                    # Map the measured direction of the hand. Face the palm out
                    # during the greeting, preserving wrist motion on release.
                    axis = unit(sub(p["rfingers"],p["rwrist"]))
                    swing = align((1,0,0),axis)
                    forward = unit(sub((0,0,-1),tuple(-axis[2]*x for x in axis)))
                    twist = align(rotate(swing,(0,-1,0)),forward)
                    local = mul(inv(parent),mul(twist,swing))
                    source_hand = copy(19)
                    weight = max(0,min(1,(p["rwrist"][1]-p["root"][1])/.36))
                    sign = -1 if sum(a*b for a,b in zip(local,source_hand))<0 else 1
                    row.extend(unit(tuple(a*weight*sign+b*(1-weight) for a,b in zip(local,source_hand))))
                else:
                    row.extend(copy(base+(6 if k else 3)))
        row.extend(source[83:])
        if take=="141_16":
            for k in range(3+37*4,len(row),4):
                row[k:k+4] = unit(tuple(a*(1-.76*weight)+b*.76*weight for a,b in zip(row[k:k+4],identity)))
        assert len(row)==3+4*len(bones)
        result.append(row)
    if segment:
        turns = [(yaw[round(i/count*(len(yaw)-1))]-yaw[0])/(yaw[-1]-yaw[0]) for i in range(count+1)]
        return {"samples":[[round(v,6) for v in r] for r in result],"stride":0,"turn":turns}
    # Spread seam correction over the last quarter. Respect quaternion signs.
    for i,row in enumerate(result):
        t = max(0,4*i/count-3)
        t = t*t*(3-2*t)
        for k in range(3,len(row),4):
            a,b = result[0][k:k+4],result[-1][k:k+4]
            correction = mul(a,inv(b))
            sign = -1 if correction[3]<0 else 1
            blend = unit(tuple(x*sign*t+y*(1-t) for x,y in zip(correction,identity)))
            row[k:k+4] = mul(blend,row[k:k+4])
    return {"samples":[[round(v,6) for v in r] for r in result],"stride":stride}


if __name__=="__main__":
    for name in ("07_01","07_02"):
        f = cycle(name)
        for _,p in f[::30]:
            print([tuple(round(v,3) for v in p[k]) for k in ("root","ltibia","rtibia","lwrist")])
