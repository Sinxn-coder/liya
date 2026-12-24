"""Blender 4.5 LTS. Build a reusable salon set in metres. Input axes match Godot."""
import bpy
from math import sin, cos, pi, exp, copysign
from pathlib import Path
from mathutils import Vector

base = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
mats = {}


def material(name: str, hexcolor: str, rough: float = .6) -> None:
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = tuple((c/255)**2.2 for c in bytes.fromhex(hexcolor))
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb,1)
    shader.inputs["Roughness"].default_value = rough
    if name == "Brass":
        shader.inputs["Metallic"].default_value = .64
    mats[name] = m


for n,c in dict(Oak="926041",Walnut="50342b",Ecru="e0d4b7",Linen="647c71",
                Piping="42594b",Indigo="314350",Ochre="c47745",Brass="c99450",
                Tea="724025",Porcelain="becac0",Celadon="41675e",Bamboo="797d4c",
                Chalk="faf2d8",Ash="b48554",Washi="ffe3b3").items():
    material(n,c,.24 if n in ["Celadon","Tea","Porcelain"] else .68)


def loc(x: float,y: float,z: float) -> tuple:
    return (x,-z,y)


def tag(obj: bpy.types.Object, mat: str) -> None:
    obj.data.materials.append(mats[mat])
    obj.name = mat


def block(p: tuple, dims: tuple, mat: str, bevel: float=.012, angle: float=0) -> None:
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc(*p))
    obj = bpy.context.object
    obj.dimensions = (dims[0],dims[2],dims[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.rotation_euler.z = angle
    mod = obj.modifiers.new("Edge catch","BEVEL")
    mod.width = bevel
    mod.segments = 4
    mod.harden_normals = True
    obj.modifiers.new("Faces","WEIGHTED_NORMAL")
    tag(obj,mat)


def mesh(name: str, verts: list, faces: list, mat: str) -> bpy.types.Object:
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.update()
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    tag(obj,mat)
    for poly in data.polygons:
        poly.use_smooth = True
    return obj


def cord(points: list, radius: float, mat: str, closed: bool=False) -> None:
    curve = bpy.data.curves.new("Cord","CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    spline = curve.splines.new("POLY")
    spline.points.add(len(points)-1)
    for dest,src in zip(spline.points,points):
        dest.co = (*src,1)
    spline.use_cyclic_u = closed
    obj = bpy.data.objects.new("Cord",curve)
    bpy.context.collection.objects.link(obj)
    tag(obj,mat)


def vessel(x: float,y: float,z: float, profile: list, mat: str) -> None:
    verts,faces = [],[]
    for j,(r,h) in enumerate(profile):
        for i in range(48):
            a = i*pi/24
            verts.append(loc(x+r*cos(a),y+h,z-r*sin(a)))
            if j:
                k = (j-1)*48+i
                l = (j-1)*48+(i+1)%48
                faces.append((k,l,l+48,k+48))
    mesh("Wheel",verts,faces,mat)


def power(x: float, exponent: float=.3) -> float:
    return copysign(abs(x)**exponent,x)


def pillow(x: float,y: float,z: float,w: float,h: float,d: float, tilt: float, mat: str) -> None:
    def point(a: float,b: float) -> tuple:
        u,v = power(cos(a)),power(sin(a))
        side = power(cos(b))
        rise = power(sin(b))
        q = w*.5*u*side
        r = h*.5*rise
        s = d*.5*v*side
        r *= 1+.028*sin(18*u+11*v)*exp(-8*(1-abs(v)))
        return loc(x+q*cos(tilt)-r*sin(tilt),y+q*sin(tilt)+r*cos(tilt),z-s)
    verts,faces = [],[]
    for j in range(33):
        for i in range(64):
            verts.append(point(i*pi/32,(j-16)*pi/32))
            if j:
                k=(j-1)*64+i
                l=(j-1)*64+(i+1)%64
                faces.append((k,l,l+64,k+64))
    mesh("Cushion",verts,faces,mat)
    cord([point(i*pi/64,0) for i in range(128)],.004,"Piping" if mat=="Linen" else "Ecru",True)


import sys
if "--kitchen" in sys.argv:
    from runpy import run_path
    run_path(str(base/"tools/kitchen.py"), init_globals=globals())
    sys.exit(0)
if "--workspace" in sys.argv:
    from runpy import run_path
    run_path(str(base/"tools/workspace.py"), init_globals=globals())
    sys.exit(0)

# Low timber frame, mortised five-slat arms, removable piped cushions.
block((-4,.21,0),(1.23,.13,3.92),"Walnut",.035)
for end in (-1,1):
    for x in (-4.47,-3.53):
        block((x,.13,1.76*end),(.1,.24,.13),"Walnut")
        block((x,.072,1.76*end),(.106,.025,.134),"Brass")
    block((-4,.64,1.9*end),(1.21,.08,.14),"Oak",.025)
    for j in range(6):
        block((-4.48+j*.19,.43,1.9*end),(.065,.36,.085),"Oak")
block((-4.54,.61,0),(.11,.84,3.82),"Walnut",.03)
for i in (-1,0,1):
    pillow(-3.97,.388,1.21*i,1.12,.26,1.209,0,"Linen")
    pillow(-4.32,.82,1.21*i,.29,.83,1.208,.145,"Linen")
    if i:
        pillow(-4.045,.767,1.48*i,.265,.54,.6,.27,"Ochre" if i<0 else "Ecru")
        pillow(-3.98,.675,1.18*i,.32,.285,.67,.19,"Indigo")

# Tea service, tray, layered art books and a bud vase.
block((-1.42,.377,0),(1.46,.092,2.38),"Oak",.04)
block((-1.42,.32,0),(1.29,.044,2.18),"Walnut")
for s in (-1,1):
    block((-1.42,.184,s*.916),(1.11,.293,.09),"Walnut",.02)
    block((-1.42,.082,s*.916),(1.16,.04,.11),"Oak")
block((-1.42,.169,0),(.083,.115,1.82),"Walnut")
block((-1.42,.443,0),(.72,.036,1.13),"Walnut",.018)
for i in (-1,1):
    block((-1.42+i*.35,.465,0),(.02,.046,1.13),"Ash")
    block((-1.42,.465,i*.555),(.7,.046,.02),"Ash")
    z=i*.31
    vessel(-1.28,.46,z,[(0,0),(.068,0),(.113,.021),(.112,.027),(.066,.015),(0,.015)],"Celadon")
    vessel(-1.28,.475,z,[(.04,0),(.04,.015),(.058,.028),(.068,.108),(.062,.108),(.059,.083),(0,.083)],"Porcelain")
    vessel(-1.28,.475,z,[(.059,.084),(0,.084)],"Tea")
    vessel(-1.28,.475,z,[(.067,.094),(.0675,.099)],"Brass")
vessel(-1.55,.46,0,[(0,0),(.085,0),(.132,.049),(.146,.122),(.13,.186),(.084,.212),(.067,.22),(0,.22)],"Celadon")
vessel(-1.55,.678,0,[(.09,0),(.086,.016),(.02,.036),(.03,.059),(0,.066)],"Walnut")
cord([loc(-1.55+.154*cos(i*pi/44),.628+.22*sin(i*pi/44),0) for i in range(45)],.012,"Ash")
cord([loc(-1.45+i*.007,.55+.004*i+.00014*i*i,0) for i in range(21)],.023,"Celadon")
for i,mat in enumerate(["Indigo","Ochre","Piping"]):
    for dy,h,m in [(.003,.006,mat),(.019,.026,"Ecru"),(.035,.006,mat)]:
        block((-1.59+i*.02,.424+i*.039+dy,.863),(.37-i*.02,h,.275),m,.003,i*.145)
vessel(-1.7,.422,-.86,[(0,0),(.074,0),(.09,.11),(.029,.186),(.03,.254),(.019,.254)],"Indigo")
for i in range(5):
    cord([loc(-1.7+(i-2)*.005*j,.62+j*.025,-.86+sin(i)*.007*j) for j in range(14)],.0023,"Bamboo")
    for j in range(6,14,2):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,location=loc(-1.7+(i-2)*.005*j,.62+j*.025,-.86+sin(i)*.007*j))
        o = bpy.context.object
        o.scale = (.058,.018,.009)
        o.rotation_euler = (.1,i*.4,j)
        tag(o,"Bamboo")

# Custom folded linen panels and split noren along the passage.
for side in (-1,1):
    for panel in range(2):
        verts,faces=[],[]
        for j in range(25):
            v=j/24
            for i in range(97):
                u=i/96
                width=.64+.1*v-.23*exp(-((v-.62)/.16)**2)
                x=side*(5.79-panel*.66-u*width)
                verts.append(loc(x,2.81-2.72*v+.014*cos(36*u)*v,-3.57+.094*sin(37*u)+.02*sin(9*u+v)))
                if j and i:
                    k=j*97+i
                    faces.append((k-98,k-97,k,k-1))
        panel_obj=mesh("Curtain",verts,faces,"Ecru")
        panel_obj.modifiers.new("Fold","SOLIDIFY").thickness=.004
    block((side*.58,2.39,4.85),(1.135,.84,.022),"Indigo")
    for k in range(3):
        block((side*.58,2.06+.024*k,4.833),(1.13,.009,.007),"Ecru")
for i in range(25):
    block((5.76,1.45,1.56+i*.13),(.15,2.9,.048),"Oak")
for z in (-2.1,2.1):
    block((-5.22,.367,z),(.56,.668,.61),"Walnut",.035)
    block((-5.22,.72,z),(.62,.05,.66),"Oak")
    vessel(-5.22,.75,z,[(0,0),(.142,0),(.133,.053),(.039,.085),(.022,.325)],"Brass")
    vessel(-5.22,1.0,z,[(.02,0),(.242,.014),(.181,.361),(.027,.366)],"Washi")
    for j in range(10):
        r=.245-j*.006
        vessel(-5.22,1.01+j*.034,z,[(r,0),(r,.004)],"Ash")

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.convert(target="MESH")
bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
bpy.ops.object.join()
obj=bpy.context.object
obj.name="Atelier"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.cube_project(cube_size=1.2)
bpy.ops.object.mode_set(mode="OBJECT")
print("Atelier faces",len(obj.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=str(base/".local/salon.blend"))
bpy.ops.export_scene.gltf(filepath=str(base/"desktop/salon.glb"),export_format="GLB",export_yup=True)
