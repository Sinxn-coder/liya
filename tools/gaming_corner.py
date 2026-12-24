"""Blender 4.5. The desk faces -Z. Rotate the chair's upholstery around its own gas lift."""
from __future__ import annotations

from math import cos, pi, sin
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0,str(Path(__file__).resolve().parent))
import bedroom as model
from bedroom import V, box, turned
from sofa import grid, perimeter
from upholstery import Array, cord, occlusion, unit

# Keep the palette in the exported materials. Godot adds weave, grain and lighting.
model.tints.update({"Milk":"fff2df","Blush":"ffb5c4","Berry":"d86589","Honey":"efbe7c",
                    "Rose":"f094af","Latte":"ffe8d3","Floss":"fff4e8","Rubber":"513b4e",
                    "Satin":"fff2f2","Peach":"ffd1d8","Raspberry":"d97090","Cat":"ffdfdc",
                    "Bow":"ffd4df","Steel":"b9aec4","Plum":"934a6a","Shell":"fff4e9"})
CHAIR = (-.184,0.,-.888)


def slab(group: str, mat: str, center: V, size: V, radius: float, bevel: float) -> None:
    """Rounded outline independent of the edge roundover."""
    w,h,d = size
    ring: list[tuple[float,float]] = []
    for i in range(4):
        x = (w*.5-radius)*(1 if i in (0,3) else -1)
        z = (d*.5-radius)*(1 if i<2 else -1)
        for k in range(13):
            a = (i+k/12)*pi/2
            ring.append((x+radius*cos(a),z+radius*sin(a)))
    n = len(ring)
    verts = [(x,y,z) for y in (-h*.5,h*.5) for x,z in ring]
    faces = [tuple(range(n)),tuple(range(n,2*n))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    model.solid(group,mat,center,verts,faces,bevel,"x",round_edge=True)


def profile(group: str, mat: str, levels: list[tuple[float,float,float,float]]) -> None:
    """Lathe around a centreline with optional offsets at each height."""
    verts: list[V] = []
    faces: list[tuple[int,...]] = []
    for x,h,z,r in levels:
        for i in range(32):
            a = pi*i/16
            verts.append((x+r*cos(a),h,z+r*sin(a)))
            k = len(verts)-1
            if k>=32:
                j = k-i+(i+1)%32
                faces.append((k-32,k,j,j-32))
    faces.extend([tuple(range(32)),tuple(range(len(verts)-32,len(verts)))])
    model.solid(group,mat,(0.,0.,0.),verts,faces,0.)


def drawer(index: int, y: float, height: float) -> None:
    group = ("Pencil","Middle","File")[index]
    x = .532
    # Wood box, felt liner and full extension runners behind the enamel face.
    bottom = y-height*.5+.018
    box(group,"Oak",(x,bottom,.01),(.353,.012,.511),.002,"x")
    box(group,"Plum",(x,bottom+.007,.01),(.337,.003,.496),.001)
    box(group,"Oak",(x,y,.262),(.368,height-.045,.014),.002,"x")
    for side in (-1,1):
        box(group,"Oak",(x+side*.177,y,.006),(.014,height-.045,.512),.002)
        box(group,"Steel",(x+side*.188,bottom+.023,.01),(.009,.021,.496),.0015,"z")
    box(group,"Blush" if index!=1 else "Milk",(x,y,-.269),(.386,height+.006,.032),.011,"x",round_edge=True)
    # Fine bead on each drawer front and an inset ceramic centre on the brass knob.
    for s in (-1,1):
        box(group,"Honey",(x+s*.18,y,-.285),(.002,height-.03,.0016),.0007)
        box(group,"Honey",(x,y+s*(height*.5-.015),-.285),(.36,.002,.0016),.0007,"x")
    for mat,r,z,t in (("Brass",.024,-.287,.005),("Honey",.012,-.298,.018),
                      ("Brass",.023,-.311,.013),("Milk",.017,-.318,.006)):
        turned(group,mat,(x,y,z),r,t,"z",min(.004,t*.4),40)
    for i in range(5):
        a = i*.4*pi
        turned(group,"Berry",(x+.008*cos(a),y+.008*sin(a),-.321),.0044,.002,"z",.0008,16)
    turned(group,"Brass",(x,y,-.321),.004,.004,"z",.0015,20)


def desk() -> None:
    slab("WritingTop","Oak",(0.,.732,0.),(1.57,.036,.68),.063,.009)
    slab("WritingTop","Brass",(0.,.713,0.),(1.559,.004,.67),.059,.001)
    slab("WritingTop","Blush",(0.,.703,0.),(1.55,.017,.662),.055,.005)
    # Flush cable pass-through with a rotating lid and a rubber aperture.
    for mat,r,y in (("Brass",.039,.7505),("Plum",.035,.751),("Milk",.032,.752)):
        turned("WritingTop",mat,(-.553,y,.235),r,.002,"y",.0006,48)
    slab("WritingTop","Rubber",(-.553,.7535,.224),(.039,.0015,.016),.007,.0004)
    for end in (-1.,1.):
        def leg(mat: str, section: list[tuple[float,float]]) -> None:
            profile("Carcass",mat,[(-.715+.052*h,h,end*(.263-.055*h),rad) for h,rad in section])
        leg("Rubber",[(0.,.021),(.005,.022)])
        leg("Brass",[(.005,.022),(.008,.025),(.054,.027),(.06,.025)])
        leg("Oak",[(.06,.024),(.481,.038),(.519,.04),(.533,.036),(.543,.032)])
        leg("Brass",[(.541,.033),(.551,.038),(.556,.039)])
        leg("Milk",[(.556,.039),(.565,.046),(.592,.046),(.614,.042),(.693,.045),(.7,.044)])
    box("Carcass","Milk",(-.681,.648,0.),(.054,.098,.47),.012,"z")
    box("Carcass","Milk",(-.179,.65,-.223),(1.015,.09,.031),.009,"x")
    box("Carcass","Blush",(-.179,.619,-.238),(1.012,.014,.009),.004,"x")
    box("Carcass","Oak",(-.18,.577,.244),(1.027,.222,.027),.009,"x")
    # Pedestal floats on recessed feet. Side panels extend to hide the runners.
    for s in (-1.,1.):
        for end in (-1.,1.):
            x,z = .532+s*.159,end*.215
            turned("Carcass","Brass",(x,.028,z),.025,.052,"y",.004)
            turned("Carcass","Rubber",(x,.003,z),.022,.006,"y",.001)
        box("Carcass","Milk",(.532+s*.206,.379,.012),(.023,.637,.562),.008,"z")
    box("Carcass","Milk",(.532,.063,0.),(.436,.031,.579),.009,"x")
    box("Carcass","Oak",(.532,.386,.287),(.395,.617,.021),.003,"x")
    for y in (.338,.538):
        box("Carcass","Plum",(.532,y,.017),(.39,.008,.53),.001,"x")
    for i,(height,y) in enumerate(((.144,.618),(.186,.438),(.246,.207))):
        drawer(i,y,height)

def undercarriage() -> None:
    # Splayed, cast alloy feet with a rose inset. Each caster has two soft tyres.
    for k in range(5):
        angle = (k*.4+.1)*pi
        fork,tyres = f"Fork{k}",f"Tyres{k}"
        before = len(model.groups["Casters"])
        for side in (-1,1):
            for mat,r,dz,w in (("Rubber",.033,.021,.018),("Milk",.026,.031,.005),
                               ("Berry",.019,.034,.003),("Brass",.009,.036,.003)):
                turned(tyres,mat,(.329,.033,side*dz),r,w,"z",.0013,32)
            # Off-centre enamel details make wheel rotation visible.
            for j in range(3):
                phi = j*2*pi/3
                turned(tyres,"Honey",(.329+.014*cos(phi),.033+.014*sin(phi),side*.0355),
                       .0025,.0015,"z",.0004,12)
        turned(fork,"Steel",(.329,.033,0.),.012,.045,"z")
        box(fork,"Plum",(.318,.054,0.),(.042,.057,.019),.008)
        turned(fork,"Steel",(.31,.084,0.),.012,.039,"y",.001)
        turned("Casters","Milk",(.31,.099,0.),.021,.023,"y",.004)
        for mat,top,depth,half in (("Shell",0.,.035,.032),("Rose",.0015,.002,.011)):
            path = [(x,y+top,taper*half) for x,y,taper in
                    ((.028,.162,1.12),(.09,.157,1.),(.22,.129,.81),(.309,.11,.63),(.324,.108,.54))]
            pts = [(x,y-d,s*w) for x,y,w in path for s,d in
                   ((-1,0.),(1,0.),(1,depth),(-1,depth))]
            faces = [(0,1,2,3),(16,17,18,19)]
            faces += [(4*i+j,4*i+(j+1)%4,4*i+4+(j+1)%4,4*i+4+j) for i in range(4) for j in range(4)]
            model.solid("Casters",mat,(0.,0.,0.),pts,faces,min(.008,depth*.4),"x",round_edge=True)
        for obj in model.groups["Casters"][before:]+model.groups[fork]+model.groups[tyres]:
            obj.data.transform(Matrix.Rotation(-angle,4,"Z"))
        for name,radius,y in ((fork,.31,.084),(tyres,.329,.033)):
            model.ORIGINS[name] = (CHAIR[0]+radius*cos(angle),y,CHAIR[2]+radius*sin(angle))
    for mat,r,lo,hi in (("Plum",.055,.087,.133),("Shell",.065,.122,.17),
                        ("Brass",.045,.168,.182),("Milk",.036,.178,.267),
                        ("Berry",.037,.243,.253),("Steel",.024,.178,.352),
                        ("Plum",.045,.327,.361)):
        turned("Lift" if hi>.31 else "Casters",mat,(0.,(lo+hi)/2,0.),r,hi-lo,"y",.003,40)


def hardware() -> None:
    slab("Swivel","Rubber",(0.,.367,0.),(.34,.042,.319),.047,.011)
    slab("Swivel","Shell",(0.,.392,.046),(.582,.029,.536),.087,.011)
    turned("Swivel","Steel",(.186,.341,.074),.006,.26,"x")
    box("Swivel","Plum",(.297,.34,.074),(.089,.016,.044),.007)
    turned("Swivel","Plum",(0.,.322,.112),.031,.051,"y",.006)
    for s in (-1.,1.):
        # Tilt pivots and the height-adjustable armrest assemblies.
        box("Swivel","Plum",(s*.307,.484,-.231),(.066,.159,.117),.015)
        for mat,r,x in (("Milk",.068,.337),("Rose",.05,.351),("Brass",.024,.361)):
            turned("Swivel",mat,(s*x,.488,-.231),r,.021,"x",.006,40)
        box("Swivel","Milk",(s*.269,.394,.059),(.225,.042,.078),.015)
        box("Swivel","Milk",(s*.358,.468,.059),(.049,.17,.081),.016)
        box("Arms","Steel",(s*.358,.537,.059),(.032,.17,.054),.011)
        box("Swivel","Berry",(s*.358,.543,.059),(.05,.015,.082),.007)
        slab("Arms","Milk",(s*.360,.618,.075),(.089,.042,.242),.034,.012)
        slab("Arms","Rose",(s*.360,.642,.075),(.093,.036,.25),.039,.016)
        box("Arms","Honey",(s*.394,.596,.115),(.014,.018,.046),.006)


def pad(mat: str, center: V, half: V, r: float, style: str, side: float = 0.,
        edge: str = "Floss") -> None:
    """Cut six rounded upholstery panels, then shape bolsters and the lumbar contour."""
    w,h,d = half
    seat = style in ("seat","lip")
    group = "Swivel" if seat else "Back"

    def tailor(p: Array) -> Array:
        x,y,z = np.moveaxis(p,-1,0)
        u,v,t = x/w,y/h,z/d
        if seat:
            full = np.maximum(0.,(1.-u**4)*(1.-t**4))
            y = y+full*np.maximum(v,0.)**2*(.019+.007*t-.011*np.exp(-4.*(t+.09)**2))
            if style=="lip":
                y = y+.027*(.4-t)-.035*t*t
                x = x+side*(.025-.019*t*t)
            else:
                x = x*(1.-.051*t*t)
        else:
            full = np.maximum(0.,(1.-u**4)*(1.-v**4))
            z = z+.017*full*np.maximum(0.,t)**2
            if style in ("shell","insert","wing"):
                # Taper at the waist. Flare out at shoulder height, then turn into the headrest.
                shoulder = np.exp(-((v-.37)/.255)**2)
                scale = .94-.12*np.exp(-((v+.22)/.4)**2)+.176*shoulder-.228*np.maximum(0.,v)**2
                z = z-.081*v+.023*v*v+.013*np.cos(5*v)
                if style=="wing":
                    x = (x+side*.236)*scale
                    z = z+.05*shoulder+.026*(1.-v)*.5
                else:
                    x = x*scale
                    z = z+.036*u*u
                    if style=="insert":
                        # Sink the thread paths slightly into the foam of the back panel.
                        crossing = np.minimum(np.abs(np.sin(pi*(x+y+.864)/.091)),
                                              np.abs(np.sin(pi*(x-y-.864)/.091)))
                        z = z+.0065*(1.-np.exp(-7.*crossing**2))*full*np.maximum(0.,t)**2
            elif style=="neck":
                y = y*(.86+.23*u*u)
                z = z-.13*y+.016*u*u
            elif style=="lumbar":
                z = z+.034*u*u-.14*y+.015*full
                y = y*(.91+.095*u*u)
            elif style=="ear":
                x = x*(.72-.43*v)+side*.011*v
                z = z-.195*y
        return np.stack([x,y,z],-1)+center

    extent = np.array(half)
    for a,b,m in ((0,2,1),(1,0,2),(2,1,0)):
        for sign in (-1,1):
            def count(length: float) -> int:
                return max(15,int(length/.006)*2+1)
            u,v = np.meshgrid(np.linspace(-extent[a],extent[a],count(extent[a])),
                              np.linspace(-extent[b],extent[b],count(extent[b])))
            p = np.empty((*u.shape,3))
            p[:,:,a],p[:,:,b],p[:,:,m] = u,v,sign*extent[m]
            core = np.clip(p,r-extent,extent-r)
            p = core+unit(p-core)*r
            grid(group,mat,tailor(p),np.stack([u,v],-1),sign<0)
    if not edge:
        return
    # Welt follows the entire shaped contour, including the turned shoulder wings.
    inset = r*.38
    cut = r-(r*r-(r-inset)**2)**.5
    if seat:
        loop = perimeter(w-cut,d-cut,r-cut)
        points = np.column_stack([loop[:,0],np.full(len(loop),h-inset),loop[:,1]])
        up = (0.,1.,0.)
    else:
        loop = perimeter(w-cut,h-cut,r-cut)
        points = np.column_stack([loop,np.full(len(loop),d-inset)])
        up = (0.,0.,1.)
    cord(group,edge,tailor(points),.0045,up)
    if style=="shell":
        points[:,2] *= -1.
        cord(group,"Peach",tailor(points),.006,up)


def chair() -> None:
    undercarriage()
    hardware()
    pad("Satin",(0.,.444,.053),(.295,.057,.277),.045,"seat",edge="Rose")
    pad("Raspberry",(0.,.864,-.293),(.292,.388,.047),.044,"shell")
    pad("Latte",(0.,.864,-.234),(.221,.375,.041),.038,"insert",edge="Blush")
    for s in (-1.,1.):
        pad("Rose",(s*.27,.456,.057),(.044,.059,.27),.042,"lip",s)
        pad("Rose",(0.,.864,-.204),(.065,.379,.063),.055,"wing",s)
        pad("Berry",(s*.101,1.252,-.342),(.064,.072,.031),.027,"ear",s)
        pad("Peach",(s*.101,1.255,-.317),(.041,.046,.015),.014,"ear",s,edge="")
    pad("Cat",(0.,1.122,-.16),(.196,.086,.061),.054,"neck",edge="Rose")
    pad("Bow",(0.,.61,-.17),(.188,.086,.047),.051,"lumbar",edge="Berry")
    for group in ("Swivel","Back","Arms","Lift","Casters",*(f"{p}{i}" for p in ("Fork","Tyres") for i in range(5))):
        for obj in model.groups[group]:
            # Use one UV layer name before joining metal parts and sewn panels.
            obj.data.uv_layers.active.name = "Grain"
            obj.data.transform(Matrix.Translation(model.coords(CHAIR)))
        model.ORIGINS.setdefault(group,CHAIR)


if __name__=="__main__":
    desk()
    chair()
    occlusion(("Swivel","Back","Arms"))
    model.finish("Gaming_Corner")
