"""Build the bedroom shell and wall decor with Blender 4.5. Coordinates below are Godot metres."""
from __future__ import annotations

from math import atan2, cos, exp, hypot, sin, pi
from pathlib import Path
from random import Random
from collections import defaultdict
import bmesh
import bpy
from mathutils import Matrix, Vector

BASE = Path(__file__).resolve().parents[1]
TEX = BASE/"desktop"/"surfaces"
OUT = BASE/".local"/"world"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.context.scene.unit_settings.system = "METRIC"
V = tuple[float, float, float]
groups: dict[str, list[bpy.types.Object]] = defaultdict(list)
shades: dict[str, bpy.types.Material] = {}
rng = Random(530)
W, D, H = 2.30, 2.60, 2.76
HINGE = (1.52, 0., -2.594)
POCKET_Z = -1.30
POCKET_HALF = .40
CASING = POCKET_HALF+.07
ORIGINS: dict[str, V] = {"Leaf": HINGE, "Handles": (.668, 1.005, -2.624),
                         "Latch": (.595, 1.005, -2.624),
                         "PocketLeaf": (W+.09, .984, POCKET_Z-.015)}
tints = {"Lime":"efe8db","Oak":"c08e61","Walnut":"8e5a36","Floor":"c99b70",
         "Dark":"342a26","Bronze":"886442","Brass":"d9b27b",
         "Gasket":"211914","Roof":"ffffff","Enamel":"fff2da","Matboard":"fffbf6",
         "Art":"e0bfd9","View":"addbff","Voile":"d78597","Glow":"fff4c5","Washi":"ffdfd8",
         "PetalBlush":"f8bfd0","RoofGlow":"fff3d1","StarGlow":"ffe9a8"}


def coords(p: V) -> Vector:
    return Vector((p[0],-p[2],p[1]))


def material(name: str) -> bpy.types.Material:
    if name in shades:
        return shades[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    rgb = tuple((b/255.)**2.2 for b in bytes.fromhex(tints[name]))
    mat.diffuse_color = (*rgb,1.)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb,1.)
    bsdf.inputs["Roughness"].default_value = .42
    if name in ("Bronze","Brass"):
        bsdf.inputs["Metallic"].default_value = .84
    shades[name] = mat
    return mat


def solid(group: str, mat: str, center: V, points: list[V], faces: list[tuple[int,...]],
          bevel: float, grain: str = "y", roll: float = 0., scale: float = 1.,
          round_edge: bool = False) -> None:
    # UV direction follows each board before its pitch or mitre transform.
    mesh = bpy.data.meshes.new(group)
    mesh.from_pydata([coords(p) for p in points],[],faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    if bevel:
        edges = [e for e in bm.edges if e.calc_face_angle(0.)>.38]
        options = {"profile":.5, "segments":8} if round_edge else {"segments":3}
        bmesh.ops.bevel(bm,geom=edges,offset=bevel,affect="EDGES",clamp_overlap=True,**options)
    bm.normal_update()
    uv = bm.loops.layers.uv.new("Grain")
    du, dv = rng.random(),rng.random()
    for face in bm.faces:
        for loop in face.loops:
            x,mz,y = loop.vert.co
            z = -mz
            if mat=="Lime":
                u = x+center[0] if abs(face.normal.x)<.707 else z+center[2]
                v = y+center[1]
                loop[uv].uv = (u/2.23,v/2.23)
            elif mat=="Floor":
                loop[uv].uv = ((x+center[0])/3.06+.14,(z+center[2])/3.06)
            else:
                a,b = {"y":(x+z,y),"x":(z+y,x),"z":(x+y,z)}[grain]
                loop[uv].uv = (du+a/scale,dv+b/scale)
    transform = Matrix.Translation(coords(center)) @ Matrix.Rotation(roll,4,"Y")
    bm.transform(transform)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(group,mesh)
    obj.data.materials.append(material(mat))
    bpy.context.collection.objects.link(obj)
    groups[group].append(obj)


def box(group: str, mat: str, center: V, size: V, radius: float = .001, grain: str = "y",
        roll: float = 0., scale: float = 1.83, round_edge: bool = False) -> None:
    x,y,z = (d*.5 for d in size)
    pts = [(i*x,j*y,k*z) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    sides = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    solid(group,mat,center,pts,sides,radius,grain,roll,scale,round_edge)


def panel(group: str, mat: str, outline: list[tuple[float,float]], z: float, depth: float,
          bevel: float = 0.) -> None:
    n = len(outline)
    pts = [(x,y,d) for d in (-depth*.5,depth*.5) for x,y in outline]
    faces = [tuple(range(n)),tuple(range(n,2*n))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    solid(group,mat,(0.,0.,z),pts,faces,bevel)


def turned(group: str, mat: str, center: V, radius: float, width: float, axis: str,
           bevel: float = .0005, segments: int = 32) -> None:
    pts: list[V] = []
    for h in (-width*.5,width*.5):
        for i in range(segments):
            u,v = radius*cos(2*pi*i/segments),radius*sin(2*pi*i/segments)
            pts.append({"x":(h,u,v),"y":(u,h,v),"z":(u,v,h)}[axis])
    n = segments
    faces = [tuple(range(n)),tuple(range(n,2*n))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    solid(group,mat,center,pts,faces,bevel)


def shell() -> None:
    box("Deck","Floor",(0,-.072,0),(4.96,.144,5.56),.001)
    front = [(-2.48,-.002),(-2.48,H),(2.48,H),(2.48,-.002)]
    panel("EndWalls","Lime",front,D+.09,.18)
    # Cut the opening into one continuous wall to avoid face seams.
    panel("EndWalls","Lime",front+[(1.568,-.002),(1.568,2.178),(.548,2.178),(.548,-.002)],-D-.09,.18)
    # Two skins leave a continuous 64 mm pocket behind the left jamb.
    left,right = POCKET_Z-(POCKET_HALF+.034),POCKET_Z+(POCKET_HALF+.034)
    for s in (-1,1):
        box("Sides","Lime",(W+.09+s*.061,H*.5,(left-D)/2),(.058,H,D+left),0.)
    box("Sides","Lime",(W+.09,H*.5,(right+D)/2),(.18,H,D-right),0.)
    box("Sides","Lime",(W+.09,(H+2.)/2,POCKET_Z),(.18,H-2.,2*POCKET_HALF+.068),0.)
    for lo,hi,bottom,top in ((-D,-.96,0.,H),(1.20,D,0.,H),(-.96,1.20,0.,.88),(-.96,1.20,2.32,H)):
        box("Sides","Lime",(-W-.09,(bottom+top)/2,(lo+hi)/2),(.18,top-bottom,hi-lo),0.)
    for side,lo,hi in ((-1,-D,D),(1,-D,POCKET_Z-CASING),(1,POCKET_Z+CASING,D)):
        box("Skirting","Oak",(side*(W-.008),.042,(lo+hi)/2),(.016,.084,hi-lo),.0018,"z")
        box("Skirting","Dark",(side*(W-.004),.086,(lo+hi)/2),(.008,.005,hi-lo),.0006,"z")
    for z,lo,hi in ((D,-W,W),(-D,-W,.527),(-D,1.589,W)):
        sign = 1 if z>0 else -1
        box("Skirting","Oak",((hi+lo)/2,.042,z-sign*.008),(hi-lo,.084,.016),.0018,"x")
        box("Skirting","Dark",((hi+lo)/2,.086,z-sign*.004),(hi-lo,.005,.008),.0006,"x")


def roof() -> None:
    # One unbroken white slab. Its underside is the interior ceiling.
    box("FlatRoof","Roof",(0.,H+.092,0.),(5.04,.184,5.64),.0026)


def doorway() -> None:
    for s in (-1,1):
        x = 1.058+s*.488
        box("Jamb","Oak",(x,1.087,-2.691),(.044,2.174,.194),.0017)
        box("Jamb","Walnut",(1.058+s*.459,1.064,-2.712),(.015,2.128,.130),.0015)
        box("Jamb","Gasket",(1.058+s*.46,1.064,-2.647),(.012,2.128,.004),.0008)
    box("Jamb","Oak",(1.058,2.154,-2.691),(.935,.048,.194),.0016,"x")
    box("Jamb","Walnut",(1.058,2.123,-2.712),(.91,.014,.13),.001,"x")
    for z in (-2.589,-2.795):
        # Casing corners meet on a 45-degree mitre.
        for s in (-1,1):
            inner,outer = 1.058+s*.477,1.058+s*.544
            panel("Casing","Oak",[(inner,0.),(outer,0.),(outer,2.207),(inner,2.14)],z,.023,.0015)
        box("Casing","Oak",(1.058,2.174,z),(.953,.066,.022),.0015,"x")
        for s in (-1,1):
            panel("Casing","Oak",[(1.058+s*.477,2.141),(1.058+s*.477,2.207),
                                  (1.058+s*.543,2.207)],z,.022,.00025)
    box("Sill","Oak",(1.058,.002,-2.689),(.936,.008,.202),.0016,"x")
    # Solid core with vertical-grain face panels and an inset reeded stile.
    box("Leaf","Walnut",(1.058,1.069,-2.624),(.924,2.114,.038),.0025)
    for d in (-1,1):
        z = -2.624+d*.021
        for lo,hi in ((.598,.765),(.768,1.331),(1.471,1.518)):
            box("Leaf","Walnut",((lo+hi)/2,1.069,z),(hi-lo,2.11,.005),.001,"y",scale=2.19)
        box("Leaf","Gasket",(1.401,1.069,z),(.134,2.11,.004),.0004)
        for i in range(9):
            box("Leaf","Walnut",(1.341+i*.015,1.069,z+.002*d),(.011,2.11,.006),.0019)
        for x in (.7665,1.3325,1.4695):
            box("Leaf","Bronze",(x,1.069,z),(.0015,2.11,.002),.0003)
        hardware(d)
    for h in (.24,1.063,1.893):
        for i in range(5):
            g = "Leaf" if i%2 else "Jamb"
            turned(g,"Bronze",(1.52,h+(i-2)*.021,-2.594),.008,.0206,"y")
        for s in (-1,1):
            turned("Jamb","Brass",(1.52,h+s*.053,-2.594),.008,.002,"y")
        box("Leaf","Bronze",(1.5198,h,-2.623),(.0018,.105,.042),.0003)
    box("Leaf","Bronze",(.596,1.005,-2.624),(.002,.117,.031),.0005)
    box("Latch","Brass",(.591,1.005,-2.624),(.015,.021,.014),.003)
    box("Jamb","Bronze",(.592,1.005,-2.618),(.0024,.082,.056),.0006)
    box("Jamb","Dark",(.5935,1.005,-2.624),(.001,.026,.017),.0004)


def pocket_door() -> None:
    """A top-hung timber slider, flanked by split jambs at the pocket mouth."""
    x,y,z = ORIGINS["PocketLeaf"]
    c = POCKET_Z
    half = POCKET_HALF
    panel_width = 2*half-.18
    box("Jamb","Oak",(x,.98,c+(half+.017)),(.192,1.96,.034),.0016)
    box("Jamb","Dark",(x,.98,c+(half-.001)),(.045,1.96,.002),.0004)
    box("Jamb","Oak",(x,1.98,c),(.192,.04,2*half+.068),.0016,"z")
    box("Jamb","Bronze",(x,1.959,c),(.05,.002,2*half),.0004,"z")
    box("Sill","Oak",(x,.002,c),(.19,.009,2*half),.0015,"z")
    for s in (-1,1):
        box("Jamb","Oak",(x+s*.062,.98,c-(half+.017)),(.068,1.96,.034),.0016)
        box("Jamb","Gasket",(x+s*.025,.98,c-(half+.01)),(.006,1.96,.01),.0007)
        face = x+s*.100
        for edge in (-1,1):
            box("Casing","Oak",(face,.985,c+edge*(half+.04)),(.022,1.97,.06),.002)
            box("Casing","Walnut",(face+s*.012,.985,c+edge*(half+.022)),(.004,1.97,.006),.0008)
        box("Casing","Oak",(face,2.,c),(.022,.06,2*CASING),.002,"z")
        box("Casing","Walnut",(face+s*.012,1.982,c),(.004,.006,2*CASING),.0008,"z")
        box("Sill","Brass",(x+s*.029,.0065,c),(.004,.001,2*half-.004),.0003,"z")

    g = "PocketLeaf"
    # The leading stile has a real mortise. A flush pull on each side clears the seals.
    box(g,"Walnut",(x,y,z-(half-.039)),(.04,1.944,.102),.002)
    for offset in (half-.074,half-.004):
        box(g,"Walnut",(x,y,z+offset),(.04,1.944,.032),.0012)
    pull = z+(half-.039)
    for lo,hi in ((.012,.915),(1.065,1.956)):
        box(g,"Walnut",(x,(lo+hi)/2,pull),(.04,hi-lo,.038),.0012)
    box(g,"Dark",(x,.99,pull),(.012,.15,.038),.001)
    for lo,hi in ((.012,.126),(.694,.762),(1.879,1.956)):
        box(g,"Walnut",(x,(lo+hi)/2,z),(.04,hi-lo,panel_width),.0018,"z")
    box(g,"Oak",(x,.41,z),(.023,.568,panel_width),.0015)
    box(g,"Washi",(x,1.3205,z),(.012,1.117,panel_width),.0009)
    for s in (-1,1):
        for edge in (-1,1):
            box(g,"Brass",(x+s*.020,.99,pull+edge*.020),(.002,.16,.005),.0007)
            box(g,"Bronze",(x+s*.013,.99,pull+edge*.018),(.014,.15,.002),.0005)
            box(g,"Brass",(x+s*.020,.99+edge*.0775,pull),(.002,.005,.036),.0007,"z")
            box(g,"Oak",(x+s*.012,1.3205,z+edge*panel_width/6),(.012,1.117,.012),.001,"y")
        for h in (.846,1.083,1.3205,1.558,1.795):
            box(g,"Oak",(x+s*.014,h,z),(.011,.012,panel_width),.001,"z")
        for i in range(-7,8):
            box(g,"Walnut",(x+s*.014,.41,z+i*panel_width/16),(.005,.568,.008),.0014)
        box(g,"Brass",(x+s*.020,.727,z),(.001,.003,panel_width-.002),.0003,"z")


def hardware(d: int) -> None:
    x,h = .668,1.005
    def depth(mm: float) -> float:
        return -2.624+d*.001*mm
    for mat,rad,mm,thick in (("Dark",.027,24.,.003),("Bronze",.026,27.,.006),
                             ("Brass",.024,30.,.0012),("Bronze",.0227,31.,.002)):
        turned("Leaf",mat,(x,h,depth(mm)),rad,thick,"z",.00045,48)
    for dy in (-.017,.017):
        turned("Leaf","Brass",(x,h+dy,depth(32)),.0022,.001,"z",.00025)
        box("Leaf","Dark",(x,h+dy,depth(32.51)),(.0024,.00043,.0002),.00005)
    turned("Handles","Bronze",(x,h,depth(50)),.0106,.039,"z",.0012)
    turned("Handles","Brass",(x,h,depth(36)),.0115,.003,"z")
    box("Handles","Bronze",(x+.055,h,depth(73)),(.134,.021,.019),.007,"x")
    box("Handles","Brass",(x+.063,h,depth(82.45)),(.105,.003,.001),.0004,"x")


def fabric(group: str, mat: str, points: list[V], uvs: list[tuple[float,float]],
           faces: list[tuple[int,...]]) -> None:
    """Open surfaces with top-left UV origin for use in Godot."""
    mesh = bpy.data.meshes.new(group)
    mesh.from_pydata([coords(p) for p in points],[],faces)
    mesh.update()
    layer = mesh.uv_layers.new(name="Grain")
    for loop in mesh.loops:
        u,v = uvs[loop.vertex_index]
        layer.data[loop.index].uv = u,1.-v
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(group,mesh)
    obj.data.materials.append(material(mat))
    bpy.context.collection.objects.link(obj)
    groups[group].append(obj)


def mouldings() -> None:
    # Painted skirting panels, beaded chair rail and picture moulding.
    for axis,wall,lo,hi in (("x",D,-W,W),("x",-D,-W,.514),("x",-D,1.602,W),
                            ("z",W,-D,POCKET_Z-CASING),("z",W,POCKET_Z+CASING,D),("z",-W,-D,D)):
        sign = 1 if wall<0 else -1
        def trim(mid: float, length: float, y: float, height: float, depth: float) -> None:
            loc = wall+sign*depth*.5
            c = (mid,y,loc) if axis=="x" else (loc,y,mid)
            size = (length,height,depth) if axis=="x" else (depth,height,length)
            box("Millwork","Enamel",c,size,.0019,axis)
        for y,h,d in ((.70,.042,.018),(.735,.03,.033),(.758,.016,.042)):
            trim((hi+lo)*.5,hi-lo,y,h,d)
        if lo==(-W if axis=="x" else -D):
            start,end = (-W,W) if axis=="x" else (-D,D)
            for y,h,d in ((2.723,.074,.023),(2.745,.03,.042),(2.682,.016,.031)):
                trim((end+start)*.5,end-start,y,h,d)
        count = round((hi-lo)/.58)
        for i in range(count+1):
            mid = lo+.025+(hi-lo-.05)*i/count
            trim(mid,.044,.384,.592,.012)


def gallery() -> None:
    # The horizontal axis of every mount points to the viewer's right.
    for index,center,side,r in ((0,(-1.495,1.625,D),.855,(-1.,0.,0.)),
                                (1,(-1.307,1.69,-D),.682,(1.,0.,0.)),
                                (2,(-.523,1.69,-D),.682,(1.,0.,0.)),
                                (3,(W,1.58,.04),.964,(0.,0.,1.))):
        def point(x: float, y: float, depth: float) -> V:
            return center[0]+r[0]*x-r[2]*depth,center[1]+y,center[2]+r[2]*x+r[0]*depth
        def piece(mat: str, x: float, y: float, w: float, h: float, depth: float, t: float) -> None:
            size = (w,h,t) if r[0] else (t,h,w)
            grain = ("x" if r[0] else "z") if w>h else "y"
            box("Frames",mat,point(x,y,depth),size,min(.002,t*.31),grain)
        piece("Walnut",0.,0.,side-.008,side-.008,.012,.021)
        piece("Matboard",0.,0.,side-.038,side-.038,.025,.007)
        a = side*.427
        for s in (-1,1):
            piece("Oak",s*(side-.024)/2,0.,.024,side,.026,.044)
            piece("Oak",0.,s*(side-.024)/2,side-.048,.024,.026,.044)
            piece("Brass",s*(a+.002),0.,.004,a*2+.008,.029,.003)
            piece("Brass",0.,s*(a+.002),a*2,.004,.029,.003)
        # Bleed-safe crop inside a 2 x 2 sheet of original prints.
        corners = [(-1,1),(1,1),(1,-1),(-1,-1)]
        fabric("Prints","Art",[point(x*a,y*a,.029) for x,y in corners],
               [(.25+.5*(index%2)+x*.245,.25+.5*(index//2)-y*.245) for x,y in corners],
               [(3,2,1,0)])


def fairy_lights() -> None:
    # The cord hangs from three brass pins above the two bedside pictures.
    for x in (-2.035,-.915,.205):
        turned("Garland","Brass",(x,2.45,-2.567),.012,.066,"z")
    for center in (-1.475,-.355):
        def cord(t: float) -> V:
            return center+t*.56,2.236+.214*t*t,-2.548
        for i in range(40):
            a,b = Vector(cord(i*.05-1.)),Vector(cord((i+1)*.05-1.))
            box("Garland","Bronze",tuple((a+b)*.5),((b-a).length+.001,.004,.004),0.,
                "x",-atan2(b.y-a.y,b.x-a.x))
        for i in range(8):
            x,y,z = cord((i-3.5)*.25)
            turned("Garland","Bronze",(x,y-.009,z),.007,.019,"y",.001,12)
            turned("Garland","Glow",(x,y-.033,z),.016,.036,"y",.014,20)


def smooth_solid(group: str, mat: str, center: V, points: list[V], faces: list[tuple[int,...]],
                 smooth: bool = True, yaw: float = 0.) -> None:
    mesh = bpy.data.meshes.new(group)
    mesh.from_pydata([coords(p) for p in points],[],faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.normal_update()
    uv = bm.loops.layers.uv.new("Grain")
    for face in bm.faces:
        for loop in face.loops:
            x,mz,y = loop.vert.co
            loop[uv].uv = ((x-mz)*2.+.5,y*2.+.5)
    transform = Matrix.Translation(coords(center)) @ Matrix.Rotation(yaw,4,"Z")
    bm.transform(transform)
    bmesh.ops.triangulate(bm,faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    mesh.update()
    obj = bpy.data.objects.new(group,mesh)
    obj.data.materials.append(material(mat))
    bpy.context.collection.objects.link(obj)
    groups[group].append(obj)


def lathe(group: str, mat: str, center: V, profile: list[tuple[float,float]],
          segments: int = 24) -> None:
    pts: list[V] = []
    rings: list[list[int]] = []
    for r,y in profile:
        if r <= 1e-6:
            idx = len(pts)
            pts.append((0.,y,0.))
            rings.append([idx])
        else:
            start = len(pts)
            for i in range(segments):
                a = 2.*pi*i/segments
                pts.append((r*cos(a),y,r*sin(a)))
            rings.append(list(range(start,start+segments)))
    faces: list[tuple[int,...]] = []
    if len(rings[0]) > 1:
        faces.append(tuple(rings[0]))
    if len(rings[-1]) > 1:
        faces.append(tuple(reversed(rings[-1])))
    for r0,r1 in zip(rings,rings[1:]):
        if len(r0) == 1 and len(r1) > 1:
            p = r0[0]
            for i in range(segments):
                faces.append((p,r1[i],r1[(i+1)%segments]))
        elif len(r0) > 1 and len(r1) == 1:
            p = r1[0]
            for i in range(segments):
                faces.append((r0[i],p,r0[(i+1)%segments]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                j = (i+1)%segments
                faces.append((r0[i],r1[i],r1[j],r0[j]))
    smooth_solid(group,mat,center,pts,faces,True)


def torus_ring(group: str, mat: str, center: V, major_r: float, minor_r: float,
               major_seg: int = 36, minor_seg: int = 10) -> None:
    pts: list[V] = []
    for i in range(major_seg):
        a = 2.*pi*i/major_seg
        ca,sa = cos(a),sin(a)
        for j in range(minor_seg):
            b = 2.*pi*j/minor_seg
            r = major_r+minor_r*cos(b)
            pts.append((r*ca,minor_r*sin(b),r*sa))
    faces: list[tuple[int,...]] = []
    for i in range(major_seg):
        ni = (i+1)%major_seg
        for j in range(minor_seg):
            nj = (j+1)%minor_seg
            faces.append((i*minor_seg+j,ni*minor_seg+j,ni*minor_seg+nj,i*minor_seg+nj))
    smooth_solid(group,mat,center,pts,faces,True)


def blossom_petals(group: str, mat: str, center: V, count: int, inner_r: float,
                   outer_r: float, base_y: float, tip_y: float, cup: float,
                   half_angle: float, thick: float, phase: float = 0.) -> None:
    nu,nv = 7,6
    for k in range(count):
        a0 = phase+2.*pi*k/count
        pts: list[V] = []
        top_grid: list[list[int]] = []
        bot_grid: list[list[int]] = []
        for iu in range(nu+1):
            t = iu/nu
            w = (sin(pi*t)**.62)*(0.92+0.16*t) if 0. < t < 1. else 0.
            top_row: list[int] = []
            bot_row: list[int] = []
            for iv in range(nv+1):
                s = 2.*iv/nv-1.
                r = inner_r+(outer_r-inner_r)*(t-0.055*s*s*sin(pi*t))
                y = base_y+(tip_y-base_y)*(t**1.12)-cup*sin(pi*t)*(1.-0.58*s*s)
                a = a0+s*half_angle*w
                th = thick*(.55+.45*sin(pi*t))*(1.-.35*s*s)
                top_row.append(len(pts))
                pts.append((r*cos(a),y+th*.5,r*sin(a)))
                bot_row.append(len(pts))
                pts.append((r*cos(a),y-th*.5,r*sin(a)))
            top_grid.append(top_row)
            bot_grid.append(bot_row)
        faces: list[tuple[int,...]] = []
        for iu in range(nu):
            for iv in range(nv):
                faces.append((top_grid[iu][iv],top_grid[iu+1][iv],top_grid[iu+1][iv+1],top_grid[iu][iv+1]))
                faces.append((bot_grid[iu][iv],bot_grid[iu][iv+1],bot_grid[iu+1][iv+1],bot_grid[iu+1][iv]))
        for iu in range(nu):
            faces.append((top_grid[iu][0],bot_grid[iu][0],bot_grid[iu+1][0],top_grid[iu+1][0]))
            faces.append((top_grid[iu][nv],top_grid[iu+1][nv],bot_grid[iu+1][nv],bot_grid[iu][nv]))
        for iv in range(nv):
            faces.append((top_grid[0][iv],top_grid[0][iv+1],bot_grid[0][iv+1],bot_grid[0][iv]))
            faces.append((top_grid[nu][iv],bot_grid[nu][iv],bot_grid[nu][iv+1],top_grid[nu][iv+1]))
        smooth_solid(group,mat,center,pts,faces,True)


def puffy_star(group: str, mat: str, center: V, outer_r: float, inner_r: float,
               thick: float, yaw: float = 0.) -> None:
    pts: list[V] = []
    edge: list[int] = []
    front: list[int] = []
    back: list[int] = []
    for i in range(10):
        a = pi*.5+2.*pi*i/10.
        r = outer_r if i%2==0 else inner_r
        cx,cy = r*cos(a),r*sin(a)
        edge.append(len(pts))
        pts.append((cx,cy,0.))
        front.append(len(pts))
        pts.append((cx*.72,cy*.72,thick*.62))
        back.append(len(pts))
        pts.append((cx*.72,cy*.72,-thick*.62))
    cf = len(pts)
    pts.append((0.,0.,thick))
    cb = len(pts)
    pts.append((0.,0.,-thick))
    faces: list[tuple[int,...]] = []
    for i in range(10):
        j = (i+1)%10
        faces.append((edge[i],edge[j],front[j],front[i]))
        faces.append((front[i],front[j],cf))
        faces.append((edge[j],edge[i],back[i],back[j]))
        faces.append((back[j],back[i],cb))
    smooth_solid(group,mat,center,pts,faces,True,yaw)


def crescent_moon(group: str, mat: str, center: V, outer_r: float, thick: float,
                  yaw: float = 0.) -> None:
    steps = 22
    pts: list[V] = []
    outer: list[int] = []
    inner: list[int] = []
    front: list[int] = []
    back: list[int] = []
    for i in range(steps+1):
        u = i/steps
        a = -0.68*pi+1.36*pi*u
        ox,oy = outer_r*cos(a),outer_r*sin(a)
        arch = sin(pi*u)
        thickness_xy = outer_r*.36*arch
        ix,iy = (outer_r-thickness_xy)*cos(a),(outer_r-thickness_xy)*sin(a)
        # Shift crescent nicely around its visual centre.
        ox -= outer_r*.18
        ix -= outer_r*.18
        mx,my = .5*(ox+ix),.5*(oy+iy)
        dz = thick*.5*(.22+.78*arch)
        outer.append(len(pts))
        pts.append((ox,oy,0.))
        inner.append(len(pts))
        pts.append((ix,iy,0.))
        front.append(len(pts))
        pts.append((mx,my,dz))
        back.append(len(pts))
        pts.append((mx,my,-dz))
    faces: list[tuple[int,...]] = []
    for i in range(steps):
        faces.append((outer[i],outer[i+1],front[i+1],front[i]))
        faces.append((front[i],front[i+1],inner[i+1],inner[i]))
        faces.append((outer[i+1],outer[i],back[i],back[i+1]))
        faces.append((back[i+1],back[i],inner[i],inner[i+1]))
    smooth_solid(group,mat,center,pts,faces,True,yaw)


def wire_tube(group: str, mat: str, path: list[V], radius: float = .0024,
              sides: int = 6) -> None:
    pts: list[V] = []
    rings: list[list[int]] = []
    up = Vector((0.,1.,0.))
    for idx,p in enumerate(path):
        prev_p = Vector(path[max(0,idx-1)])
        next_p = Vector(path[min(len(path)-1,idx+1)])
        tangent = (next_p-prev_p).normalized()
        ref = up if abs(tangent.dot(up)) < .9 else Vector((1.,0.,0.))
        side = tangent.cross(ref).normalized()
        normal = side.cross(tangent).normalized()
        start = len(pts)
        for s in range(sides):
            ang = 2.*pi*s/sides
            off = (side*cos(ang)+normal*sin(ang))*radius
            pts.append((p[0]+off.x,p[1]+off.y,p[2]+off.z))
        rings.append(list(range(start,start+sides)))
    faces: list[tuple[int,...]] = [tuple(rings[0]),tuple(reversed(rings[-1]))]
    for r0,r1 in zip(rings,rings[1:]):
        for s in range(sides):
            ns = (s+1)%sides
            faces.append((r0[s],r1[s],r1[ns],r0[ns]))
    smooth_solid(group,mat,(0.,0.,0.),pts,faces,True)


def ceiling_lights() -> None:
    """Pastel sakura-blossom ceiling chandelier, corner flower lamps and starry fairy swags."""
    g = "CeilingLights"
    cx,cy,cz = 0.,H,.08
    # Central scalloped rosette medallion flush to the interior ceiling (y = 2.76).
    lathe(g,"Enamel",(cx,cy,cz),[(.295,0.),(.295,-.008),(.278,-.014),(.142,-.017),(.092,-.025),(0.,-.025)],48)
    for k in range(12):
        a = 2.*pi*k/12.
        lathe(g,"Enamel",(cx+.276*cos(a),cy,cz+.276*sin(a)),[(.048,0.),(.048,-.008),(.036,-.014),(0.,-.015)],14)
    torus_ring(g,"Brass",(cx,cy-.016,cz),.148,.007,40,8)
    # Brushed brass canopy & central collar.
    lathe(g,"Brass",(cx,cy,cz),[(.098,0.),(.094,-.014),(.068,-.030),(.048,-.044),(.056,-.056),(.074,-.066),(0.,-.066)],32)
    # Layered pastel sakura blossom shade: blush lower petals + cream upper petals.
    blossom_petals(g,"PetalBlush",(cx,cy,cz),8,.062,.312,-.052,-.184,.044,.41,.008,phase=0.)
    blossom_petals(g,"Enamel",(cx,cy,cz),8,.044,.244,-.028,-.114,.026,.43,.007,phase=pi/8.)
    # Soft frosted milk-glass cloud dome nested inside the petals.
    dome: list[tuple[float,float]] = []
    for i in range(15):
        th = .5*pi*i/14.
        r = .192*cos(th)
        y = -.058-.142*sin(th)
        dome.append((r,y))
    dome.append((0.,-.202))
    lathe(g,"RoofGlow",(cx,cy,cz),dome,36)
    # Slender brass halo ring with decorative beads around the blossom dome.
    torus_ring(g,"Brass",(cx,cy-.158,cz),.206,.0048,48,8)
    for k in range(8):
        a = 2.*pi*k/8.
        bx,bz = cx+.206*cos(a),cz+.206*sin(a)
        lathe(g,"Brass",(bx,cy-.158,bz),[(0.,.010),(.009,.005),(.010,0.),(.009,-.005),(0.,-.010)],10)
    # Centre dangling golden crescent moon + nested mini star below the frosted dome.
    lathe(g,"Brass",(cx,cy-.202,cz),[(.026,0.),(.016,-.012),(.005,-.022),(.0024,-.022),(.0024,-.074),(0.,-.074)],14)
    crescent_moon(g,"Brass",(cx,cy-.308,cz),.036,.010,yaw=.68)
    puffy_star(g,"StarGlow",(cx+.009,cy-.305,cz+.007),.013,.0058,.0042,yaw=.68)
    # Four puffy glowing star charms + four frosted pearl-drop orbs hanging from the halo ring.
    star_drops = (.362,.326,.370,.334)
    for k,drop in enumerate(star_drops):
        a = pi*.25+k*pi*.5
        sx,sz = cx+.204*cos(a),cz+.204*sin(a)
        top_y = cy-.158
        star_y = cy-drop
        wire_tube(g,"Brass",[(sx,top_y,sz),(sx,star_y+.020,sz)],.0018,6)
        lathe(g,"Brass",(sx,star_y+.021,sz),[(.005,0.),(.007,-.005),(0.,-.007)],10)
        puffy_star(g,"StarGlow",(sx,star_y,sz),.024,.0108,.0085,yaw=a+pi*.32)
    pearl_drops = (.292,.272,.300,.280)
    for k,drop in enumerate(pearl_drops):
        a = k*pi*.5
        px,pz = cx+.164*cos(a),cz+.164*sin(a)
        orb_y = cy-drop
        wire_tube(g,"Brass",[(px,cy-.154,pz),(px,orb_y+.019,pz)],.0016,6)
        lathe(g,"Brass",(px,orb_y+.021,pz),[(.006,0.),(.009,-.005),(0.,-.007)],10)
        pearl: list[tuple[float,float]] = [(0.,.019)]
        for i in range(1,8):
            th = pi*i/8.
            pearl.append((.019*sin(th),.019*cos(th)))
        pearl.append((0.,-.019))
        lathe(g,"RoofGlow",(px,orb_y,pz),pearl,14)

    # Four cute mini blossom-glow ceiling lamps framing the bed, doors, sofa and desk.
    corners: list[tuple[float,float]] = [(-1.08,-1.24),(1.08,-1.24),(1.08,1.36),(-1.08,1.36)]
    for x,z in corners:
        lathe(g,"Brass",(x,cy,z),[(.092,0.),(.090,-.009),(.076,-.017),(.068,-.028),(0.,-.028)],24)
        blossom_petals(g,"PetalBlush",(x,cy,z),6,.042,.132,-.012,-.056,.016,.48,.006,phase=pi/6.)
        mini_dome: list[tuple[float,float]] = []
        for i in range(11):
            th = .5*pi*i/10.
            mini_dome.append((.068*cos(th),-.026-.082*sin(th)))
        mini_dome.append((0.,-.109))
        lathe(g,"RoofGlow",(x,cy,z),mini_dome,22)
        lathe(g,"Brass",(x,cy-.108,z),[(.012,0.),(.010,-.008),(0.,-.015)],12)

    def swag(a: V, b: V, sag: float, bulbs: int, mid_star: bool = False) -> None:
        steps = 14
        pts: list[V] = []
        for i in range(steps+1):
            t = i/steps
            pts.append((a[0]+(b[0]-a[0])*t,
                        a[1]+(b[1]-a[1])*t-4.*sag*t*(1.-t),
                        a[2]+(b[2]-a[2])*t))
        wire_tube(g,"Bronze",pts,.0021,5)
        for i in range(bulbs):
            t = (i+.5)/bulbs
            bx = a[0]+(b[0]-a[0])*t
            by = a[1]+(b[1]-a[1])*t-4.*sag*t*(1.-t)
            bz = a[2]+(b[2]-a[2])*t
            lathe(g,"Brass",(bx,by,bz),[(.0042,0.),(.0052,-.008),(0.,-.009)],8)
            if mid_star and i==bulbs//2:
                wire_tube(g,"Brass",[(bx,by-.007,bz),(bx,by-.026,bz)],.0015,5)
                puffy_star(g,"StarGlow",(bx,by-.042,bz),.020,.009,.0065,yaw=atan2(b[2]-a[2],b[0]-a[0]))
            else:
                bulb = [(0.,-.007),(.0095,-.013),(.0145,-.023),(.012,-.033),(0.,-.038)]
                lathe(g,"StarGlow",(bx,by,bz),bulb,10)

    # Radial twinkling fairy-light swags from the central medallion out to the four corner lamps.
    for x,z in corners:
        dx,dz = x-cx,z-cz
        dist = hypot(dx,dz)
        ux,uz = dx/dist,dz/dist
        swag((cx+ux*.25,cy-.020,cz+uz*.25),(x-ux*.095,cy-.018,z-uz*.095),.074,5,False)
    # Soft outer perimeter fairy-light canopy linking the four corner blossom lamps.
    for i in range(4):
        ax,az = corners[i]
        bx,bz = corners[(i+1)%4]
        dx,dz = bx-ax,bz-az
        dist = hypot(dx,dz)
        ux,uz = dx/dist,dz/dist
        swag((ax+ux*.095,cy-.018,az+uz*.095),(bx-ux*.095,cy-.018,bz-uz*.095),.086,7,True)


def window() -> None:
    # The frame is recessed in an actual 180 mm wall opening.
    z0 = .12
    for s in (-1.,1.):
        box("Window","Enamel",(-2.39,1.60,z0+s*1.059),(.18,1.44,.042),.003)
        box("Window","Oak",(-2.287,1.60,z0+s*1.084),(.026,1.536,.077),.002)
        box("Window","Enamel",(-2.39,1.60+s*.697,z0),(.18,.046,2.076),.003,"z")
        box("Window","Oak",(-2.287,1.60+s*.728,z0),(.026,.075,2.092),.002,"z")
        for x in (-2.419,-2.36):
            box("Window","Bronze",(x,1.60+s*.671,z0),(.012,.008,2.076),.001,"z")
    box("Window","Oak",(-2.307,.87,z0),(.243,.042,2.33),.006,"z",round_edge=True)
    box("Window","Enamel",(-2.271,.815,z0),(.055,.061,2.215),.004,"z")
    for group,s,x in (("Window",-1.,-2.419),("MovingSash",1.,-2.36)):
        mid = z0+s*.503
        for edge in (-1.,1.):
            box(group,"Enamel",(x,1.6,mid+edge*.503),(.043,1.341,.054),.003)
            box(group,"Enamel",(x,1.6+edge*.641,mid),(.043,.059,.955),.003,"z")
            box(group,"Bronze",(x-.014,1.6,mid+edge*.475),(.003,1.228,.004),.0006)
        box(group,"Enamel",(x,1.925,mid),(.033,.026,.957),.0018,"z")
        box(group,"Enamel",(x,2.076,mid),(.029,.279,.022),.0018)
    for y in (1.49,1.635):
        turned("MovingSash","Brass",(-2.315,y,z0+.006),.009,.05,"x",.001)
    turned("MovingSash","Bronze",(-2.29,1.563,z0+.006),.009,.167,"y",.003)
    fabric("Panorama","View",[(-2.473,y,z) for y,z in ((2.32,1.2),(2.32,-.96),(.88,-.96),(.88,1.2))],
           [(0.,0.),(1.,0.),(1.,1.),(0.,1.)],[(3,2,1,0)])
    turned("Window","Bronze",(-2.161,2.50,z0),.014,2.97,"z",.002)
    for sign in (-1.,1.):
        turned("Window","Brass",(-2.161,2.50,z0+sign*1.484),.034,.071,"z",.028)
        turned("Window","Bronze",(-2.23,2.50,z0+sign*1.405),.011,.146,"x",.001)
    drapes()


PLEATS = 8
COLUMNS = 28*PLEATS
ROWS = 84
CLOTH_WIDTH = 1.75


def fold_section(v: float, side: float, draw: float) -> list[tuple[float,float]]:
    """Lay the same length of linen over each fold profile, measured along the weave."""
    count = COLUMNS*2
    drop = sin(pi*v)
    open_width = .48+.24*v**1.65+.021*side*drop
    width = open_width+(1.403-open_width)*draw
    seam = 1.385+.023*v*v*(1.-draw)
    loose = min(v*8.,1.)
    profile: list[float] = []
    offsets: list[float] = []
    for i in range(count+1):
        t = i/count
        # Each fold bends a little differently below its hook. Keep the leading edge straight.
        body = loose*sin(pi*t)
        shift = body*(.14*sin(8*t+4*v+side)+.091*sin(21*t-2*v+side)+.085*cos(11*v+9*t))
        phase = 2*pi*(PLEATS*t+shift)
        ripple = body*(.09*sin(10*t-2*v)+.094*sin(25*t+side+v*4))
        crest = sin(phase)*(1.+ripple)+.106*sin(2*phase+.6*loose)
        crest += .092*body*sin(3*phase+5*v)+.16*body*cos(5*t+side+3*v)
        # Small wrinkles fan out from the sewn heading and relax toward the hem.
        crest += .125*sin(3*phase+18*v)*exp(-13*v)
        crest += body*(.181*sin(19*t+8*v+side)+.107*sin(34*t-14*v))
        crest += .10*sin(phase+30*v+side)*loose*exp(-6*(1.-v))
        profile.append(crest)
        offsets.append(seam-width*(t+body*.013*sin(12*t+6*v)))
    # Solve fold depth for a fixed cut width, then sample every row at equal arc lengths.
    steps = [(b-a,d-c) for a,b,c,d in zip(offsets,offsets[1:],profile,profile[1:])]
    low,high = .0,.08
    for _ in range(14):
        amp = (low+high)*.5
        if sum(hypot(dz,dx*amp) for dz,dx in steps)<CLOTH_WIDTH:
            low = amp
        else:
            high = amp
    arc = [0.]
    for dz,dx in steps:
        arc.append(arc[-1]+hypot(dz,dx*amp))
    result: list[tuple[float,float]] = []
    k = 0
    for i in range(COLUMNS+1):
        distance = i*arc[-1]/COLUMNS
        while k<count-1 and arc[k+1]<distance:
            k += 1
        f = (distance-arc[k])/(arc[k+1]-arc[k])
        x = -2.161+amp*(profile[k]+f*(profile[k+1]-profile[k]))
        z = offsets[k]+f*(offsets[k+1]-offsets[k])
        # Drape over the projecting oak sill and layer the returns at the centre.
        x += .048*exp(-((v-.656)/.095)**2)
        # Keep underside folds clear of the sill even at the deepest gathers.
        if .639<v<.68:
            x = max(-2.181,x)
        x += side*.022*draw*max(0.,1.-z/.085)
        result.append((x,.12+side*z))
    return result


def curtain_pose(draw: float) -> list[V]:
    pts: list[V] = []
    for side in (-1.,1.):
        for j in range(ROWS+1):
            v = j/ROWS
            row = fold_section(v,side,draw)
            for i,(x,z) in enumerate(row):
                u = i/COLUMNS
                lift = .007*cos(2*pi*PLEATS*u)*exp(-v*12)
                wave = .013*sin(13*u+side)+.011*cos(6*u+side*3)+.138*(x+2.161)
                y = 2.47-2.438*v-lift+.73*v**4*wave
                pts.append((x,y,z))
    # Sliding brass rings and short sewn-in clips, coincident with the heading.
    for side in (-1.,1.):
        width = .48+(1.403-.48)*draw
        for hook in range(PLEATS):
            z = .12+side*(1.385-width*(hook+.5)/PLEATS)
            for a in range(25):
                angle = 2*pi*a/24
                for b in range(9):
                    theta = 2*pi*b/8
                    radius = .023+.0034*cos(theta)
                    pts.append((-2.161+radius*cos(angle),2.494+radius*sin(angle),z+.0034*sin(theta)))
            for a in range(2):
                for b in range(9):
                    theta = 2*pi*b/8
                    pts.append((-2.161+.007*cos(theta),2.451+.023*a,z+.008*sin(theta)))
    return pts


def drapes() -> None:
    uv: list[tuple[float,float]] = []
    faces: list[tuple[int,...]] = []

    def grid(cols: int, rows: int, flip: bool) -> None:
        for j in range(rows+1):
            for i in range(cols+1):
                k = len(uv)
                uv.append((i/cols,j/rows))
                if i and j:
                    face = (k-cols-2,k-cols-1,k,k-1)
                    faces.append(tuple(reversed(face)) if flip else face)

    for sign in (-1,1):
        grid(COLUMNS,ROWS,sign>0)
    panels = len(faces)
    for _ in range(2*PLEATS):
        grid(8,24,True)
        grid(8,1,True)
    fabric("Curtains","Voile",curtain_pose(0.),uv,faces)
    obj = groups["Curtains"][0]
    obj.data.materials.append(material("Brass"))
    for poly in obj.data.polygons:
        if poly.index>=panels:
            poly.material_index = 1
    obj.shape_key_add(name="Gathered",from_mix=False)
    for name,draw in (("Halfway",.5),("Drawn",1.)):
        shape = obj.shape_key_add(name=name,from_mix=False)
        for vert,p in zip(shape.data,curtain_pose(draw),strict=True):
            vert.co = coords(p)


def finish(label: str = "Bedroom", instances: dict[str, tuple[str, V]] | None = None) -> None:
    for name,objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects)>1:
            bpy.ops.object.join()
        obj = objects[0]
        obj.name = name
        obj.data.name = name
        if name in ORIGINS:
            pivot = coords(ORIGINS[name])
            obj.data.transform(Matrix.Translation(-pivot))
            obj.location = pivot
    # Linked objects share the finished mesh in both the blend file and glTF.
    for name, (source, offset) in (instances or {}).items():
        linked = groups[source][0].copy()
        linked.name = name
        linked.location += coords(offset)
        bpy.context.collection.objects.link(linked)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=str(BASE/"desktop"/f"{label.lower()}.glb"),export_format="GLB",
        export_yup=True,export_animations=False,export_tangents=True,export_cameras=False,
        export_vertex_color="ACTIVE",export_all_vertex_colors=False)
    for key,mat in shades.items():
        source = ("plastered_wall_02" if key=="Lime" else "wood_floor" if key=="Floor" else
                  "oak_veneer_01" if key in {"Oak","Walnut"} else None)
        artwork = {"Art":"wall_prints.png","View":"spring_view.png","Display":"cat_sunset.png"}
        if key in artwork:
            image = artwork[key]
            node = mat.node_tree.nodes.new("ShaderNodeTexImage")
            node.image = bpy.data.images.load(str(TEX/image),check_existing=True)
            node.location = (-450,260)
            mat.node_tree.links.new(node.outputs[0],mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
            if key=="Display":
                node.image.pack()
                bsdf = mat.node_tree.nodes["Principled BSDF"]
                mat.node_tree.links.new(node.outputs[0],bsdf.inputs["Emission Color"])
                bsdf.inputs["Emission Strength"].default_value = .7
        if label=="Computer" and key=="Glass":
            mat.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .2
        if source:
            kind = "1k" if key=="Floor" else "2k"
            node = mat.node_tree.nodes.new("ShaderNodeTexImage")
            node.image = bpy.data.images.load(str(TEX/f"{source}_diff_{kind}.jpg"),check_existing=True)
            node.location = (-450,260)
            mat.node_tree.links.new(node.outputs[0],mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/f"{label}.blend"),relative_remap=True)
    print(label,"mesh groups",len(groups),"materials",len(shades))


if __name__ == "__main__":
    shell()
    roof()
    doorway()
    mouldings()
    gallery()
    window()
    fairy_lights()
    ceiling_lights()
    pocket_door()
    finish()
