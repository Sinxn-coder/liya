extends StaticBody3D

const MODEL: PackedScene = preload("res://dressing.glb")
const GARMENTS: PackedScene = preload("res://garments.glb")
const MAKEUP: PackedScene = preload("res://makeup.glb")
const SHOES: PackedScene = preload("res://shoe_shelves.glb")
const SHOE_FINISH: Shader = preload("res://shoe_shelves.gdshader")
const PAIRS: Array[String] = ["RoseMary","ApricotKitty","LilacStar","MintDaisy","PeonyBunny","BluebellSky"]
const SHOE_TITLES: Array[String] = ["Rose Mary Janes","Apricot trainers","Lilac high-tops","Mint daisy","Peony bunny","Bluebell stars"]
const FINISH: Shader = preload("res://dressing_room.gdshader")
const GARMENT_FINISH: Shader = preload("res://garments.gdshader")
const MAKEUP_FINISH: Shader = preload("res://makeup.gdshader")
const GLASS: Shader = preload("res://dressing_mirror.gdshader")
const SURFACES: Array[String] = ["Lime","Floor","Oak","Pearl","Blush","Brass","Strip","Roof","Rug","Velvet","Dark"]
const MAKEUP_SURFACES: Array[String] = [
	"RoseGold","Lacquer","PowderPan","LipBullet","Bristle",
	"CrystalGlass","VanityMirror","QuiltedLeather","Marble","SpongeVelvet"
]
const MAKEUP_TIERS: Array[float] = [1.44,1.13,1.76,.82,2.13,.54]
const MAKEUP_TITLES: Array[String] = [
	"Eyeshadow & blush palettes",
	"Lipsticks, glosses & nail bar",
	"Brush atelier & lash tools",
	"Foundations, cushions & serums",
	"Crystal perfumes & apothecary",
	"Quilted train cases & pouches",
]
const GARMENT_SURFACES: Array[String] = [
	"HangerBeech","HangerChrome","HoodieFleece","HoodieRib","HoodieCord","HoodieChrome",
	"TeePrint","TeeJersey","TeeRib","SailorJersey","SailorNavy","SailorTape","SailorSatin",
	"SundressFloral","SundressSatin","LilacGingham","LilacLace","LilacPearl","LilacSatin",
	"WeddingSatin","WeddingLace","WeddingTulle","WeddingPearl",
	"SwimMain","SwimTrim","SwimCoral",
	"StrawberryPrint","StrawberryLace","StrawberryRed",
	"StarryVelvet","StarryGold",
	"KnitCable","KnitRib","KnitBelt","KnitBuckle",
	"ArmInsert",
	"SwimsuitRib","SwimsuitTrim","SwimsuitLining","SwimsuitGold",
	"HoodiePrint","HoodShell","HoodLining","HoodPink","HoodDown",
	"RoseJersey","RoseBand","RoseBinding","OriginalKnit",
]
const MID: float = -.86
var hangers: Dictionary[String,MeshInstance3D] = {}
var angles: Dictionary[String,float] = {}
const MIRROR: Vector3 = Vector3(5.49,1.18,-.96)
const HEIGHT: float = 2.09
const CLOTH_PICK: int = 1<<18
# Each linked Blender instance uses the same cut and its own dye and print.
const SET_IDS: Array[String] = ["Satin1","Satin2","Satin3","Satin4","Satin5","Satin6","Satin7"]
const SET_NAMES: Array[String] = [
	"Lavender daisy","Cherry bloom","Peach hearts","Mint sprigs","Sky bubbles","Honey stars","Midnight moon"
]
const SET_COLORS: Array[Color] = [
	Color("b39af5"),Color("f578a1"),Color("ffac8a"),Color("6cd5ae"),
	Color("68bbef"),Color("f4c45b"),Color("58569d")
]
var eye: Camera3D
var reflection: SubViewport = SubViewport.new()
var reflected_eye: Camera3D = Camera3D.new()
var door_visible: bool = false
var rail: Dictionary[String,MeshInstance3D] = {}
var rug: ShaderMaterial
var cabinet_doors: Array[AnimatableBody3D] = []
var satin_display: Node3D = Node3D.new()
var makeup_display: Node3D
var shoe_display: Node3D
var shelves: ShaderMaterial
var floorboards: ShaderMaterial
var doors_open: bool = false
var door_travel: float = 0.

func shoe_on_shelf(index: int, side: int) -> MeshInstance3D:
	return shoe_display.get_node(PAIRS[index]+("L" if side==0 else "R")) as MeshInstance3D

func shoe_at(screen: Vector2) -> int:
	var start: Vector3 = eye.project_ray_origin(screen)
	var ray: Vector3 = eye.project_ray_normal(screen)
	var best: float = INF
	var selected: int = -1
	for i: int in PAIRS.size():
		for side: int in 2:
			var shoe: MeshInstance3D = shoe_on_shelf(i,side)
			if not shoe.visible:
				continue
			var bounds: AABB = (shoe.global_transform*shoe.get_aabb()).grow(.005)
			var hit: Variant = bounds.intersects_ray(start,ray)
			if hit is Vector3 and start.distance_to(hit)<best:
				best = start.distance_to(hit)
				selected = i
	return selected

func display_pairs(worn_pair: int) -> void:
	shelves.set_shader_parameter("worn_pair",worn_pair)
	for i: int in PAIRS.size():
		for side: int in 2:
			shoe_on_shelf(i,side).visible = i!=worn_pair

func shoe_shadows(on: bool) -> void:
	rug.set_shader_parameter("occupied",on)
	floorboards.set_shader_parameter("occupied",on)

static func dye_set(mat: ShaderMaterial, index: int) -> void:
	var tint: Color = SET_COLORS[index]
	mat.set_shader_parameter("satin_dye",Vector3(tint.r,tint.g,tint.b))
	mat.set_shader_parameter("satin_print",index)

func hanger_at(point: Vector3, screen: Vector2) -> String:
	# A walker stops at the cabinet face. Continue the ray from that face
	# to the cloth, so oblique views still hit the correct garment.
	if absf(absf(point.z-MID)-1.134)>.02:
		return ""
	var end: Vector3 = point+eye.project_ray_normal(screen)*2.
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(point,end,CLOTH_PICK)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return "" if hit.is_empty() else String(hit.collider.get_parent().name)

func attach_door(leaf: MeshInstance3D) -> void:
	var hinge: AnimatableBody3D = AnimatableBody3D.new()
	hinge.name = String(leaf.name)+"Hinge"
	hinge.sync_to_physics = false
	add_child(hinge)
	hinge.global_transform = leaf.global_transform
	leaf.reparent(hinge)
	var sign_x: float = 1. if leaf.name=="CabinetLeft" else -1.
	var plate: BoxShape3D = BoxShape3D.new()
	plate.size = Vector3(.478,1.29,.030)
	var hit: CollisionShape3D = CollisionShape3D.new()
	hit.shape = plate
	hit.position = Vector3(sign_x*.2385,0.,.0045)
	hinge.add_child(hit)
	cabinet_doors.append(hinge)

func doors_clear() -> bool:
	return doors_open and door_travel>=1.

func sync_cabinet() -> void:
	# Neither the mirror nor oblique picking rays can see a closed rack.
	satin_display.visible = door_travel>0.
	for key: String in SET_IDS:
		var item: MeshInstance3D = rail[key]
		var picker: StaticBody3D = item.get_node("Pick") as StaticBody3D
		picker.collision_layer = CLOTH_PICK if item.visible and doors_clear() else 0

func set_doors(open: bool) -> void:
	doors_open = open
	sync_cabinet()

func advance_doors(dt: float) -> void:
	var target: float = 1. if doors_open else 0.
	if door_travel==target:
		return
	var start: bool = door_travel==0.
	door_travel = move_toward(door_travel,target,dt/.72)
	for hinge: AnimatableBody3D in cabinet_doors:
		var left: bool = hinge.name=="CabinetLeftHinge"
		var phase: float = smoothstep(.0,.94,door_travel) if left else smoothstep(.06,1.,door_travel)
		hinge.rotation.y = (-1. if left else 1.)*deg_to_rad(92.)*phase
	if start or door_travel==target:
		sync_cabinet()

func attach_hanger(wood: MeshInstance3D) -> void:
	# Blender places each origin at the fixed stem. Measure the direction
	# of the wooden arms so moving the rail in Blender also moves the grip.
	var key: String = String(wood.name).trim_prefix("Hanger_")
	hangers[key] = wood
	var vertices: PackedVector3Array = wood.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var tip: Vector3 = Vector3.ZERO
	for p: Vector3 in vertices:
		if p.z>tip.z:
			tip = p
	angles[key] = PI*.5+atan2(tip.x,tip.z)

func swivel(key: String, radians: float) -> void:
	var wood: MeshInstance3D = hangers[key]
	wood.rotation.y = radians
	var pivot: Vector3 = wood.position
	rail[key].transform = Transform3D(wood.basis,pivot-wood.basis*pivot)

func show_on_rail(worn: String, aside: String = "", layer: String = "") -> void:
	for key: String in rail:
		var item: MeshInstance3D = rail[key]
		item.visible = key!=worn and key!=aside and key!=layer
		if key in SET_IDS:
			continue
		var picker: StaticBody3D = item.get_node("Pick") as StaticBody3D
		picker.collision_layer = CLOTH_PICK if item.visible else 0
	sync_cabinet()

func obstacle(at: Vector3, size: Vector3) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var part: CollisionShape3D = CollisionShape3D.new()
	part.position = at
	part.shape = shape
	add_child(part)

func boundaries() -> void:
	obstacle(Vector3(4.12,-.072,MID),Vector3(3.28,.144,3.84))
	obstacle(Vector3(4.16,2.852,MID),Vector3(3.28,.184,3.92))
	obstacle(Vector3(5.67,1.38,MID),Vector3(.18,2.76,3.84))
	obstacle(Vector3(5.529,1.16,MIRROR.z),Vector3(.102,2.32,1.20))
	for s: float in [-1.,1.]:
		obstacle(Vector3(4.03,1.38,MID+s*1.83),Vector3(3.10,2.76,.18))
		obstacle(Vector3(4.03,1.292,MID+s*1.437),Vector3(2.98,2.584,.606))
		obstacle(Vector3(5.431,1.58,MIRROR.z+s*.81),Vector3(.282,.72,.19))
	var cushion: CylinderShape3D = CylinderShape3D.new()
	cushion.radius = .30
	cushion.height = .466
	var stool: CollisionShape3D = CollisionShape3D.new()
	stool.shape = cushion
	stool.position = Vector3(4.65,.233,-.10)
	add_child(stool)

func surface(key: String) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	if key=="Glass":
		mat.shader = GLASS
		mat.set_shader_parameter("image",reflection.get_texture())
		return mat
	var id: int = SURFACES.find(key)
	assert(id>=0,key)
	mat.shader = FINISH
	mat.set_shader_parameter("finish",id)
	if key=="Floor":
		mat.set_shader_parameter("pigment",preload("res://surfaces/wood_floor_diff_1k.jpg"))
	elif key=="Oak":
		mat.set_shader_parameter("pigment",preload("res://surfaces/oak_veneer_01_diff_2k.jpg"))
	elif key=="Lime":
		mat.set_shader_parameter("pigment",preload("res://surfaces/plastered_wall_02_diff_2k.jpg"))
	elif key in ["Velvet","Rug"]:
		mat.set_shader_parameter("pigment",preload("res://surfaces/rough_linen_diff_1k.jpg"))
	return mat

func garment_surface(key: String) -> ShaderMaterial:
	var id: int = GARMENT_SURFACES.find(key)
	assert(id>=0,key)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GARMENT_FINISH
	mat.set_shader_parameter("finish",id)
	if key=="HangerBeech":
		mat.set_shader_parameter("pigment",preload("res://surfaces/oak_veneer_01_diff_2k.jpg"))
		mat.set_shader_parameter("normal_tex",preload("res://surfaces/oak_veneer_01_nor_gl_2k.jpg"))
	else:
		mat.set_shader_parameter("pigment",preload("res://surfaces/rough_linen_diff_1k.jpg"))
		mat.set_shader_parameter("normal_tex",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
	return mat

func makeup_surface(key: String) -> ShaderMaterial:
	var id: int = MAKEUP_SURFACES.find(key)
	assert(id>=0,key)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = MAKEUP_FINISH
	mat.set_shader_parameter("finish",id)
	mat.set_shader_parameter("grain",preload("res://surfaces/rough_linen_diff_1k.jpg"))
	mat.set_shader_parameter("relief",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
	return mat

func install(camera: Camera3D) -> void:
	eye = camera
	boundaries()
	reflection.size = Vector2i(520,1045)
	reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reflection.gui_disable_input = true
	add_child(reflection)
	reflected_eye.cull_mask = 1
	reflected_eye.environment = eye.environment
	reflection.add_child(reflected_eye)
	reflected_eye.current = true
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	var finishes: Dictionary[String,ShaderMaterial] = {}
	for obj: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if obj.name=="Mirror":
			obj.layers = 2
		var is_door: bool = obj.name in ["CabinetLeft","CabinetRight"]
		for i: int in obj.mesh.get_surface_count():
			var key: String = obj.mesh.surface_get_material(i).resource_name
			var id: String = "Cabinet"+key if is_door else key
			if not finishes.has(id):
				finishes[id] = surface(key)
				if is_door:
					finishes[id].set_shader_parameter("cabinet",true)
			obj.set_surface_override_material(i,finishes[id])
	rug = finishes["Rug"]
	floorboards = finishes["Floor"]
	shelves = finishes["Pearl"]
	shoe_display = SHOES.instantiate() as Node3D
	shoe_display.name = "ShoeShelves"
	add_child(shoe_display)
	for i: int in PAIRS.size():
		var shoe_finish: ShaderMaterial = ShaderMaterial.new()
		shoe_finish.shader = SHOE_FINISH
		shoe_finish.set_shader_parameter("weave",preload("res://surfaces/rough_linen_diff_1k.jpg"))
		shoe_finish.set_shader_parameter("chappal",i>=3)
		for side: int in 2:
			shoe_on_shelf(i,side).material_override = shoe_finish
	for key: String in ["CabinetLeft","CabinetRight"]:
		attach_door(model.get_node(key) as MeshInstance3D)
	var clothes: Node3D = GARMENTS.instantiate() as Node3D
	clothes.name = "Garments"
	add_child(clothes)
	satin_display.name = "SatinDisplay"
	clothes.add_child(satin_display)
	var fabrics: Dictionary[String,ShaderMaterial] = {}
	var satin_shape: ConcavePolygonShape3D
	for obj: MeshInstance3D in clothes.find_children("*","MeshInstance3D",true,false):
		var variant: int = SET_IDS.find(String(obj.name))
		if variant>=0 or obj.name=="SatinRack":
			obj.reparent(satin_display)
		if String(obj.name).begins_with("Hanger_"):
			attach_hanger(obj)
		elif obj.name not in ["Hangers","SatinRack"]:
			rail[obj.name] = obj
			var picker: StaticBody3D = StaticBody3D.new()
			picker.name = "Pick"
			picker.collision_layer = CLOTH_PICK
			picker.collision_mask = 0
			obj.add_child(picker)
			var shape: CollisionShape3D = CollisionShape3D.new()
			var cloth: ConcavePolygonShape3D = satin_shape if variant>=0 else null
			if not cloth:
				cloth = obj.mesh.create_trimesh_shape()
				if variant>=0:
					satin_shape = cloth
			cloth.backface_collision = true
			shape.shape = cloth
			picker.add_child(shape)
		for i: int in obj.mesh.get_surface_count():
			var key: String = obj.mesh.surface_get_material(i).resource_name
			if obj.name=="SatinRack":
				obj.set_surface_override_material(i,finishes[key])
				continue
			if variant>=0:
				var satin: ShaderMaterial = garment_surface(key)
				dye_set(satin,variant)
				obj.set_surface_override_material(i,satin)
				continue
			if not fabrics.has(key):
				fabrics[key] = garment_surface(key)
			obj.set_surface_override_material(i,fabrics[key])
	makeup_display = MAKEUP.instantiate() as Node3D
	makeup_display.name = "Makeup"
	add_child(makeup_display)
	var cosmetics: Dictionary[String,ShaderMaterial] = {}
	for obj: MeshInstance3D in makeup_display.find_children("*","MeshInstance3D",true,false):
		for i: int in obj.mesh.get_surface_count():
			var key: String = obj.mesh.surface_get_material(i).resource_name
			if not cosmetics.has(key):
				cosmetics[key] = makeup_surface(key)
			obj.set_surface_override_material(i,cosmetics[key])
	sync_cabinet()

func _process(_dt: float) -> void:
	if not eye:
		return
	var p: Vector3 = eye.global_position
	var distance: float = MIRROR.x-p.x
	if distance<.06 or (p.x<2.30 and not door_visible) or eye.is_position_behind(MIRROR) and distance>1.6:
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# The glass bounds define an off-axis near plane. Clip the backing wall
	# and exclude the mirror layer so the viewport never samples itself.
	reflected_eye.global_position = Vector3(MIRROR.x+distance,p.y,p.z)
	reflected_eye.rotation.y = PI*.5
	reflected_eye.set_frustum(HEIGHT,Vector2(p.z-MIRROR.z,MIRROR.y-p.y),distance,distance+13.)
	reflection.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
