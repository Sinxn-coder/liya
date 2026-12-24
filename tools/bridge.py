"""Blender export of the salon and the same retargeted walk for Unreal comparison."""
from pathlib import Path
import json
import bpy
from mathutils import Matrix, Quaternion, Vector

root = Path(__file__).resolve().parents[1]
import sys
private = "--free3" in sys.argv
target = root/(".local/world" if private else ".local/comparison")
target.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(root/".local/salon.blend"),load_ui=False,use_scripts=False)
bpy.ops.export_scene.fbx(filepath=str(target/"Salon.fbx"),bake_anim=False,
                         object_types={"MESH"},mesh_smooth_type="FACE")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root/(".local/free3.glb" if private else "desktop/liya.glb")),bone_heuristic="BLENDER")
for obj in list(bpy.context.scene.objects):
    if not private and obj.type=="MESH" and obj.name not in ("Face","Body","Hair001"):
        bpy.data.objects.remove(obj,do_unlink=True)
for i,image in enumerate(list(bpy.data.images)):
    if image.packed_file:
        path = target/f"Map_{i}.png"
        path.write_bytes(image.packed_file.data)
        fresh = bpy.data.images.load(str(path))
        fresh.colorspace_settings.name = image.colorspace_settings.name
        name = image.name
        image.user_remap(fresh)
        bpy.data.images.remove(image)
        fresh.name = name
for m in bpy.data.materials:
    if not m.use_nodes:
        continue
    shader = m.node_tree.nodes.get("Principled BSDF")
    if not shader:
        continue
    if m.name.startswith("F00_"):
        print("SURFACE",m.name,[tex.image.name for tex in m.node_tree.nodes if tex.type=="TEX_IMAGE" and tex.image])
    for tex in m.node_tree.nodes:
        if tex.type=="TEX_IMAGE" and tex.image and "Shader_None" not in tex.image.name and not tex.image.name.endswith(("_nml","_spe")):
            m.node_tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
            if m.name.endswith(("_EYE","_HAIR","_CLOTH")) or "Hair" in m.name:
                m.node_tree.links.new(tex.outputs["Alpha"],shader.inputs["Alpha"])
            break
scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type=="ARMATURE")
arm.name = "LiyaRig"
print("IMPORT",len(arm.data.bones),"bones",[(o.name,len(o.data.vertices)) for o in scene.objects if o.type=="MESH"])
library = json.loads((root/"desktop/poses.json").read_text())
bones = [arm.pose.bones[name] for name in library["bones"]]
axis = Matrix.Rotation(1.57079632679,3,"X")
clip = library["clips"]["walk"]
scene.render.fps = 30
scene.frame_start = 1
scene.frame_end = len(clip["samples"])
for index, row in enumerate(clip["samples"]):
    for idx, bone in enumerate(bones):
        k = 3+idx*4
        x,y,z,w = row[k:k+4]
        rest = bone.bone.matrix_local.to_3x3().normalized()
        basis = rest.inverted() @ axis
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = (basis @ Quaternion((w,x,y,z)).to_matrix() @ basis.inverted()).to_quaternion()
        bone.keyframe_insert("rotation_quaternion",frame=index+1)
        if idx==0:
            bone.location = basis @ Vector(row[:3])*.87
            bone.keyframe_insert("location",frame=index+1)
arm.animation_data.action.name = "Liya_Walk"
for obj in scene.objects:
    if obj.type=="MESH" and obj.data.shape_keys:
        print("MORPHS",len(obj.data.shape_keys.key_blocks))
scene.frame_set(1)
if private:
    bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(target/"Liya.blend"))
bpy.ops.export_scene.fbx(filepath=str(target/"Liya.fbx"),add_leaf_bones=False,
                         path_mode="COPY",embed_textures=True,bake_anim=True,
                         bake_anim_use_nla_strips=False,bake_anim_use_all_actions=False,
                         bake_anim_simplify_factor=0,use_mesh_modifiers=False,
                         object_types={"MESH","ARMATURE"},mesh_smooth_type="FACE")
print("EXPORT",target)
