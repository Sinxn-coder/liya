"""Restore VRoid cutouts for the fixed comparison FBX in StudyV3."""
import unreal as u
import hashlib
from pathlib import Path
root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir())).resolve().parent
base = "/Game/StudyV3/Liya/"
g = u.MaterialEditingLibrary
lib = u.EditorAssetLibrary
for path in lib.list_assets(base):
    name = path.split(".")[-1]
    if not name.startswith("F00_") or name.endswith(("_SKIN","_FACE")):
        continue
    material = lib.load_asset(path)
    if not isinstance(material,u.Material):
        continue
    if material.get_editor_property("blend_mode") == u.BlendMode.BLEND_MASKED:
        continue
    if "_HAIR_" in name:
        stem = name.replace("_HAIR_","_")
    else:
        stem = name.rsplit("_",1)[0]
    source = root/"desktop"/("liya_"+stem+".png")
    if not source.exists():
        continue
    digest = hashlib.sha256(source.read_bytes()).digest()
    image = next(p for p in (root/".local/comparison").glob("Map_*.png") if hashlib.sha256(p.read_bytes()).digest()==digest)
    tex = lib.load_asset(base+image.stem)
    if not tex:
        continue
    node = g.create_material_expression(material,u.MaterialExpressionTextureSample,-500,350)
    node.set_editor_property("texture",tex)
    material.set_editor_property("blend_mode",u.BlendMode.BLEND_MASKED)
    material.set_editor_property("two_sided",True)
    assert g.connect_material_property(node,"A",u.MaterialProperty.MP_OPACITY_MASK)
    rough = g.create_material_expression(material,u.MaterialExpressionConstant,-230,210)
    rough.set_editor_property("r",0.83)
    assert g.connect_material_property(rough,"",u.MaterialProperty.MP_ROUGHNESS)
    g.recompile_material(material)
    assert lib.save_loaded_asset(material)
    u.log("LIYA mask "+name)
u.log("LIYA masks complete")
