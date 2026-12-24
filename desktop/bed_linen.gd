extends StaticBody3D

const Blanket = preload("res://blanket.gd")
var blanket: Blanket = Blanket.new()
const MODEL: PackedScene = preload("res://bed.glb")
const FINISH: Shader = preload("res://bed_linen.gdshader")
const COLORS: Dictionary[String,String] = {
	"Oak":"bc8655","Walnut":"945e38","Dark":"3c2c24","Sheet":"efeae2",
	"Pearl":"fff9ee","Flax":"d4bfa6","Sage":"b9a1fa","Lining":"ffb1cd","Welt":"fff2d8"
}
const FABRIC_LAYER: int = 2
const SIDE_EXTENT: float = .883
var stance_offset: float = 1.112
const ENTRY_Z: float = -.583
var surfaces: Dictionary[String,Array] = {}
var grip: Vector3
var pull: Vector3
var speed: Vector3
var wanted: Vector3
var held: String = ""

func _ready() -> void:
	var skirt: Node3D = preload("res://bedskirt.glb").instantiate() as Node3D
	add_child(skirt)
	var velvet: ShaderMaterial = ShaderMaterial.new()
	velvet.shader = preload("res://floor_friends.gdshader")
	velvet.set_shader_parameter("fleece",preload("res://surfaces/rough_linen_diff_1k.jpg"))
	velvet.set_shader_parameter("nap",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	var cover: MeshInstance3D
	for obj: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var part: String = obj.name
		surfaces[part] = []
		for i: int in obj.mesh.get_surface_count():
			var key: String = obj.mesh.surface_get_material(i).resource_name
			var mat: ShaderMaterial = make_finish(key,part)
			surfaces[part].append(mat)
			obj.set_surface_override_material(i,mat)
		if part=="Duvet":
			cover = obj
		if part=="Pillow":
			# Surface picking is separate from the viewer's simple walk collider.
			obj.extra_cull_margin = .35
			var picker: StaticBody3D = StaticBody3D.new()
			picker.collision_layer = FABRIC_LAYER
			picker.collision_mask = 0
			picker.name = part
			add_child(picker)
			var shape: CollisionShape3D = CollisionShape3D.new()
			shape.shape = obj.mesh.create_trimesh_shape()
			picker.add_child(shape)
	for piece: MeshInstance3D in skirt.find_children("*","MeshInstance3D",true,false):
		if piece.name=="Topper":
			var quilt: ShaderMaterial = make_finish("Sheet","Mattress")
			quilt.set_shader_parameter("topper",true)
			quilt.set_shader_parameter("bow_art",preload("res://surfaces/heart_bow.svg"))
			surfaces["Mattress"].append(quilt)
			piece.material_override = quilt
		else:
			piece.material_override = velvet
	blanket.setup(cover,surfaces["Mattress"])

func make_finish(key: String, part: String) -> ShaderMaterial:
	var timber: bool = key in ["Oak","Walnut","Dark"]
	var source: String = "oak_veneer_01" if timber else "rough_linen"
	var size: String = "2k" if timber else "1k"
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FINISH
	var tint: Color = Color(COLORS[key])
	if part=="Platform":
		tint = Color("f9b8ca" if key=="Oak" else ("bf718b" if key=="Walnut" else "a65a72"))
		mat.set_shader_parameter("rosewood",true)
	if part=="Pillow":
		tint = Color("f895b4") if key=="Welt" else Color("ffecd9")
		mat.set_shader_parameter("pillow_print",key=="Pearl")
		mat.set_shader_parameter("bunny_art",preload("res://surfaces/bunny.svg"))
	elif part=="Duvet":
		mat.set_shader_parameter("sky_art",preload("res://surfaces/night_sky.svg"))
		mat.set_shader_parameter("bow_art",preload("res://surfaces/heart_bow.svg"))
	mat.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
	mat.set_shader_parameter("timber",timber)
	mat.set_shader_parameter("mattress",part=="Mattress")
	mat.set_shader_parameter("pillow",part=="Pillow")
	mat.set_shader_parameter("panel",part=="Upholstery")
	mat.set_shader_parameter("blanket",key in ["Sage","Lining"])
	mat.set_shader_parameter("cuff",key=="Lining")
	for pair: Array in [["pigment","diff"],["relief","nor_gl"],["grain","rough"]]:
		mat.set_shader_parameter(pair[0],load("res://surfaces/%s_%s_%s.jpg"%[source,pair[1],size]))
	return mat

func light_from_door(angle: float) -> void:
	for mats: Array in surfaces.values():
		for mat: ShaderMaterial in mats:
			mat.set_shader_parameter("swing",angle)


func grab(eye: Camera3D, screen: Vector2) -> bool:
	if held=="Duvet":
		return false
	var ray: Vector3 = eye.project_ray_normal(screen)
	var origin: Vector3 = to_local(eye.global_position)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye.position,eye.position+ray*8.,FABRIC_LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var max_dist: float = eye.position.distance_to(hit.position) if not hit.is_empty() else 8.
	var point: Vector3 = blanket.pick(origin,ray,max_dist)
	if not point.is_finite() and hit.is_empty():
		return false
	if held=="Pillow":
		for mat: ShaderMaterial in surfaces["Pillow"]:
			mat.set_shader_parameter("pull",Vector3.ZERO)
		for mat: ShaderMaterial in surfaces["Mattress"]:
			mat.set_shader_parameter("cushion_lift",Vector3.ZERO)
	wanted = Vector3.ZERO
	speed = Vector3.ZERO
	pull = Vector3.ZERO
	if point.is_finite():
		held = "Duvet"
		grip = point
		blanket.begin(point)
	else:
		held = "Pillow"
		grip = to_local(hit.position)
		for mat: ShaderMaterial in surfaces[held]:
			mat.set_shader_parameter("grip",grip)
	return true

func tug(eye: Camera3D, pixels: Vector2, planar: bool = false) -> void:
	if held=="":
		return
	var point: Vector3 = grip+blanket.offset_at(grip) if held=="Duvet" else grip
	var reach: float = eye.global_position.distance_to(to_global(point))
	var scale_per_pixel: float = 2.*reach*tan(deg_to_rad(eye.fov*.5))/eye.get_viewport().get_visible_rect().size.y
	var up: Vector3 = Vector3.UP
	if held=="Duvet" and planar:
		up = Vector3.UP.cross(eye.basis.x).normalized()/maxf(.5,-eye.basis.z.y)
	wanted += (eye.basis.x*pixels.x-up*pixels.y)*scale_per_pixel
	if held=="Duvet":
		blanket.set_move(wanted)
		wanted = blanket.movement
		return
	wanted.y = clampf(wanted.y,-.062,.09)
	var side: Vector2 = Vector2(wanted.x,wanted.z).limit_length(clampf(wanted.y*.64,0.,.051))
	wanted.x = side.x
	wanted.z = side.y

func release() -> void:
	if held=="Duvet":
		blanket.release()
		held = ""
	wanted = Vector3.ZERO

func settle(dt: float, dragging: bool) -> void:
	if held=="Duvet" and not blanket.movement.is_equal_approx(wanted):
		blanket.set_move(wanted)
	blanket.advance(dt)
	if held!="Pillow":
		return
	var rate: float = 21.
	var offset: Vector3 = pull-wanted
	var decay: float = exp(-rate*dt)
	var step: Vector3 = (speed+rate*offset)*dt
	speed = (speed-rate*step)*decay
	pull = wanted+(offset+step)*decay
	var at_rest: bool = not dragging and pull.length_squared()<.000001 and speed.length_squared()<.0001
	if at_rest:
		pull = Vector3.ZERO
		speed = Vector3.ZERO
	for mat: ShaderMaterial in surfaces[held]:
		mat.set_shader_parameter("pull",pull)
	if held=="Pillow":
		for mat: ShaderMaterial in surfaces["Mattress"]:
			mat.set_shader_parameter("cushion_lift",pull)
	if at_rest:
		held = ""
