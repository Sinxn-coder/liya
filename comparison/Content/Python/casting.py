"""Create an offline wardrobe and hair study when UE 5.9 Core Data is ready."""
import unreal as u

library = u.EditorAssetLibrary
folder = "/Game/Casting"
name = "LiyaStudy"
if library.does_asset_exist(folder+"/"+name):
    raise RuntimeError("Existing character preserved")
items = {
    "Outfits": "/MetaHumanCharacter/Optional/Clothing/WI_DefaultGarment",
    "Hair": "/MetaHumanCharacter/Optional/Grooms/Bindings/Hair/WI_Hair_L_StraightBangs",
}
assets = {slot: u.load_asset(path) for slot,path in items.items()}
if not all(assets.values()):
    raise RuntimeError("Required Creator Core Data wardrobe assets missing")
source = u.load_asset("/MetaHumanCharacter/Optional/Presets/Aoi")
if not isinstance(source,u.MetaHumanCharacter):
    raise RuntimeError("Unexpected Creator preset type "+str(source))
candidate = u.AssetToolsHelpers.get_asset_tools().duplicate_asset(name,folder,source)
collection = candidate.internal_collection
for slot,item in assets.items():
    key = collection.try_add_item_from_wardrobe_item(slot,item)
    selection = u.MetaHumanPipelineSlotSelection(slot_name=slot,selected_item=key)
    if not collection.default_instance.try_add_slot_selection(selection):
        raise RuntimeError("Wardrobe selection failed for "+slot)
if not library.save_loaded_asset(candidate,only_if_is_dirty=False):
    raise RuntimeError("Save failed")
u.log("LIYA local wardrobe study "+candidate.get_path_name())
