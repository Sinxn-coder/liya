extends StaticBody3D

# Widen the upholstery and frame together without scaling the actor or physics.
const WIDTH_SCALE: float = 1.18
const MODEL: PackedScene = preload("res://sofa.glb")
const FINISH: Shader = preload("res://sofa.gdshader")
const COLORS: Dictionary[String,String] = {
	"Clay":"ed80ac", "Chenille":"ffb0cc", "Piping":"fff1da", "Button":"ffc65c",
	"Walnut":"875234", "Oak":"ca935c", "Dark":"332821", "Brass":"ce9857"
}
var seat: Array[ShaderMaterial] = []
var pressure: float = 0.
var pushing: bool = false
var backs: Array[ShaderMaterial] = []
var back_pressure: float = 0.
var back_touch: bool = false
var seated: bool = false
var inspect: bool = false
var side: float = .5
var lean: float = .32
var actual_side: float = .5
var actual_lean: float = .32
var weight: float = 0.
var sit_time: float = 0.
var blend: float = 0.
var gaze: Vector2
var actor_load: bool = false
var fitting: bool = false
var back_depth: float = 0.
var loading: Vector4 = Vector4.ZERO

func sit(x: float = .5) -> void:
	side = clampf(x,0.,1.)
	if not seated:
		gaze = Vector2.ZERO
		actual_side = side
		actual_lean = lean
		seated = true
		inspect = false

func stand(immediate: bool = false) -> void:
	seated = false
	inspect = false
	if immediate:
		sit_time = 0.
		blend = 0.

func reset() -> void:
	stand(true)
	lean = .32
	side = .5
	pushing = false

func camera_pose() -> Transform3D:
	var at: Vector3 = Vector3((actual_side-.5)*.72,1.186-.148*actual_lean,-.26+.322*actual_lean)
	var turn: float = gaze.x+(.5-actual_side)*.2
	var tilt: float = clampf(gaze.y-.35+.59*actual_lean,-1.44,1.36)
	return Transform3D(Basis.from_euler(Vector3(tilt,turn,0.)),global_position+at)

func _ready() -> void:
	var sofa_model: Node3D = MODEL.instantiate() as Node3D
	sofa_model.scale.x *= WIDTH_SCALE
	add_child(sofa_model)
	for obj: MeshInstance3D in sofa_model.find_children("*","MeshInstance3D",true,false):
		var wood: bool = obj.name=="Joinery"
		var name_base: String = "oak_veneer_01" if wood else "rough_linen"
		var size: String = "2k" if wood else "1k"
		for i: int in obj.mesh.get_surface_count():
			var key: String = obj.mesh.surface_get_material(i).resource_name
			var tint: Color = Color(COLORS[key])
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = FINISH
			mat.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
			mat.set_shader_parameter("wood",wood)
			if not wood:
				mat.set_shader_parameter("bow_art",preload("res://surfaces/heart_bow.svg"))
				mat.set_shader_parameter("cushion",key=="Chenille")
				mat.set_shader_parameter("frame_fabric",key=="Clay")
				mat.set_shader_parameter("apron",obj.name=="Apron")
			mat.set_shader_parameter("brass",key=="Brass")
			for pair: Array in [["dye","diff"],["relief","nor_gl"],["roughness_map","rough"]]:
				var path: String = "res://surfaces/%s_%s_%s.jpg"%[name_base,pair[1],size]
				mat.set_shader_parameter(pair[0],load(path))
			obj.set_surface_override_material(i,mat)
			if obj.name=="Seat":
				seat.append(mat)
			elif obj.name=="Backs":
				mat.set_shader_parameter("backrest",true)
				backs.append(mat)

func press(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	local.x /= WIDTH_SCALE
	if absf(local.x)>.526:
		return false
	if local.y>.46 and local.y<=.86 and local.z<-.06:
		back_touch = true
		for mat: ShaderMaterial in backs:
			mat.set_shader_parameter("touch",Vector2(local.x,local.y))
	elif local.z>=-.065 and local.z<=.413 and absf(local.y-.45)<=.032:
		back_touch = false
		for mat: ShaderMaterial in seat:
			mat.set_shader_parameter("touch",Vector2(local.x,local.z))
	else:
		return false
	pushing = true
	return true

func support_actor(hip: Vector3 = Vector3.ZERO, recline: float = 0., force: float = 0.) -> void:
	actor_load = true
	weight = force
	if hip.is_zero_approx():
		back_depth = 0.
		fit_contact(false)
	set_pressure(Vector4(hip.x,recline,force,hip.z))

func fit_contact(enabled: bool) -> void:
	if enabled==fitting:
		return
	fitting = enabled
	for mat: ShaderMaterial in seat+backs:
		mat.set_shader_parameter("fitted",enabled)

func cushion_space(samples: PackedVector3Array) -> PackedVector3Array:
	var projected: PackedVector3Array = samples.duplicate()
	for i: int in projected.size():
		projected[i].x /= WIDTH_SCALE
	return projected

func contact_points(bottom: PackedVector3Array, spine: PackedVector3Array) -> void:
	fit_contact(true)
	# Approximate the inclined surface for the hair guide only. Each
	# cushion vertex checks its actual clearance in the upholstery shader.
	back_depth = 0.
	for p: Vector3 in spine:
		back_depth = maxf(back_depth,-.076-.196*(p.y-.644)-p.z)
	bottom = cushion_space(bottom)
	spine = cushion_space(spine)
	for mat: ShaderMaterial in seat:
		mat.set_shader_parameter("contact",bottom)
	for mat: ShaderMaterial in backs:
		mat.set_shader_parameter("contact",spine)

func release_actor() -> void:
	actor_load = false
	weight = 0.
	back_depth = 0.
	fit_contact(false)
	set_pressure(Vector4.ZERO)

func set_pressure(value: Vector4) -> void:
	if loading==value:
		return
	loading = value
	value.x /= WIDTH_SCALE
	for mat: ShaderMaterial in seat:
		mat.set_shader_parameter("occupant",value)
	for mat: ShaderMaterial in backs:
		mat.set_shader_parameter("occupant",value)

func advance(dt: float) -> void:
	sit_time = move_toward(sit_time,1. if seated and not inspect else 0.,dt*.87)
	blend = smoothstep(.0,1.,sit_time)
	actual_side = lerpf(actual_side,side,1.-exp(-dt*9.))
	actual_lean = lerpf(actual_lean,lean,1.-exp(-dt*8.))
	if not actor_load and (seated or weight>0.):
		weight = lerpf(weight,1. if seated else 0.,1.-exp(-dt*(6. if seated else 9.)))
		if not seated and weight<.001:
			weight = 0.
		set_pressure(Vector4((.5-actual_side)*.72,actual_lean,weight,.203-.113*actual_lean))
	if not pushing and pressure==0. and back_pressure==0.:
		return
	var decay: float = 14. if pushing else 9.
	pressure = lerpf(pressure,1. if pushing and not back_touch else 0.,1.-exp(-decay*dt))
	back_pressure = lerpf(back_pressure,1. if pushing and back_touch else 0.,1.-exp(-decay*dt))
	if not pushing and pressure<.001:
		pressure = 0.
	if not pushing and back_pressure<.001:
		back_pressure = 0.
	for mat: ShaderMaterial in seat:
		mat.set_shader_parameter("pressure",pressure)
	for mat: ShaderMaterial in backs:
		mat.set_shader_parameter("pressure",back_pressure)
