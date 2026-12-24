extends Node3D
## The Blender export shares the bedroom origin and the clock's sky material.
const MODEL: PackedScene = preload("res://groundfloor.glb")
const FINISH: Shader = preload("res://ground_floor.gdshader")
const SURFACES: Array[String] = ["Lime","Floor","Oak","Roof","Pearl","Sage","Brass",
	"Inlay","Reed","Rose","Silk"]
var solids: Array[AABB] = []
var boards: ShaderMaterial

func install(source: Dictionary[String,ShaderMaterial]) -> void:
	name = "GroundFloor"
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	var finishes: Dictionary[String,ShaderMaterial] = {"View":source["View"]}
	for key: String in SURFACES:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = FINISH
		mat.set_shader_parameter("finish",SURFACES.find(key))
		if key in ["Lime","Floor","Oak","Reed"]:
			var texture_source: ShaderMaterial = source["Oak" if key=="Reed" else key]
			for param: String in ["pigment","relief","grain"]:
				mat.set_shader_parameter(param,texture_source.get_shader_parameter(param))
		finishes[key] = mat
	boards = finishes["Floor"]
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.name.begins_with("Solid"):
			solids.append(global_transform.affine_inverse()*part.global_transform*part.get_aabb())
		for i: int in part.mesh.get_surface_count():
			var key: String = part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i,finishes[key])
