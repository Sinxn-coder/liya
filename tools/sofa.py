"""Build a small two-seat upholstered sofa. Local +Z faces the sitter."""
from __future__ import annotations

from math import cos, pi, sin
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
from upholstery import Array, cord, fabric_mesh, gathers, occlusion, unit

model.tints.update({"Clay":"ba7862", "Chenille":"d6977b", "Piping":"e4aa8e",
                    "Cover":"bd7e68", "Button":"ba765c"})


def foundation() -> None:
    model.box("Joinery","Walnut",(0.,.144,0.),(1.293,.054,.749),.020,"x",round_edge=True)
    model.box("Joinery","Oak",(0.,.155,0.),(1.295,.006,.750),.002,"x",round_edge=True)
    model.box("Joinery","Dark",(0.,.172,0.),(1.273,.01,.732),.003,"x",round_edge=True)
    for side in (-1,1):
        for end in (-1,1):
            # Taper, splay and the small shoulder at the top of each turned leg.
            for material,profile in (
                ("Dark",[(0.,.016),(.004,.018)]),
                ("Brass",[(.004,.018),(.006,.0195),(.021,.021),(.023,.020)]),
                ("Walnut",[(.023,.020),(.098,.030),(.107,.034),(.110,.034),(.115,.031),(.126,.031)]),
            ):
                vertices: list[model.V] = []
                faces: list[tuple[int,...]] = []
                for h,r in profile:
                    for i in range(32):
                        a = pi*i/16
                        vertices.append((side*(.563-.22*h)+r*cos(a),h,end*(.306-.19*h)+r*sin(a)))
                        k = len(vertices)-1
                        if k>=32:
                            j = k-i+(i+1)%32
                            faces.append((k-32,k,j,j-32))
                faces.extend([tuple(range(32)),tuple(range(len(vertices)-32,len(vertices)))])
                model.solid("Joinery",material,(0.,0.,0.),vertices,faces,0.)


def grid(name: str, fabric: str, points: Array, uv: Array, reverse: bool = False) -> None:
    rows,cols = points.shape[:2]
    faces = [(k,k+cols,k+cols+1,k+1) for k in range(cols*(rows-1)) if (k+1)%cols]
    if reverse:
        faces = [f[::-1] for f in faces]
    fabric_mesh(name,fabric,points.reshape(-1,3),faces,uv.reshape(-1,2))


def surround() -> None:
    # Follow a continuous U-shaped rail, returning around the rounded front
    # ends. Each row is cut from a different height of the padded arm profile.
    side = np.linspace(.312,-.20,40,endpoint=False)
    a = np.linspace(pi,1.5*pi,24,endpoint=False)
    left = np.vstack((np.column_stack((np.full_like(side,-.606),side)),
                      np.column_stack((-.473+.133*np.cos(a),-.20+.133*np.sin(a)))))
    middle = np.column_stack((np.linspace(-.473,.473,77),np.full(77,-.333)))
    spine = np.concatenate([left,middle,left[::-1]*[-1,1]])
    outside = unit(np.gradient(spine,axis=0))[:,[1,0]]*[1.,-1.]
    arc = np.linspace(0,pi,26,endpoint=False)[1:]
    tip = np.stack([np.cos(arc),np.sin(arc)],-1)
    direction = np.concatenate([outside,tip,-outside[::-1],tip])
    line = np.concatenate([spine,np.tile(spine[-1],(len(tip),1)),
                           spine[::-1],np.tile(spine[0],(len(tip),1))])
    sweep = np.clip((.312-line[:,1])/.645,0.,1.)
    high = .607+.192*sweep**2*(3.-2.*sweep)+.018*sweep
    path = line+direction*.071
    length = np.cumsum(np.linalg.norm(np.diff(path,axis=0,prepend=path[:1]),axis=-1))
    length = np.append(length,length[-1]+np.linalg.norm(path[-1]-path[0]))
    rows: list[Array] = []
    # Bottom rolls out over the base and the crown softens to a half-round.
    for t in np.linspace(0.,1.,47):
        radius = .069+.003*sin(pi*t)
        y = .261+t*(high-.071-.261)
        if t<.12:
            radius -= .008*(1.-t/.12)**2
        ring = line+direction*radius
        rows.append(np.stack([ring[:,0],y,ring[:,1]],-1))
    for theta in np.linspace(0.,pi/2,18)[1:]:
        ring = line+direction*(.069*cos(theta))
        rows.append(np.stack([ring[:,0],high-.071+.071*sin(theta),ring[:,1]],-1))
    points = np.array(rows)
    # Extra UV column at the underside of the near arm keeps the weave continuous.
    points = np.concatenate([points,points[:,:1]],axis=1)
    v = np.cumsum(np.linalg.norm(np.diff(points,axis=0,prepend=points[:1]),axis=-1),axis=0)
    grid("Wrap","Clay",points,np.stack([np.broadcast_to(length,v.shape),v],-1))
    cord("Wrap","Piping",points[51,:-1],.0043)


def perimeter(width: float, depth: float, radius: float) -> Array:
    rings: list[Array] = []
    for i in range(4):
        sx,sz = (1 if i in (0,3) else -1),(1 if i<2 else -1)
        a = np.linspace(pi*i/2,pi*(i+1)/2,19)
        corner = np.stack([sx*(width-radius)+radius*np.cos(a),
                           sz*(depth-radius)+radius*np.sin(a)],-1)
        rings.append(corner)
        end = corner[-1].copy()
        end[i%2] *= -1.
        rings.append(np.linspace(corner[-1],end,62)[1:-1])
    return np.concatenate(rings)


def cushion(name: str, half: model.V, center: model.V, fabric: str, seed: int,
            angle: float = 0.) -> None:
    # Six fabric panels meet along a rounded foam core. Work in local seat
    # coordinates even for the angled back cushions.
    w,h,d = half
    back = angle!=0.
    seat = name=="Seat"
    radius = .052 if back else .044 if seat else .04
    c,s = cos(angle),sin(angle)
    def rotate(local: Array) -> Array:
        x,y,z = np.moveaxis(local,-1,0)
        return np.stack([x,c*y-s*z,s*y+c*z],-1)+center

    def tailor(local: Array) -> Array:
        x,y,z = np.moveaxis(local,-1,0)
        u,v = x/w,z/d
        fill = np.maximum(0.,(1.-u**4)*(1.-v**4))
        if back:
            # Relaxation between the pulls, plus short radial tension creases.
            swell = .041*fill+.002*np.sin(8*u+seed)*fill
            for bx in (-.112,.112):
                dx,dz = x-bx,z+.009
                dist = np.hypot(dx,dz)
                direction = np.arctan2(dz,dx)
                swell -= .038*np.exp(-(dist/.068)**1.72)
                swell += .0048*np.sin(6*direction+seed+dist*16)*np.exp(-dist/.076)*np.minimum(dist/.021,1.)
            swell += .003*np.sin(22*u+seed+v*5)*np.exp(-((v-.78)/.2)**2)
            x = x*(1.-.031*np.maximum(v,0.)**3-.032*np.maximum(-v,0.)**6)
        elif seat:
            swell = .028*fill+.005*v-.011*fill*np.exp(-((np.abs(x)-.24)/.15)**2-(v/.64)**2)
        else:
            swell = .002*fill
        y = y+swell*np.clip(y/h,0.,1.)**2
        return rotate(np.stack([x,y,z],-1))

    extent = np.array(half)
    # Map from each planar panel onto the round corners; use panel lengths in
    # metres for a consistent visible weave across the front boxing and seat.
    for a,b,m in ((0,2,1),(1,0,2),(2,1,0)):
        for sign in (-1,1):
            def count(size: float) -> int:
                return max(15,2*int(size/.0078)+1)
            u,v = np.meshgrid(np.linspace(-extent[a],extent[a],count(extent[a])),
                              np.linspace(-extent[b],extent[b],count(extent[b])))
            p = np.empty((*u.shape,3))
            p[:,:,a],p[:,:,b],p[:,:,m] = u,v,sign*extent[m]
            core = np.clip(p,radius-extent,extent-radius)
            normal = unit(p-core)
            p = core+normal*radius
            if m==1 and sign==1 and (seat or back):
                wrinkles = gathers(u,v,25 if back else 42,.66,seed)
                if back:
                    wrinkles *= np.clip(np.abs(v+.009)/.08,0.,1.)
                p += normal*(wrinkles*.18*np.clip((1.-abs(u/w))*(1.-abs(v/d))*12.,0.,1.))[:,:,None]
            grid(name,fabric,tailor(p),np.stack([u,v],-1),sign<0)
    # A rolled cord is sewn into each edge of the boxing.
    for sign in ((1,-1) if seat else (1,)):
        y = (h-.026)*sign
        cut = radius-(radius**2-(abs(y)-h+radius)**2)**.5
        ring = perimeter(w-cut,d-cut,radius-cut)
        cord(name,"Piping",tailor(np.column_stack([ring[:,0],np.full(len(ring),y),ring[:,1]])),
             .0052 if seat else .0045,(0.,c,s))
    if back:
        for bx in (-.112,.112):
            point = tailor(np.array([bx,h,-.009]))
            model.turned(name,"Button",tuple(point+[0.,.001,.008]),.014,.012,"z",.0045,40)


def sofa() -> None:
    foundation()
    cushion("Apron",(.673,.057,.39),(0.,.231,-.002),"Clay",33)
    surround()
    cushion("Seat",(.54,.071,.342),(0.,.356,.071),"Chenille",53)
    for side in (-1,1):
        cushion("Backs",(.270,.073,.222),(side*.2705,.644,-.187),
                "Chenille",93+side,pi/2+.193)
    occlusion(("Apron","Wrap","Seat","Backs"))
    model.finish("Sofa")


if __name__ == "__main__":
    sofa()
