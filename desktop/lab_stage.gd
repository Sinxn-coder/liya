extends Node3D

var stairs: Node3D = Node3D.new()
var terrain: Node3D = Node3D.new()
var chair: Node3D = Node3D.new()
var prop: MeshInstance3D = MeshInstance3D.new()
var stand: Node3D = Node3D.new()
var bone_lines: MeshInstance3D = MeshInstance3D.new()
var lines: ImmediateMesh = ImmediateMesh.new()
var ink: StandardMaterial3D = StandardMaterial3D.new()
var floor_node: MeshInstance3D
var backdrop: Environment
var dark_floor: ShaderMaterial
var paper: ShaderMaterial = ShaderMaterial.new()
var mode: String = ""

func block(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	part.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .85
	part.material_override = mat
	parent.add_child(part)
	part.position = pos
	return part

func _ready() -> void:
	var sky: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("24334a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e6eeff")
	env.ambient_light_energy = .31
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = .74
	sky.environment = env
	backdrop = env
	add_child(sky)
	for i: int in 2:
		var lamp: DirectionalLight3D = DirectionalLight3D.new()
		add_child(lamp)
		lamp.rotation_degrees = Vector3(-42,151 if i==0 else -39,0)
		lamp.light_color = Color("ffebda" if i==0 else "a4d9ff")
		lamp.light_energy = .24 if i==0 else .29
		lamp.shadow_enabled = i==0
		lamp.directional_shadow_max_distance = 15
	floor_node = block(self,Vector3(0,-.06,0),Vector3(120,.12,120),Color("37455c"))
	var grid: ShaderMaterial = ShaderMaterial.new()
	grid.shader = preload("res://lab_floor.gdshader")
	floor_node.material_override = grid
	dark_floor = grid
	paper.shader = preload("res://studio_floor.gdshader")
	add_child(stairs)
	add_child(terrain)
	add_child(chair)
	for i: int in 18:
		block(stairs,Vector3(8.56,.18*(i+1)-.05,5.382+.29*i),Vector3(1.65,.1,.29),Color("536781"))
		block(stairs,Vector3(8.56,.18*(i+1)-.007,5.246+.29*i),Vector3(1.65,.014,.018),Color("62d7cd"))
	block(stairs,Vector3(8.56,3.18,11.45),Vector3(1.65,.12,2.),Color("536781"))
	for i: int in 2:
		var step: MeshInstance3D = block(terrain,Vector3(.235 if i else -.235,.009 if i else -.022,0),Vector3(.47,.125,1.1),Color("475870"))
		step.rotation.x = .084 if i else -.04
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		step.add_child(body)
		var hit: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(.47,.125,1.1)
		hit.shape = shape
		body.add_child(hit)
	block(chair,Vector3(0,.476,.02),Vector3(.58,.074,.465),Color("337070"))
	for i: int in [-1,1]:
		block(chair,Vector3(.234*i,.22,.02),Vector3(.042,.44,.388),Color("8397ac"))
	block(chair,Vector3(0,.728,.236),Vector3(.58,.52,.052),Color("337070"))
	add_child(stand)
	block(stand,Vector3(0,.536,-.326),Vector3(.082,1.072,.082),Color("485c73"))
	block(stand,Vector3(0,1.077,-.326),Vector3(.18,.03,.18),Color("2c7b78"))
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = preload("res://ball_contact.gd").RADIUS
	ball.height = ball.radius*2.
	prop.mesh = ball
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://lab_ball.gdshader")
	prop.material_override = finish
	add_child(prop)
	add_child(bone_lines)
	bone_lines.mesh = lines
	bone_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.no_depth_test = true
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.render_priority = 12
	select("rest")

func select(label: String) -> void:
	mode = label
	var studio: bool = label=="studio"
	backdrop.background_color = Color("f2f2f2") if studio else Color("24334a")
	backdrop.tonemap_mode = Environment.TONE_MAPPER_LINEAR if studio else Environment.TONE_MAPPER_FILMIC
	backdrop.tonemap_exposure = 1. if studio else .74
	floor_node.material_override = paper if studio else dark_floor
	stairs.visible = label in ["stairs","descent"]
	terrain.visible = label=="uneven"
	for body: StaticBody3D in terrain.find_children("*","StaticBody3D",true,false):
		body.collision_layer = 1 if terrain.visible else 0
	chair.visible = label in ["sit","chair","stand"]
	prop.visible = label in ["retrieve","grip"]
	stand.visible = label=="grip"
	prop.position = Vector3(0,1.19,-.326) if stand.visible else preload("res://ball_contact.gd").START

func overlay(rig: Skeleton3D, highlight: int, enabled: bool) -> void:
	lines.clear_surfaces()
	if not enabled:
		return
	lines.surface_begin(Mesh.PRIMITIVE_LINES,ink)
	for id: int in rig.get_bone_count():
		var parent: int = rig.get_bone_parent(id)
		if parent<0:
			continue
		lines.surface_set_color(Color("ffb24d") if id==highlight else Color("58fff0"))
		lines.surface_add_vertex(rig.to_global(rig.get_bone_global_pose(parent).origin))
		lines.surface_add_vertex(rig.to_global(rig.get_bone_global_pose(id).origin))
	lines.surface_end()
