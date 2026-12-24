"""Build the desktop workstation in Blender 4.5, in desk-local Godot metres."""
from __future__ import annotations

from math import cos, pi, sin
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
from bedroom import V, box, turned
from gaming_corner import slab
from upholstery import fabric_mesh, unit

model.tints.update({"Porcelain":"fff8f0","Peony":"ec7b9b","Petal":"ffbbcf","Orchid":"bba7ef",
                    "Ink":"332337","Graphite":"61556c","Alloy":"b5a8bd","Champagne":"efb371",
                    "SoftLight":"fff0e4","Aura":"ff93c7","Glass":"b5a4ce","Display":"59465e",
                    "Braid":"e0cad1","Felt":"ddacce","Silicone":"764c6d","Rotor":"9679af",
                    "MousePink":"ffbbcf"})
CX, CY, CZ = -.134, 1.062, .17
RADIUS, WIDTH, HEIGHT = .90, .84, .36
MOUSE = (-.413,.755,-.154)


def arc(x: float, y: float, z: float) -> V:
    angle = x/RADIUS
    return CX+(RADIUS+z)*sin(angle), CY+y, CZ-RADIUS+(RADIUS+z)*cos(angle)


def curved_band(mat: str, half: float, low: float, high: float, near: float, far: float) -> None:
    pts: list[V] = []
    faces: list[tuple[int,...]] = []
    for i in range(97):
        x = half*(i/48-1.)
        for y,z in ((low,near),(low,far),(high,far),(high,near)):
            pts.append(arc(x,y,z))
        if i:
            a = (i-1)*4
            faces.extend((a+j,a+(j+1)%4,a+4+(j+1)%4,a+4+j) for j in range(4))
    n = len(pts)
    faces.extend([(0,1,2,3),(n-1,n-2,n-3,n-4)])
    model.solid("Monitor",mat,(0.,0.,0.),pts,faces,min(.002,(far-near)*.31),"x")


def cable(control: list[V], radius: float) -> None:
    t = np.linspace(0.,1.,49)[:,None]
    a,b,c,d = np.array(control)
    path = (1.-t)**3*a+3*t*(1.-t)**2*b+3*t*t*(1.-t)*c+t**3*d
    tangent = unit(np.gradient(path,axis=0))
    normal = unit(np.cross(tangent,[0.,0.,1.]))
    side = np.cross(tangent,normal)
    theta = np.arange(12)*pi/6
    hoop = normal[:,None,:]*np.cos(theta)[None,:,None]+side[:,None,:]*np.sin(theta)[None,:,None]
    mesh = path[:,None,:]+radius*hoop
    faces = [(i*12+j,i*12+(j+1)%12,(i+1)*12+(j+1)%12,(i+1)*12+j)
             for i in range(48) for j in range(12)]
    fabric_mesh("Cables","Braid",mesh.reshape(-1,3),faces,np.zeros((mesh.size//3,2)))


def monitor() -> None:
    # The glass and all bezel layers share the same cylindrical centre of curvature.
    curved_band("Petal",.435,-.208,.192,.008,.039)
    curved_band("Champagne",.434,-.206,.191,.005,.009)
    curved_band("Porcelain",.433,-.205,.190,.001,.006)
    curved_band("Ink",.425,-.185,.185,-.0004,.002)
    curved_band("Peony",.43,-.205,-.201,-.001,.001)
    pts: list[V] = []
    uv: list[tuple[float,float]] = []
    faces: list[tuple[int,...]] = []
    for i in range(97):
        u = i/96
        for j in (0,1):
            pts.append(arc((.5-u)*WIDTH,(.5-j)*HEIGHT,-.0012))
            uv.append((u,float(j)))
        if i:
            k = 2*i
            faces.append((k-2,k,k+1,k-1))
    model.fabric("Pixels","Display",pts,uv,faces)
    # The illuminated chin has a tiny paw emblem.
    paw("Monitor",CX,CY-.194,CZ-.0025,.0032,"Peony")
    x,y,z = arc(-.392,-.194,-.0025)
    turned("Monitor","SoftLight",(x,y,z),.0022,.003,"z",.0004)
    # Hinged pastel feet and height-adjustment post.
    slab("Stand","Silicone",(CX,.752,.154),(.253,.004,.181),.063,.001)
    slab("Stand","Petal",(CX,.76,.154),(.264,.013,.187),.063,.004)
    slab("Stand","Champagne",(CX,.767,.154),(.254,.003,.177),.057,.001)
    slab("Stand","Porcelain",(CX,.772,.154),(.245,.009,.17),.053,.003)
    slab("Stand","Petal",(CX,.909,.229),(.068,.278,.042),.019,.006)
    slab("Stand","Champagne",(CX,1.026,.231),(.05,.191,.036),.015,.004)
    turned("Stand","Alloy",(CX,1.062,.217),.038,.129,"x",.004)
    for s in (-1.,1.):
        turned("Stand","Petal",(CX+s*.065,1.062,.217),.031,.008,"x",.002)
        # Small silicone ear clips straddle the curved frame without covering the LCD.
        xx,yy,zz = arc(s*.34,.191,.017)
        for mat,scale,depth in (("Peony",1.,0.),("Petal",.91,-.004),("Porcelain",.67,-.007)):
            rim = [(xx+s*dx*scale,yy+dy*scale) for dx,dy in
                   ((-.043,-.002),(.043,-.002),(.041,.006),(.026,.064),(.021,.071),
                    (.013,.073),(.005,.069),(-.04,.011))]
            model.panel("Monitor",mat,rim,zz+depth,.008,.0026)
    cable([(CX-.033,.937,.22),(-.18,.726,.29),(-.553,.838,.224),(-.553,.753,.224)],.004)
    cable([(.48,.862,.255),(.41,.776,.318),(.014,.763,.282),(CX,.806,.247)],.0045)


def paw(group: str, x: float, y: float, z: float, r: float, mat: str) -> None:
    for u,v,size in ((0.,-.42,1.),(-1.08,.51,.36),(-.413,1.03,.4),(.413,1.03,.4),(1.08,.51,.36)):
        turned(group,mat,(x+u*r,y+v*r,z),r*size,.0012,"z",.00027,24)


def ring(group: str, mat: str, center: V, radius: float, thick: float) -> None:
    verts: list[V] = []
    faces: list[tuple[int,...]] = []
    for i in range(80):
        a = i*pi/40
        for j in range(8):
            b = j*pi/4
            r = radius+thick*cos(b)
            verts.append((r*cos(a),r*sin(a),thick*sin(b)))
            k = i*8+j
            m = i*8+(j+1)%8
            faces.append((k,(k+8)%640,(m+8)%640,m))
    model.solid(group,mat,center,verts,faces,0.)


def fan(i: int, x: float, y: float) -> None:
    name = f"Fan{i}"
    z = -.159
    turned("Chassis","Graphite",(x,y,z+.014),.061,.009,"z",.002,64)
    for j in range(9):
        outline: list[tuple[float,float]] = []
        for r,theta in ((.012,0.),(.036,-.18),(.054,-.12),(.055,.22),(.046,.32),(.025,.29),(.012,.45)):
            angle = theta+2*pi*j/9
            outline.append((x+r*cos(angle),y+r*sin(angle)))
        model.panel(name,"Rotor",outline,z+.004,.004,.001)
    model.ORIGINS[name] = (x,y,z+.004)
    for mat,r,w,d in (("Porcelain",.061,.004,.001),("Aura",.056,.0045,-.001),
                      ("SoftLight",.051,.001,.0),("Aura",.016,.0015,-.002)):
        ring("Chassis",mat,(x,y,z+d),r,w)
    turned("Chassis","Porcelain",(x,y,z),.015,.013,"z",.001)
    paw("Chassis",x,y,z-.0066,.005,"Peony")


def tower() -> None:
    x = .526
    for s in (-1.,1.):
        for e in (-1.,1.):
            turned("Chassis","Silicone",(x+.09*s,.762,.053+.169*e),.017,.024,"y",.003)
    # Three-quarter window cut into the left side with a metal shroud below.
    slab("Chassis","Petal",(x,.795,.053),(.251,.051,.427),.021,.006)
    slab("Chassis","Porcelain",(x,1.199,.053),(.251,.024,.427),.021,.006)
    box("Chassis","Petal",(x+.115,.999,.052),(.018,.402,.412),.006)
    box("Chassis","Graphite",(x+.096,.999,.046),(.012,.358,.342),.004)
    box("Chassis","Porcelain",(x,1.,.254),(.24,.395,.022),.007)
    for z in (-.13,.234):
        box("Chassis","Porcelain",(x-.117,1.,z),(.016,.398,.024),.004)
        for y in (.836,1.169):
            turned("Chassis","Champagne",(x-.128,y,z),.006,.008,"x",.001)
    # Inner board, heat sink, RGB memory, graphics card and shield.
    box("Chassis","Orchid",(x+.077,1.,.093),(.025,.292,.245),.004)
    for j in range(4):
        box("Chassis","Aura",(x+.049,1.084,.01+.018*j),(.036,.138,.011),.003)
    for i in range(3):
        for j in range(5):
            box("Chassis","Graphite",(x+.059,.986+.013*i,.025+.018*j),(.013,.008,.012),.001)
    for r,dx,mat in ((.064,.05,"Graphite"),(.058,.035,"Aura"),(.049,.03,"Porcelain"),
                     (.046,.025,"Orchid"),(.041,.022,"Graphite"),(.036,.018,"Petal")):
        turned("Chassis",mat,(x+dx,1.074,.148),r,.014,"x",.003,52)
    for a,b,r in ((0.,-.005,.012),(-.018,.007,.005),(-.007,.015,.005),(.007,.015,.005),(.018,.007,.005)):
        turned("Chassis","Porcelain",(x+.01,1.074+b,.148+a),r,.002,"x",.0004,32)
    box("Chassis","Graphite",(x,.946,.089),(.185,.061,.299),.008)
    box("Chassis","Aura",(x-.094,.953,.088),(.006,.007,.281),.002)
    for i in range(22):
        box("Chassis","Alloy",(x-.093,.932,-.035+i*.011),(.004,.017,.002),.0006)
    box("Chassis","Porcelain",(x,.848,.054),(.23,.075,.362),.004)
    for i in range(25):
        box("Chassis","Alloy",(x-.115,.849,-.05+.009*i),(.002,.018,.003),.0007)
    box("SideGlass","Glass",(x-.122,1.003,.05),(.004,.369,.347),.001)
    # Recessed front fan panel, power indicator and rear exhaust slots.
    box("Chassis","Petal",(x,1.001,-.128),(.236,.376,.05),.009)
    box("Chassis","Ink",(x,1.001,-.147),(.166,.379,.009),.004)
    for i in range(3):
        fan(i,x,.871+i*.13)
    for s in (-1.,1.):
        box("Chassis","Porcelain",(x+.1*s,1.,-.152),(.032,.389,.022),.008)
        box("Chassis","Aura",(x+.085*s,1.,-.164),(.004,.378,.003),.001)
    for i in range(18):
        box("Chassis","Graphite",(x,1.211,.055+i*.009),(.171,.002,.0038),.0008)
    for i in range(2):
        box("Chassis","Ink",(x+.022+.036*i,1.211,-.093),(.02,.002,.008),.001)
    turned("Chassis","Aura",(x-.065,1.212,-.093),.015,.003,"y",.001)
    turned("Chassis","Peony",(x-.065,1.214,-.093),.011,.003,"y",.001)

def label(group: str, text: str, center: V) -> None:
    font = bpy.data.curves.new(group,"FONT")
    font.body = text
    font.align_x = "CENTER"
    font.align_y = "CENTER"
    font.size = .0083 if len(text)<=1 else .0052 if len(text)<=3 else .0044
    font.resolution_u = 3
    font.extrude = .000025
    obj = bpy.data.objects.new(group,font)
    bpy.context.collection.objects.link(obj)
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.curves.remove(font)
    for v in mesh.vertices:
        v.co = model.coords(center)+model.coords((-v.co.x,v.co.z,v.co.y))
    mesh.uv_layers.new(name="Grain")
    ink = bpy.data.objects.new(group,mesh)
    ink.data.materials.append(model.material("Ink"))
    bpy.context.collection.objects.link(ink)
    model.groups[group].append(ink)


def keyboard() -> None:
    # 65 percent layout with standard 19.05 mm pitch, staggered rows and independent caps.
    rows = [
        ["Esc",*"1234567890-=","Back","Del"],
        ["Tab",*"QWERTYUIOP[]",chr(92),"Home"],
        ["Caps",*"ASDFGHJKL;'","Enter","PgUp"],
        ["Shift",*"ZXCVBNM,./","Shift","Up","PgDn"],
        ["Ctrl","Win","Alt","Space","Fn","Alt","Ctrl","Left","Down","Right"]]
    widths = {(0,13):2.,(1,0):1.5,(1,13):1.5,(2,0):1.75,(2,12):2.25,
              (3,0):2.25,(3,11):1.75,(4,0):1.25,(4,1):1.25,(4,2):1.25,(4,3):6.25}
    pitch = .01905
    x,z = -.089,-.151
    slab("Keyboard","Silicone",(x,.757,z),(.313,.004,.105),.01,.0012)
    slab("Keyboard","Peony",(x,.763,z),(.327,.011,.116),.011,.003)
    slab("Keyboard","Aura",(x,.769,z),(.326,.002,.114),.011,.0006)
    slab("Keyboard","Petal",(x,.773,z),(.325,.007,.114),.011,.0024)
    slab("Keyboard","Graphite",(x,.776,z),(.309,.004,.099),.005,.0016)
    count = 0
    for row,keys in enumerate(rows):
        start = 8.
        for col,key in enumerate(keys):
            name = f"Key{count:02d}"
            count += 1
            units = widths.get((row,col),1.)
            mat = ("Peony" if key in ("Esc","Enter") else "Orchid" if key in ("Down","Up","Right","Left")
                   else "Petal" if len(key)>1 else "Porcelain")
            xx,zz = x+pitch*(start-units/2),z+pitch*(2-row)
            start -= units
            yy = .787+.00054*(row-3)**2
            size = units*pitch-.0016
            box("Keyboard","Aura",(xx,.779,zz),(size-.002,.003,.015),.00085)
            box(name,mat,(xx,yy-.003,zz),(size,.012,.0174),.0021)
            box(name,mat,(xx,yy+.002,zz),(size-.0016,.006,.0155),.0024,round_edge=True)
            model.ORIGINS[name] = (xx,yy,zz)
            if key=="Space":
                turned(name,"Peony",(xx,yy+.005,zz),.003,.0005,"y",.0001)
                for i in range(3):
                    turned(name,"Peony",(xx+(i-1)*.003,yy+.005,zz+.004),.0012,.0005,"y",.0001)
            else:
                label(name,key,(xx,yy+.00512,zz))
        assert abs(start+8.)<1.e-5, (row,start)
    assert count==68


def mouse() -> None:
    x,y,z = MOUSE
    # Smooth variable cross-sections for the thumb waist, palm arch and twin click shells.
    def shell(group: str, mat: str, a: float, b: float, lo: float, hi: float, offset: float) -> None:
        # Concentrate loops around the curved tips. Inset the dark lining on every axis.
        ramp = np.sin(np.linspace(np.arcsin(a),np.arcsin(b),49))
        t,phi = np.meshgrid(ramp,np.linspace(lo,hi,49))
        shrink = .966 if mat=="Ink" else 1.
        edge = np.maximum(.0001,1.-t**4)**.42
        half_width = .0325*edge*(1.-.125*np.exp(-((t-.22)/.48)**2))
        h = .035*edge*(1.-.28*t)
        xx = x+half_width*np.sin(phi)*shrink
        zz = z+t*.057*shrink
        yy = y+.006+offset+h*np.maximum(np.cos(phi),0.)**.73
        pts = np.stack([xx,yy,zz],axis=-1)
        uvs = np.stack([t,phi],axis=-1)
        faces = [(i,i+1,i+50,i+49) for i in range(49*48) if i%49!=48]
        fabric_mesh(group,mat,pts.reshape(-1,3),faces,uvs.reshape(-1,2))
        model.groups[group][-1].data.uv_layers.active.name = "Grain"

    slab("Mouse","Silicone",(x,y+.003,z),(.056,.006,.106),.025,.002)
    slab("Mouse","Aura",(x,y+.006,z),(.058,.003,.107),.026,.001)
    shell("Mouse","Ink",-1.,1.,-pi/2,pi/2,-.001)
    shell("Mouse","MousePink",-1.,-.02,-pi/2,pi/2,.0005)
    for s,group in ((1.,"Primary"),(-1.,"Secondary")):
        shell(group,"Porcelain",-.01,1.,s*.026,s*pi/2,.0006)
        model.ORIGINS[group] = (x,y+.041,z)
    for zz in (-.004,.009):
        box("Mouse","Peony",(x+.028,y+.016,z+zz),(.005,.004,.01),.0018)
    ax = (x,y+.032,z+.026)
    turned("Wheel","Silicone",ax,.009,.009,"x",.0012,48)
    for side in (-1,1):
        turned("Wheel","Aura",(x+side*.004,ax[1],ax[2]),.0085,.001,"x",.0004)
    for j in range(24):
        a = pi*j/12
        turned("Wheel","Graphite",(x,ax[1]+.0089*cos(a),ax[2]+.0089*sin(a)),.00045,.006,"x",.0001,8)
    model.ORIGINS["Wheel"] = ax
    model.ORIGINS["Mouse"] = MOUSE


if __name__=="__main__":
    monitor()
    tower()
    slab("Mat","Peony",(-.158,.7516,-.139),(.862,.0032,.335),.025,.001)
    slab("Mat","Felt",(-.158,.7541,-.139),(.858,.0018,.331),.024,.0006)
    keyboard()
    mouse()
    # Smooth the small bevels while preserving sharp edges and flat printed legends.
    for group,items in model.groups.items():
        if group in ("Cables","Pixels","Primary","Secondary","Mouse"):
            continue
        for item in items:
            mesh = item.data
            if mesh.materials[0].name=="Ink":
                continue
            mesh.polygons.foreach_set("use_smooth",np.ones(len(mesh.polygons),dtype=bool))
            mesh.set_sharp_from_angle(angle=.78)
    model.finish("Computer")
