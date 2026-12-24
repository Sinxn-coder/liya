"""Export metre-scale fixtures for the local UE study."""
from pathlib import Path
import bpy
folder = Path(__file__).resolve().parents[1]/".local/world"
for name in ("Residence","Workspace"):
    bpy.ops.wm.open_mainfile(filepath=str(folder/(name+".blend")),load_ui=False,use_scripts=False)
    if name=="Workspace":
        bpy.data.objects["Shoji"].location=(2.4,3.84,1.36)
    if name=="Residence":
        for label in ("Glass","Sprig","Cup"):
            bpy.data.objects.remove(bpy.data.objects[label],do_unlink=True)
        for label in ("Chestnut","Hinoki","Deck"):
            mat=bpy.data.materials[label]
            tex=mat.node_tree.nodes.new("ShaderNodeTexImage")
            tex.image=bpy.data.images.load(str(folder.parents[1]/"desktop/surfaces/wood_floor_diff_1k.jpg"))
            mat.node_tree.links.new(tex.outputs[0],mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    bpy.ops.export_scene.fbx(filepath=str(folder/(name+".fbx")),bake_anim=False,object_types={"MESH"},
                             mesh_smooth_type="FACE",path_mode="COPY",embed_textures=True)
