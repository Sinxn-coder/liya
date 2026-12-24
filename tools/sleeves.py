"""Sculpt and rebind Free3's sweater. Blender axes, in metres."""
from math import atan2, cos, exp, sin
import bmesh


def smooth(a: float, b: float, x: float) -> float:
    u=max(0.,min(1.,(x-a)/(b-a)))
    return u*u*(3.-2.*u)


def tailor(bm: bmesh.types.BMesh, body: object, top: int) -> None:
    def fabric(v: bmesh.types.BMVert) -> bool:
        return abs(v.co.x)>.222 and all(f.material_index==top for f in v.link_faces)
    edges=[e for e in bm.edges if all(fabric(v) for v in e.verts) and e.calc_length()>.008]
    bmesh.ops.subdivide_edges(bm,edges=edges,cuts=1,use_grid_fill=True)
    layer=bm.verts.layers.deform.active
    count=0
    for v in bm.verts:
        if not fabric(v):
            continue
        sign=1 if v.co.x>0 else -1
        x=abs(v.co.x)
        u=smooth(.224,.309,x)
        dy,dz=v.co.y+.0253,v.co.z-1.2595
        radius=(dy*dy+dz*dz)**.5
        angle=atan2(dz,dy)
        # Keep seam vertices coincident. The original opening flared out to
        # 84 mm and continued past the wrist under the alpha texture.
        taper=smooth(.472,.526,x)
        centre=.047+.006*smooth(.343,.412,x)
        cuff=.033+.0016*exp(-((x-.531)/.004)**2)+.0011*exp(-((x-.582)/.004)**2)
        target=centre*(1.-taper)+cuff*taper
        pleat=sin(7.*angle+19.*x)+.35*sin(11.*angle-9.*x)
        gather=smooth(.366,.486,x)*(1.-taper)
        target+=gather*(.0023*pleat+.003*sin(122.*x+1.7*pleat))
        target+=.0014*cos(4.*angle)*(1.-taper)
        # Keep the fabric's inner return on the inside of the knit.
        profile=.044+.025*smooth(.30,.485,x)
        target*=1.+max(-.46,min(.11,(radius/profile-1.)*.33))
        if radius<.026:
            target*=radius/.026
        v.co.x=sign*(x-.061*smooth(.384,.613,x))
        v.co.y=-.0253+cos(angle)*(radius+(target-radius)*u)
        v.co.z=1.2595+sin(angle)*(radius+(target-radius)*u)
        if x>.257:
            # The sleeve belongs to the arm. A finger must never pull its rim.
            prefix="J_Bip_R_" if sign>0 else "J_Bip_L_"
            v[layer].clear()
            fore=smooth(.273,.389,x)
            for name,w in (("UpperArm",1.-fore),("LowerArm",fore)):
                if w>.00001:
                    v[layer][body.vertex_groups[prefix+name].index]=w
            count+=1
    print("Tailored sleeve vertices",count)
    bm.normal_update()
