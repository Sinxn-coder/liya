extends Node3D

var parts: Dictionary = {}
var opened := false
var running := false
var cooking := false
var brewed := false
var pouring := false
var water := 0.0
var coffee := 0.0
var temperature := 0.0
var serving := false
var fruit := false
var under_tap := false
var worker := preload("res://kitchen_work.gd").new()
var view := ""
var timer := 0.0
var angle := 0.0
var cold := OmniLight3D.new()
var hot := OmniLight3D.new()
var steam := CPUParticles3D.new()
var fridge := Node3D.new()
var plate_food := Node3D.new()
var glass := Node3D.new()
var cup := Node3D.new()
var on_tray := false
var sink_level := 0.0
var soup_stream := MeshInstance3D.new()
var basin_water := MeshInstance3D.new()
var ripples: Array[MeshInstance3D] = []
var message := "Click the fridge, tap, cooktop or coffee machine"
const SHOTS := {
	"": [Vector3(7.85,1.69,-.44),Vector3(8.62,1.12,-2.65),58.0],
	"cold":[Vector3(8.20,1.25,-2.08),Vector3(10.41,1.02,-1.78),55.0],
	"tap":[Vector3(7.67,1.73,-2.03),Vector3(7.94,1.05,-3.20),51.0],
	"heat":[Vector3(8.82,1.68,-1.94),Vector3(9.49,1.09,-3.12),51.0],
	"coffee":[Vector3(7.23,1.65,-2.04),Vector3(6.86,1.28,-3.14),46.0],
	"serve":[Vector3(9.52,1.61,-2.14),Vector3(10.31,1.12,-3.1),43.0]
}

func surface(m: StandardMaterial3D) -> ShaderMaterial:
	var finish := 0
	match m.resource_name:
		"Steel","Chrome","Brass": finish = 1
		"Marble": finish = 2
		"Oak","Walnut","Cork": finish = 3
		"Ceramic": finish = 4
		"Citrus","Tomato","Lime","Soup","Cream": finish = 5
		"Black","Oil": finish = 6
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://kitchen_surface.gdshader")
	mat.set_shader_parameter("finish",finish)
	mat.set_shader_parameter("tint",m.albedo_color)
	mat.set_shader_parameter("wood",preload("res://surfaces/wood_floor_diff_1k.jpg"))
	return mat

func setup() -> void:
	var model := (preload("res://kitchen.glb") as PackedScene).instantiate()
	add_child(model)
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		parts[String(node.name)] = node
		if node.name in ["Flow","Tumbler","Drink"]:
			node.material_override = liquid(node.name=="Tumbler")
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif node.name!="Heat":
			for i: int in node.mesh.get_surface_count():
				node.set_surface_override_material(i,surface(node.mesh.surface_get_material(i)))
	var flow := ShaderMaterial.new()
	flow.shader = preload("res://tap_water.gdshader")
	parts.Flow.material_override = flow
	for holder: Node3D in [fridge,plate_food,glass,cup,cold,hot,steam,basin_water]:
		add_child(holder)
	for id: String in ["ColdCase","ColdDoor","Produce"]:
		parts[id].reparent(fridge,false)
	fridge.position = Vector3(10.513,0,-1.82)
	fridge.rotation.y = -PI/2
	cold.position = Vector3(10.18,1.51,-1.82)
	cold.light_color = Color("d6f1ff")
	cold.omni_range = 1.37
	hot.position = Vector3(9.11,1.107,-3.02)
	hot.light_color = Color("ff5820")
	hot.omni_range = .43
	var heat := StandardMaterial3D.new()
	heat.emission_enabled = true
	heat.emission = Color("ff3710")
	heat.emission_energy_multiplier = 3
	parts.Heat.material_override = heat
	steam.position = Vector3(9.11,1.17,-3.022)
	steam.amount = 32
	steam.lifetime = 1.5
	steam.direction = Vector3.UP
	steam.gravity = Vector3(0,.08,0)
	steam.initial_velocity_min = .08
	steam.initial_velocity_max = .14
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = .062
	var puff := SphereMesh.new()
	puff.radius = .019
	puff.height = .064
	var haze := StandardMaterial3D.new()
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.albedo_color = Color(1,1,1,.082)
	puff.material = haze
	steam.mesh = puff
	steam.emitting = false
	for id: String in ["Mug","Coffee"]:
		parts[id].reparent(cup,false)
	cup.position = Vector3(6.86,1.078,-2.967)
	parts.Coffee.position.y = .016
	parts.Pour.position = Vector3(6.86,1.306,-2.967)
	for id: String in ["Tumbler","Drink"]:
		parts[id].reparent(glass,false)
	glass.position = Vector3(7.45,1,-2.814)
	parts.Drink.position.y = .011
	parts.Bowls.position = Vector3(8.558,1,-2.824)
	parts.Serving.position = Vector3(8.558,1.119,-2.824)
	parts.Flow.position = Vector3(7.99,1.244,-2.98)
	var pool := BoxMesh.new()
	pool.size = Vector3(.743,.004,.321)
	basin_water.mesh = pool
	basin_water.material_override = liquid(false)
	basin_water.position = Vector3(7.99,.794,-3.219)
	for i: int in 3:
		var wave := MeshInstance3D.new()
		var circle := TorusMesh.new()
		circle.inner_radius = .09
		circle.outer_radius = .093
		wave.mesh = circle
		wave.material_override = liquid(true)
		add_child(wave)
		ripples.append(wave)
	for i: int in 3:
		var apple := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = .051
		ball.height = .099
		apple.mesh = ball
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://orchard.gdshader")
		skin.set_shader_parameter("variety",i)
		skin.set_shader_parameter("peel",[Color("ba2234"),Color("a8c338"),Color("fb8520")][i])
		apple.material_override = skin
		plate_food.add_child(apple)
		apple.position = Vector3(.061*cos(i*TAU/3),.05,.061*sin(i*TAU/3))
	plate_food.position = Vector3(9.72,1.014,-2.85)
	parts.Basket.position = Vector3(9.72,1,-2.85)
	parts.Plates.position = Vector3(-.336,0,.403)
	for id: String in ["Hob","Heat","Pot","Dial"]:
		parts[id].position.x -= .27
	hot.position.x -= .27
	steam.position.x -= .27
	parts.Scoop.reparent(parts.Ladle,false)
	var stream := CylinderMesh.new()
	stream.top_radius = .01
	stream.bottom_radius = .006
	stream.height = 1.
	soup_stream.mesh = stream
	soup_stream.material_override = parts.Serving.get_surface_override_material(0)
	add_child(soup_stream)
	parts.Ladle.position = Vector3(8.84,1.138,-3.022)
	parts.Lever.position = Vector3(7.68,1.094,-2.893)
	parts.BrewSwitch.position = Vector3(6.944,1.45,-2.842)
	parts.Espresso.position.z += .118
	_process(0)

func liquid(clear: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://pitcher.gdshader")
	mat.set_shader_parameter("water",not clear)
	mat.render_priority = 2 if clear else 1
	return mat

func camera(eye: Camera3D) -> void:
	if worker.busy and worker.in_place:
		worker.camera(eye)
		return
	if worker.job!="" and view=="":
		eye.position = Vector3(7.91,2.77,-1.01)
		eye.look_at(Vector3(8.56,1.12,-2.98))
		eye.fov = 61
		return
	var shot: Array = SHOTS[view]
	eye.position = shot[0]
	eye.look_at(shot[1])
	eye.fov = shot[2]

func pick(eye: Camera3D, screen: Vector2) -> String:
	var origin := eye.project_ray_origin(screen)
	var direction := eye.project_ray_normal(screen)
	var nearest := INF
	var result := ""
	for id: String in ["ColdDoor","Produce","ColdCase","Basin","Faucet","Lever","TapBase","Flow","Tumbler","Espresso","BrewSwitch","Mug","Hob","Dial","Heat","Pot","Ladle","Bowls","Plates","Basket"]:
		var node: MeshInstance3D = parts[id]
		if not node.visible or (id=="Produce" and not opened):
			continue
		var ray: Vector3 = node.global_basis.inverse()*direction
		var hit: Variant = node.get_aabb().grow(.012).intersects_ray(node.to_local(origin),ray)
		if hit!=null:
			# The machine and basin bounds include the empty space around each cup.
			if id in ["Tumbler","Mug"]:
				return id
			var distance := origin.distance_to(node.to_global(hit))
			if distance<nearest:
				nearest = distance
				result = id
	return result

func request(actor: CharacterBody3D, id: String) -> void:
	if worker.busy:
		return
	if id=="":
		view = ""
		message = "Choose a kitchen task"
	else:
		worker.begin(self,actor,id)

func _process(dt: float) -> void:
	timer += dt
	parts.ColdDoor.rotation.y = angle*1.12
	cold.light_energy = angle*.32
	parts.Heat.visible = cooking
	hot.light_energy = 1.4 if cooking else 0.
	temperature = move_toward(temperature,1. if cooking else 0.,dt*(.24 if cooking else .06))
	steam.emitting = temperature>=.87
	var level_soup: float = worker.soup_fill
	parts.Serving.visible = level_soup>.001
	parts.Serving.position.y = 1.065+.054*level_soup
	var radius: float = .48+.52*level_soup
	parts.Serving.scale = Vector3(radius,1,radius)
	soup_stream.visible = level_soup>.001 and level_soup<.999
	if soup_stream.visible:
		var lip: Vector3 = parts.Ladle.to_global(Vector3(-.047,.047,0))
		var height: float = maxf(.001,lip.y-parts.Serving.position.y)
		soup_stream.scale.y = height
		soup_stream.position = lip-Vector3.UP*height*.5
	parts.Scoop.visible = worker.scooped
	if pouring:
		coffee = minf(1,coffee+dt*.32)
		if coffee>=1:
			pouring = false
			brewed = true
			message = "Coffee ready   •   Serving"
	parts.Coffee.visible = coffee>0
	parts.Coffee.scale.y = maxf(.001,coffee)
	parts.Pour.visible = pouring
	parts.Pour.scale.y = (1.306-1.094-coffee*.085)/.213
	var filling := under_tap and glass.position.distance_to(Vector3(7.99,1.025,-2.98))<.001
	if running and filling:
		water = minf(1,water+dt*.45)
		
	sink_level = move_toward(sink_level,1. if running and not under_tap else 0.,dt*.83)
	basin_water.visible = sink_level>.01
	basin_water.position.y = .794+.026*sink_level
	parts.Flow.visible = running and (not under_tap or filling)
	var level: float = 1.036+water*.123 if filling else basin_water.position.y
	parts.Flow.scale = Vector3(1+.04*sin(timer*28),(1.244-level)/.47,1+.04*cos(timer*28))
	parts.Drink.visible = water>0
	parts.Drink.scale.y = maxf(.001,water)
	for i: int in 3:
		var phase := fposmod(timer*1.52+i/3.,1.)
		ripples[i].visible = parts.Flow.visible
		ripples[i].position = Vector3(7.99,level+.003,-2.98)
		ripples[i].scale = Vector3.ONE*(.10+phase*(.24 if filling else 1.1))
