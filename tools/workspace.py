"""Run inside Blender through interior.py -- --workspace."""
from typing import TYPE_CHECKING
if TYPE_CHECKING:
    from tools.interior import base, material, block, cord, pillow, vessel
import bpy
from math import sin, cos, pi

material("Graphite","282832",.29)
material("Display","182634",.32)
material("LED","97e5c6",.45)

def rail(points: list, radius: float, mat: str) -> None:
    cord([(x,-z,y) for x,y,z in points],radius,mat)

def group(name: str) -> None:
    bpy.ops.object.convert(target="MESH")
    bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
    bpy.ops.object.join()
    bpy.context.object.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=.5)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")

from runpy import run_path
devices=run_path(str(base/"tools/peripherals.py"),init_globals=globals())
devices["chair"]()
block((2,.762,10),(2.8,.076,1),"Oak",.023)
block((2,.688,10.41),(2.53,.115,.065),"Walnut")
for x in (.8,3.2):
    for z in (9.62,10.39):
        block((x,.37,z),(.071,.74,.071),"Walnut")
    block((x,.07,10),(.086,.061,.86),"Walnut")
block((2,.803,9.811),(1.1,.006,.61),"Linen",.003)
devices["equipment"]()
for j,m in enumerate(["Indigo","Linen","Ochre"]):
    block((3.115,.832+j*.058,9.77),(.314,.056,.329),m,.008,j*.067)
    block((3.115,.832+j*.058,9.766),(.301,.043,.334),"Ecru",.005,j*.067)
vessel(.962,.8,9.686,[(.05,0),(.065,.148),(.058,.15),(.05,.046)],"Celadon")
for i in range(5):
    rail([(.962,.842,9.686),(.95+.061*cos(i*2),1.037+i*.009,9.686+.07*sin(i*2))],.006,"Brass" if i%2 else "Walnut")
bpy.ops.object.select_all(action="SELECT")
bpy.data.objects["Swivel"].select_set(False)
group("Studio")
run_path(str(base/"tools/rooms.py"),init_globals=globals())
# Append the editable model and batch its surfaces into one independent prop.
with bpy.data.libraries.load(str(base/".local/world/Mouse.blend"),link=False) as (_, data):
    data.collections = ["Mouse"]
mouse = data.collections[0]
bpy.context.scene.collection.children.link(mouse)
bpy.ops.object.select_all(action="DESELECT")
for part in mouse.objects:
    part.select_set(True)
group("Mouse")
prop = bpy.data.objects["Mouse"]
prop.location = (1.64,-9.664,.806)
assert .115 < prop.dimensions.y < .12 and .035 < prop.dimensions.z < .045
devices["keys"]()
bpy.ops.wm.save_as_mainfile(filepath=str(base/".local/world/Workspace.blend"))
bpy.ops.export_scene.gltf(filepath=str(base/"desktop/workspace.glb"),export_format="GLB",export_yup=True)
