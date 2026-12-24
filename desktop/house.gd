extends Node3D

var walls: Array[Rect2] = []
var door: StaticBody3D
var sprig: Mesh
var cup: MeshInstance3D
var swivel: Node3D
var bedding := preload("res://bedding.gd").new()
var computer := preload("res://workstation.gd").new()
var kitchen := preload("res://kitchen.gd").new()
var actions: Dictionary = {}
var anchors: Dictionary = {"Tea":Vector3(0,0,0.65),"Garden":Vector3(0,0,-7),"Kitchen":Vector3(8,0,0),"Sofa":Vector3(-3.01,0,0),"Reading":Vector3(3,0,-2),"Desk":Vector3(2,0,9.1),"Balcony":Vector3(8.56,0,4.82)}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func wall(x: float,z: float,w: float,d: float) -> void:
	boundary(Vector3(x,1.6,z),Vector3(w,3.2,d))

func boundary(p: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	add_child(body)
	body.position = p
	body.add_child(hit)
	if p.y+size.y/2>.12 and p.y-size.y/2<1.8:
		walls.append(Rect2(Vector2(p.x,p.z)-Vector2(size.x,size.z)/2,Vector2(size.x,size.z)).grow(.38))
	return body

func table_shade(center: Vector3, width: float) -> void:
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*width
	shadow.mesh = plane
	shadow.position = center
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://dining_shade.gdshader")
	shadow.material_override = mat
	add_child(shadow)

func residence() -> void:
	var shell := (load("res://residence.glb") as PackedScene).instantiate()
	add_child(shell)
	for item: MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		var m := item.mesh.surface_get_material(0) as StandardMaterial3D
		match m.resource_name:
			"Marble":
				item.material_override = kitchen.surface(m)
			"Moss","Pond":
				var surface := ShaderMaterial.new()
				surface.shader = preload("res://grounds.gdshader")
				surface.set_shader_parameter("pond",m.resource_name=="Pond")
				if m.resource_name=="Moss":
					var patches: FastNoiseLite = FastNoiseLite.new()
					patches.seed = 1047
					patches.frequency = .022
					patches.fractal_octaves = 4
					var field: Image = patches.get_seamless_image(256,256)
					field.generate_mipmaps()
					surface.set_shader_parameter("patches",ImageTexture.create_from_image(field))
				item.material_override = surface
			"Deck":
				m.albedo_texture = load("res://surfaces/wood_floor_diff_1k.jpg")
				m.normal_enabled = true
				m.normal_texture = load("res://surfaces/wood_floor_nor_gl_1k.jpg")
				m.normal_scale = .45
				m.roughness_texture = load("res://surfaces/wood_floor_rough_1k.jpg")
				m.uv1_scale = Vector3.ONE*.64
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			"Sprig":
				sprig = item.mesh
				item.visible = false
				m.vertex_color_use_as_albedo = true
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.albedo_color = Color.WHITE
			"Granite":
				m.normal_enabled = true
				m.normal_texture = load("res://surfaces/rough_linen_nor_gl_1k.jpg")
				m.normal_scale = 1.6
			"Cup":
				cup = item
				cup.position = Vector3(4.99,.934,-2.617)
				actions["Cup"] = {"object":cup,"point":cup.position+Vector3(-.094,-.934,.39),"hand":cup.position+Vector3(.114,.059,.084),"facing":Vector3.FORWARD,"clip":"reach","duration":4.1}
				m.roughness = .2
			"Hinoki","Chestnut":
				m.albedo_texture = load("res://surfaces/wood_floor_diff_1k.jpg")
				m.albedo_color = Color("ffdfbf" if m.resource_name=="Hinoki" else "bf916f")
				m.normal_enabled = true
				m.normal_texture = load("res://surfaces/wood_floor_nor_gl_1k.jpg")
				m.normal_scale = 0.34
				m.roughness_texture = load("res://surfaces/wood_floor_rough_1k.jpg")
			"Straw","Paper","Clay":
				m.normal_enabled = true
				m.normal_texture = load("res://surfaces/rough_linen_nor_gl_1k.jpg")
				m.normal_scale = 0.65
				m.uv1_scale = Vector3.ONE*2
			"Rice":
				m.emission_enabled = true
				m.emission = Color("ffca89")
				m.emission_energy_multiplier = 1.45
			"Glass":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(0.69,0.83,0.87,0.105)
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func plant(x: float,z: float,y: float=0.0) -> void:
	var specimen: Node3D = (load("res://nature/potted_plant_01/potted_plant_01_1k.gltf") as PackedScene).instantiate()
	add_child(specimen)
	specimen.position = Vector3(x,y,z)
	specimen.rotation.y = x*z
	specimen.scale = Vector3.ONE*1.14

func lamp(x: float,z: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	add_child(light)
	light.position = Vector3(x,2.1,z)
	light.light_color = Color("ffcf96")
	light.omni_range = 5
	light.light_energy = 1.7

func build() -> void:
	rng.seed = 22
	boundary(Vector3(0,-.13,0),Vector3(38,.2,38))
	boundary(Vector3(2.5,-.09,3.5),Vector3(17,.16,15))
	salon()
	residence()
	wall(-6,3.5,0.16,15)
	wall(11,0.45,0.16,8.9)
	wall(11,8.65,0.16,4.7)
	boundary(Vector3(11,2.73,5.6),Vector3(0.23,0.95,1.43))
	for side: int in [-1,1]:
		boundary(Vector3(11.8,1.24,5.6+side*0.79),Vector3(0.14,2.48,0.14))
	boundary(Vector3(11.75,2.52,5.6),Vector3(2,0.19,2.32))
	wall(2.5,11,17,0.16)
	wall(8.5,-4,5,0.16)
	for side: int in [-1,1]:
		wall(side*3.6,5,4.8,0.15)
		wall(6,side*2.6,0.15,3.0)
		wall(6,side*2+7,0.15,2.3)
		boundary(Vector3(side*3.6,0.14,-4),Vector3(4.8,0.28,0.15))
	door = boundary(Vector3(2.4,1.36,-3.84),Vector3(2.35,2.72,.08))
	walls.pop_back()
	var art: MeshInstance3D = MeshInstance3D.new()
	var canvas: QuadMesh = QuadMesh.new()
	canvas.size = Vector2(2.92,1.66)
	art.mesh = canvas
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = preload("res://print.gdshader")
	art.material_override = ink
	add_child(art)
	art.position = Vector3(-5.78,1.86,0.3)
	art.rotation.y = PI/2
	boundary(Vector3(-4,0.23,0),Vector3(1.14,0.4,3.8))
	boundary(Vector3(-1.42,0.245,0),Vector3(1.47,0.36,2.42))
	boundary(Vector3(4.9,1.18,-2.8),Vector3(1.85,2.36,0.51))
	for x: float in [-4.95,3.53]:
		plant(x,-2.9)
		plant(x,3.6)
	lamp(-1.42,0)
	lamp(3,2)
	other_rooms()
	garden()
	bake_grid()

func other_rooms() -> void:
	add_child(kitchen)
	kitchen.setup()
	boundary(Vector3(10.48,.98,-1.82),Vector3(.84,1.96,.94))
	boundary(Vector3(8.5,0.46,-3.23),Vector3(4.6,0.92,1.12))
	boundary(Vector3(8.58,0.74,2.9),Vector3(2.5,0.1,1.21))
	for i: int in [-1,1]:
		for j: int in [-1,1]:
			boundary(Vector3(8.58+i*0.7,0.24,2.9+j*1.1),Vector3(0.58,0.48,0.5))
	lamp(8.58,2.9)
	lamp(0,8)
	boundary(Vector3(-3,.36,9),Vector3(2.4,.72,3))
	boundary(Vector3(2,.765,10),Vector3(2.8,.07,1))
	# Keep the 9.125 m navigation cell open between the desk and parked chair.
	walls[-1] = walls[-1].grow(-.06)
	var studio := (load("res://workspace.glb") as PackedScene).instantiate()
	add_child(studio)
	var screen := studio.find_child("Shoji",true,false) as Node3D
	screen.reparent(door,false)
	swivel = studio.find_child("Swivel",true,false) as Node3D
	# Seat and back travel with the rollers. Layer 2 blocks the free camera
	# player while the seated avatar uses the authored chair alignment.
	var chair_body := StaticBody3D.new()
	chair_body.collision_layer = 2
	chair_body.collision_mask = 0
	swivel.add_child(chair_body)
	for pos: Vector3 in [Vector3(2,.39,8.55),Vector3(2,.83,8.198)]:
		var shape := BoxShape3D.new()
		shape.size = Vector3(.54,.15,.47) if pos.y<.5 else Vector3(.48,.73,.104)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		chair_body.add_child(hit)
		hit.position = pos
	table_shade(Vector3(8.59,.7934,2.61),.342)
	table_shade(Vector3(8.58,.7934,3.085),.427)
	for side: int in [-1,1]:
		for seat: int in [-1,1]:
			var place := Vector3(8.58+.696*side,.7955,2.9+.343*seat)
			table_shade(place,.42)
			table_shade(place+Vector3(.197*seat,-.006,.284*-seat),.205)
	var fruits := ["Apple","Pear","Mandarin","Grape"]
	for part: MeshInstance3D in studio.find_children("*","MeshInstance3D",true,false):
		for surface: int in part.mesh.get_surface_count():
			var m := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if m.resource_name in fruits:
				var skin := ShaderMaterial.new()
				skin.shader = preload("res://orchard.gdshader")
				skin.set_shader_parameter("peel",m.albedo_color)
				skin.set_shader_parameter("variety",fruits.find(m.resource_name))
				part.set_surface_override_material(surface,skin)
			if m.resource_name in ["Crystal","Waterline"]:
				var glass := ShaderMaterial.new()
				glass.shader = preload("res://pitcher.gdshader")
				glass.set_shader_parameter("water",m.resource_name=="Waterline")
				glass.render_priority = 2 if m.resource_name=="Crystal" else 1
				part.set_surface_override_material(surface,glass)
			if m.resource_name in ["Oak","Walnut","Teak","Linen","Indigo"]:
				var wood := m.resource_name in ["Oak","Walnut","Teak"]
				m.normal_enabled = true
				m.normal_texture = load("res://surfaces/wood_floor_nor_gl_1k.jpg" if wood else "res://surfaces/rough_linen_nor_gl_1k.jpg")
				m.normal_scale = .54
				if not wood and part.name=="Rooms":
					m.albedo_texture = load("res://surfaces/rough_linen_diff_1k.jpg")
				if wood:
					m.albedo_texture = load("res://surfaces/wood_floor_diff_1k.jpg")
	bedding.setup(studio)
	add_child(computer)
	computer.setup(studio)
	# Keep the approach lane beside the extended seat clear.
	walls.append(Rect2(1.32,7.97,1.36,1.06))
	for i: int in 18:
		if i%2 == 0:
			for side: int in [-1,1]:
				boundary(Vector3(8.56+side*0.85,0.18*i+0.49,5.4+i*0.29),Vector3(0.055,1.1,0.055))
	var ramp := boundary(Vector3(8.56,1.58,7.87),Vector3(1.68,.14,6.15))
	walls.pop_back()
	walls.append(Rect2(7.35,5.1,2.49,5.5))
	ramp.rotation.x = -atan2(3.24,5.22)
	boundary(Vector3(8.5,3.13,11.74),Vector3(5,.2,2.55))
	for i: int in 17:
		boundary(Vector3(6+i*0.31,3.84,12.92),Vector3(0.07,1.15,0.07))
	boundary(Vector3(8.5,4.42,12.92),Vector3(5.15,0.1,0.12))
	for side: int in [-1,1]:
		boundary(Vector3(8.5+side*2.5,3.82,11.74),Vector3(0.11,1.13,2.55))
	boundary(Vector3(7.27,3.43,11.7),Vector3(1.3,0.26,0.56))

func garden() -> void:
	var leaves: MultiMeshInstance3D = MultiMeshInstance3D.new()
	add_child(leaves)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sprig
	mm.instance_count = 9*32*40
	leaves.multimesh = mm
	for i: int in range(-4,5):
		var x: float = i*3.35-0.7
		var z: float = -10+sin(i*23.79)*1.16
		boundary(Vector3(x,1.6,z),Vector3(.34,2.4,.36))
		for j: int in 32:
			var a: float = j*2.4
			var r: float = rng.randf_range(0,2.2)
			var center: Vector3 = Vector3(x+cos(a)*r,4.1-r*0.57+rng.randf_range(-0.44,0.45),z+sin(a)*r)
			for k: int in 40:
				var idx: int = ((i+4)*32+j)*40+k
				var v: Vector3 = Vector3(rng.randf_range(-1,1),rng.randf_range(-0.55,0.55),rng.randf_range(-1,1))
				var color: Color = Color((["f9b6b5","d77d84","ffdbcb"] if i%3 == 0 else ["7e9c41","a6b950","38735b"])[k%3])
				mm.set_instance_color(idx,color)
				mm.set_instance_transform(idx,Transform3D(Basis.from_euler(v*2.5).scaled(Vector3.ONE*.87),center+v))
	for i: int in 2:
		var x: float = -2.7-i*1.68
		var z: float = -7-i*1.38
		boundary(Vector3(x,.75,z),Vector3(.74,1.5,.74))

func bake_grid() -> void:
	var region: NavigationRegion3D = NavigationRegion3D.new()
	var nav: NavigationMesh = NavigationMesh.new()
	var points: PackedVector3Array = PackedVector3Array()
	for x: int in 65:
		for z: int in 81:
			points.append(Vector3(-5.5+x*0.25,0,-9.5+z*0.25))
	nav.vertices = points
	for x: int in 64:
		for z: int in 80:
			var k: int = x*81+z
			var p: Vector2 = Vector2(points[k].x+0.125,points[k].z+0.125)
			var ok: bool = p.y > -4 or abs(p.x)<1
			for rect: Rect2 in walls:
				if rect.has_point(p):
					ok = false
					break
			if ok:
				nav.add_polygon(PackedInt32Array([k,k+81,k+82,k+1]))
	region.navigation_mesh = nav
	add_child(region)

func salon() -> void:
	var furniture: Node3D = (load("res://salon.glb") as PackedScene).instantiate()
	add_child(furniture)
	for item: MeshInstance3D in furniture.find_children("*","MeshInstance3D",true,false):
		for i: int in item.mesh.get_surface_count():
			var m: StandardMaterial3D = item.mesh.surface_get_material(i) as StandardMaterial3D
			match m.resource_name:
				"Linen","Piping","Indigo","Ochre","Ecru":
					m.normal_enabled = true
					m.normal_texture = load("res://surfaces/rough_linen_nor_gl_1k.jpg")
					m.normal_scale = 0.8
					m.roughness_texture = load("res://surfaces/rough_linen_rough_1k.jpg")
					m.uv1_scale = Vector3.ONE*1.6
				"Washi":
					m.emission_enabled = true
					m.emission = Color("ffbd7e")
					m.emission_energy_multiplier = 1.3
				"Oak","Walnut":
					m.normal_enabled = true
					m.normal_texture = load("res://surfaces/wood_floor_nor_gl_1k.jpg")
					m.normal_scale = 0.3
	for side: int in [-1,1]:
		var sconce: OmniLight3D = OmniLight3D.new()
		add_child(sconce)
		sconce.position = Vector3(-5.11,1.27,2.1*side)
		sconce.light_color = Color("ffb874")
		sconce.omni_range = 2.7
		sconce.light_energy = 2.2



