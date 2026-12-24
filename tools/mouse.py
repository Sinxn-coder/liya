"""Blender 4.5. Desktop mouse lofts in millimetres, nose along -Y."""
from math import cos, sin, pi, sqrt, exp
from pathlib import Path
import bpy
from mathutils import Vector

root = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = bpy.data.collections.new("Mouse")
scene.collection.children.link(parts)
materials = {}
for name, color, rough, metal in [
    ("Pearl", "ede7dc", .37, .06), ("Grip", "343842", .64, 0),
    ("Seam", "12151a", .53, 0), ("Copper", "d99866", .28, .78),
    ("Switch", "686871", .35, .24), ("Signal", "55d8ae", .22, .18)]:
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    node = m.node_tree.nodes["Principled BSDF"]
    node.inputs["Base Color"].default_value = (*[(c/255)**2.2 for c in bytes.fromhex(color)],1)
    node.inputs["Roughness"].default_value = rough
    node.inputs["Metallic"].default_value = metal
    materials[name] = m


def surface(name: str, material: str, rows: list, loop: bool=False, thick: float=0) -> None:
    n = len(rows[0])
    faces = []
    for j in range(len(rows)-1):
        for i in range(n if loop else n-1):
            a,b = j*n+i,j*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v*.001 for v in p) for row in rows for p in row],[],faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    parts.objects.link(obj)
    mesh.materials.append(materials[material])
    for poly in mesh.polygons:
        poly.use_smooth = True
    if thick:
        shell = obj.modifiers.new("Mould wall","SOLIDIFY")
        shell.thickness = thick*.001
        bevel = obj.modifiers.new("Rolled edges","BEVEL")
        bevel.width = min(.38,thick*.35)*.001
        bevel.segments = 3


def width(y: float) -> float:
    return (30.8+3*exp(-((y-27)/20)**2)-1.75*exp(-((y+6)/15)**2)) * max(.001,1-abs(y/59)**(5 if y<0 else 3))**.36


def crown(y: float) -> float:
    return 14+26*exp(-((y-13)/43)**2)-8*(abs(y)/59)**8


def top(x: float, y: float) -> float:
    u = abs(x/width(y))
    return crown(y)-(crown(y)-6)*(.22*u*u+.38*u**8)


# Graduated waist, inset battery base and metallic perimeter.
for name,mat,section in [
    ("Base","Seam",[(.01,0),(.87,0),(.94,1.1),(.975,3.3),(.98,4)]),
    ("Lower reveal","Copper",[(.98,4),(.989,4.25),(.991,5.15),(.98,5.35)]),
    ("Soft sides","Grip",[(.98,5.35),(1,6.7),(1.004,8.2),(1.002,9.6),(.99,10.7)]),
    ("Button bed","Seam",[(.99,10.7),(.99,11.4),(.947,12.3),(.81,12.8),(.01,12.8)])]:
    rows = []
    for radius,h in section:
        row = []
        for i in range(128):
            a = 2*pi*i/128
            y = 58.98*sin(a)
            x = width(y)*(1 if cos(a)>=0 else -1)
            x *= min(1,abs(cos(a))*13)
            lip = top(width(y),y)-.42
            z = h if h<=5.35 else 5.35+(lip-5.35)*(h-5.35)/7.45
            row.append((x*radius,y*radius,z))
        rows.append(row)
    surface(name,mat,rows,True)

# A continuous dark liner beneath three separately moulded panels.
for sign,name in [(0,"Liner"),(0,"Palm"),(1,"Primary"),(-1,"Secondary")]:
    rows = []
    for j in range(81):
        row = []
        for i in range(33):
            u = i/32
            y = -58.94+117.88*j/80
            if sign:
                y = -58.72+(62.7+6*u*u)*j/80
                slot = .46+4.25*sqrt(max(0,1-((y+29)/11.6)**8))
                x = sign*(slot+(width(y)-slot)*u)
            else:
                u = 2*u-1
                if name=="Palm":
                    y = 4.8+6*u*u+(58.92-4.8-6*u*u)*j/80
                x = u*width(y)
            z = top(x,y)
            if name=="Liner":
                z -= 1.6
            row.append((x,y,z))
        rows.append(row[::-1] if sign<0 else row)
    surface(name,"Seam" if name=="Liner" else "Pearl",rows,False,1.15 if name!="Liner" else 0)

# Wheel axle runs across the shell. Raised ribs alternate with recessed rubber.
for name,mat,xs in [("Scroll tread","Grip",[-3.15,-2.9,2.9,3.15]),
                    ("Left bezel","Copper",[-3.94,-3.75,-3.18,-3.14]),
                    ("Right bezel","Copper",[3.14,3.18,3.75,3.94])]:
    rows = []
    for k,x in enumerate(xs):
        row = []
        for i in range(192):
            a = i*pi/96
            r = 10.7+(.36*cos(48*a) if mat=="Grip" else 0)-(.32 if k in (0,3) else 0)
            row.append((x,-29+r*cos(a),20.5+r*sin(a)))
        rows.append(row)
    surface(name,mat,rows,True)


def key(name: str, mat: str, center: tuple, size: tuple, angle: float=0) -> None:
    bpy.ops.mesh.primitive_cube_add(size=1,location=tuple(c*.001 for c in center))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = tuple(d*.001 for d in size)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.rotation_euler.z = angle
    if name in ("Sensitivity","Status"):
        obj.rotation_euler.x = .425
    obj.data.materials.append(materials[mat])
    mod = obj.modifiers.new("Roundover","BEVEL")
    mod.width = min(size)*.00045
    mod.segments = 5
    obj.modifiers.new("Surface","WEIGHTED_NORMAL")
    for collection in list(obj.users_collection):
        collection.objects.unlink(obj)
    parts.objects.link(obj)


for y,angle in [(-14,.08),(1,-.065)]:
    key("Thumb switch","Switch",(width(y)+.58,y,11.6),(2.9,13.4,4.3),angle)
key("Sensitivity","Seam",(0,-6.4,top(0,-6.4)),(5.8,9.8,1.8))
key("Status","Signal",(0,-6.79,top(0,-6.4)+.88),(2.9,1.15,.32))
for side in (-1,1):
    key("Wheel hub","Seam",(side*3.6,-29,22),(1.1,10,8))
for obj in parts.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = parts.objects[0]
bpy.ops.wm.save_as_mainfile(filepath=str(root/".local/world/Mouse.blend"))
# Studio proof. Keep the camera and backdrop out of the asset library.
bpy.ops.mesh.primitive_plane_add(size=2,location=(0,0,-.0001))
bpy.context.object.data.materials.append(materials["Grip"])
scene.world = bpy.data.worlds.new("Studio")
scene.world.color = (.18,.19,.22)
for pos,energy,size in [((.09,-.11,.21),1.05,.17),((-.14,.09,.13),1.65,.11),((.16,.14,.076),.51,.13)]:
    bpy.ops.object.light_add(type="AREA",location=pos)
    lamp = bpy.context.object
    lamp.data.energy = energy
    lamp.data.size = size
    lamp.rotation_euler = (-Vector(pos)).to_track_quat("-Z","Y").to_euler()
bpy.ops.object.camera_add(location=(.166,-.173,.183))
camera = bpy.context.object
camera.data.lens = 67
camera.data.clip_start = .005
camera.rotation_euler = (Vector((0,0,.018))-camera.location).to_track_quat("-Z","Y").to_euler()
scene.camera = camera
scene.render.engine = "CYCLES"
scene.cycles.samples = 8
scene.cycles.use_denoising = True
scene.render.resolution_x,scene.render.resolution_y = 1000,800
scene.render.resolution_percentage = 100
scene.render.filepath = str(root/"docs/world/mouse.png")
bpy.ops.render.render(write_still=True)
