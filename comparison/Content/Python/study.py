"""Local editor-only comparison. Run on an empty LiyaStudy project."""
import json
import math
from pathlib import Path
import time
import unreal as u

project = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir())).resolve()
assert project.name == "comparison"
residence = "LiyaResidence" in u.SystemLibrary.get_command_line()
folder = project.parent/(".local/world" if residence else ".local/comparison")
package = "/Game/Residence/Furnished" if residence else "/Game/StudyV3"
output = folder/"build.json"
actors = u.get_editor_subsystem(u.EditorActorSubsystem)
level = u.get_editor_subsystem(u.LevelEditorSubsystem)
editor = u.get_editor_subsystem(u.UnrealEditorSubsystem)
library = u.EditorAssetLibrary
V = u.Vector
R = u.Rotator
report = {}


def record(key: str, value: object) -> None:
    report[key] = value
    u.log("LIYA "+key+" "+str(value))
    output.write_text(json.dumps(report,indent=2))


def asset(label: str, skeletal: bool) -> list:
    dest = package+"/"+label
    if residence and label in ("Salon","Liya"):
        dest = "/Game/Residence/"+label
    if not library.does_directory_exist(dest):
        task = u.AssetImportTask()
        opts = u.FbxImportUI()
        opts.set_editor_property("automated_import_should_detect_type", False)
        opts.set_editor_property("import_as_skeletal", skeletal)
        opts.set_editor_property("mesh_type_to_import", u.FBXImportType.FBXIT_SKELETAL_MESH if skeletal else u.FBXImportType.FBXIT_STATIC_MESH)
        opts.set_editor_property("import_mesh", True)
        opts.set_editor_property("import_materials", True)
        opts.set_editor_property("import_textures", True)
        opts.set_editor_property("import_animations", skeletal)
        if skeletal:
            opts.skeletal_mesh_import_data.set_editor_property("import_morph_targets", True)
        else:
            opts.static_mesh_import_data.set_editor_property("combine_meshes", True)
            opts.static_mesh_import_data.set_editor_property("auto_generate_collision", False)
        for name,value in dict(automated=True,save=True,filename=str(folder/(label+".fbx")),
                               destination_path=dest,options=opts).items():
            task.set_editor_property(name,value)
        u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    if not library.save_directory(dest, only_if_is_dirty=False, recursive=True):
        raise RuntimeError("Could not save "+dest)
    objects = [library.load_asset(path) for path in library.list_assets(dest)]
    record(label,[obj.get_class().get_name()+":"+obj.get_name() for obj in objects if obj])
    return objects


def spawn(cls: type, position: tuple, rotation: tuple=(0,0,0)) -> object:
    return actors.spawn_actor_from_class(cls,V(*position),R(*rotation))


def mat(name: str, color: tuple) -> object:
    path = "/Game/StudyV3/Materials"
    if library.does_asset_exist(path+"/"+name):
        return library.load_asset(path+"/"+name)
    m = u.AssetToolsHelpers.get_asset_tools().create_asset(name,path,u.Material,u.MaterialFactoryNew())
    graph = u.MaterialEditingLibrary
    rgb = graph.create_material_expression(m,u.MaterialExpressionConstant3Vector,-300,0)
    rgb.set_editor_property("constant",u.LinearColor(*color,1))
    graph.connect_material_property(rgb,"",u.MaterialProperty.MP_BASE_COLOR)
    graph.recompile_material(m)
    library.save_loaded_asset(m)
    return m


def build() -> None:
    record("version",u.SystemLibrary.get_engine_version())
    path = package+"/SalonMap"
    if library.does_asset_exist(path):
        raise RuntimeError("Existing study preserved. Use a new map name to rebuild.")
    salon = asset("Salon",False)
    avatar = asset("Liya",True)
    mesh = next(o for o in salon if isinstance(o,u.StaticMesh))
    skin = next(o for o in avatar if isinstance(o,u.SkeletalMesh))
    animation = next(o for o in avatar if isinstance(o,u.AnimSequence))
    if not level.new_level(path):
        raise RuntimeError("Level creation failed")
    world = editor.get_editor_world()
    if residence:
        for label in ("Workspace","Residence"):
            static = next(o for o in asset(label,False) if isinstance(o,u.StaticMesh))
            fixture = actors.spawn_actor_from_object(static,V(0,0,0))
            record(label+"Bounds",str(fixture.get_actor_bounds(False)))
    else:
        wood = mat("Cedar",(.25,.105,.042))
        plaster = mat("Plaster",(.72,.63,.5))
        oak = mat("Oak",(.41,.237,.12))
        moss = mat("Moss",(.11,.22,.105))
        cube = library.load_asset("/Engine/BasicShapes/Cube")
    
        def box(p: tuple, dims: tuple, surface: object) -> None:
            obj = actors.spawn_actor_from_object(cube,V(*p))
            obj.set_actor_scale3d(V(*dims))
            obj.static_mesh_component.set_material(0,surface)
    
        # Metres as scale on a 100 cm cube. Keep the garden facade open to daylight.
        box((0,0,-12),(12,10,.24),oak)
        box((0,0,327),(12,10,.15),plaster)
        box((0,-500,160),(12,.15,3.2),plaster)
        box((-600,0,160),(.15,10,3.2),plaster)
        box((600,0,160),(.15,10,3.2),plaster)
        box((0,1000,-38),(38,10,.62),moss)
        for x in range(-575,600,125):
            box((x,0,310),(.15,10,.21),wood)
            box((x,493,150),(.105,.12,3.0),wood)
            for i in range(1,4):
                box((x+31*i,493,150),(.023,.043,2.95),wood)
        for z in range(20,302,46):
            box((0,493,z),(12,.058,.036),wood)
    salon_actor = actors.spawn_actor_from_object(mesh,V(0,0,0))
    center,extent = salon_actor.get_actor_bounds(False)
    record("bounds",[str(center),str(extent)])
    character = actors.spawn_actor_from_object(skin,V(0,0,0))
    character.set_actor_label("Liya")
    character.set_actor_scale3d(V(1.115,1.115,1.115))
    comp = character.get_component_by_class(u.SkeletalMeshComponent)
    comp.set_animation_mode(u.AnimationMode.ANIMATION_SINGLE_NODE)
    setup = comp.get_editor_property("animation_data")
    setup.set_editor_property("anim_to_play",animation)
    setup.set_editor_property("saved_looping",True)
    setup.set_editor_property("saved_playing",True)
    comp.set_editor_property("animation_data",setup)
    head_height = comp.get_socket_location("J_Bip_C_Head").z
    if 1 < head_height < 2:
        character.set_actor_scale3d(V(111.5,111.5,111.5))
    elif not 130 < head_height < 175:
        raise RuntimeError("Unexpected animated skeleton scale")
    record("clip",animation.get_path_name())
    sun = spawn(u.DirectionalLight,(0,380,301),(0,-26,-112))
    sun.light_component.set_mobility(u.ComponentMobility.MOVABLE)
    sun.light_component.set_intensity(4.0)
    sun.light_component.set_light_color(u.LinearColor(1,.82,.65,1))
    sky = spawn(u.SkyLight,(0,0,240))
    sky.light_component.set_mobility(u.ComponentMobility.MOVABLE)
    spawn(u.SkyAtmosphere,(0,0,0))
    for x,y,z,power in [(35,-175,198,5900),(-150,0,236,1800),(-503,185,125,540),(-503,-185,125,540),(300,-20,255,1800)]:
        lamp = spawn(u.PointLight,(x,y,z))
        lamp.light_component.set_mobility(u.ComponentMobility.MOVABLE)
        lamp.light_component.set_intensity(power/280.0)
        lamp.light_component.set_light_color(u.LinearColor(1,.68,.39,1))
    if residence:
        for x,y in ((140,-815),(305,-959),(855,10)):
            fill = spawn(u.PointLight,(x,y,219))
            fill.light_component.set_mobility(u.ComponentMobility.MOVABLE)
            fill.light_component.set_intensity(13)
            fill.light_component.set_light_color(u.LinearColor(1,.8,.6,1))
    spawn(u.PlayerStart,(80,-315,95),(0,-6,106))
    bounds = spawn(u.NavMeshBoundsVolume,(0,0,120))
    bounds.set_actor_scale3d(V(7,6,3))
    record("nav_bounds",str(bounds.get_actor_bounds(False)))
    u.SystemLibrary.execute_console_command(world,"RebuildNavigation")
    editor.set_level_viewport_camera_info(V(120,-335,148),R(0,-7,117))
    if not level.save_current_level():
        raise RuntimeError("Study save failed")
    record("saved",True)


build()
