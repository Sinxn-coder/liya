extends StaticBody3D

const MODEL: PackedScene = preload("res://gaming_corner.glb")
const SHADER: Shader = preload("res://gaming_corner.gdshader")
const STATIONERY: PackedScene = preload("res://stationery.glb")
const FACES: Array[String] = ["Pencil","Middle","File"]
const HEIGHTS: Array[float] = [.618,.438,.207]
const DEPTH: float = .316
const RollingChair = preload("res://rolling_chair.gd")
var chair: RollingChair = RollingChair.new()
var drawers: Array[AnimatableBody3D] = []
var stationery: Node3D = STATIONERY.instantiate() as Node3D
var writing: bool = false
var paused: bool = false
var liner: ShaderMaterial
var targets: Array[bool] = [false,false,false]
var travel: Array[float] = [0.,0.,0.]


func surface(part: String, original: BaseMaterial3D) -> ShaderMaterial:
	var key: String = original.resource_name
	var color: Color = original.albedo_color
	var oak: bool = key=="Oak"
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tint",Vector3(color.r,color.g,color.b))
	mat.set_shader_parameter("oak",oak)
	mat.set_shader_parameter("metal",key in ["Brass","Honey","Steel"])
	mat.set_shader_parameter("swivel",part in ["Swivel","Back","Arms"])
	mat.set_shader_parameter("drawer",part in FACES or part in ["Diary","Pen"])
	if part=="Pencil" and key=="Plum":
		var book: Vector3 = (stationery.get_node("Diary") as Node3D).position
		var pen: Vector3 = (stationery.get_node("Pen") as Node3D).position
		liner = mat
		mat.set_shader_parameter("liner",true)
		mat.set_shader_parameter("book_center",Vector2(book.x,book.z))
		mat.set_shader_parameter("pen_center",Vector2(pen.x,pen.z))
	mat.set_shader_parameter("cover",part=="Diary" and key=="Leather")
	mat.set_shader_parameter("textile",key in ["Rose","Latte","Floss","Berry","Raspberry","Satin","Peach","Cat","Bow"] and part in ["Swivel","Back","Arms"])
	mat.set_shader_parameter("quilt",key=="Latte")
	mat.set_shader_parameter("reverse",key=="Raspberry")
	mat.set_shader_parameter("pillow",key=="Cat")
	mat.set_shader_parameter("bow",key=="Bow")
	mat.set_shader_parameter("bow_art",preload("res://surfaces/heart_bow.svg"))
	var base: String = "oak_veneer_01" if oak else "rough_linen"
	var size: String = "2k" if oak else "1k"
	for pair: Array in [["grain","diff"],["relief","nor_gl"],["roughness_map","rough"]]:
		mat.set_shader_parameter(pair[0],load("res://surfaces/%s_%s_%s.jpg"%[base,pair[1],size]))
	return mat

func shape(body: PhysicsBody3D, center: Vector3, size: Vector3) -> void:
	var bounds: BoxShape3D = BoxShape3D.new()
	bounds.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = bounds
	collider.position = center
	body.add_child(collider)

func _ready() -> void:
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	# All three meshes share the top slide's coordinate system and follow its clearance stops.
	model.get_node("Pencil").add_child(stationery)
	stationery.visible = false
	for obj: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if obj.get_parent()==stationery:
			obj.lod_bias = 6.
		for i: int in obj.mesh.get_surface_count():
			obj.set_surface_override_material(i,surface(obj.name,obj.mesh.surface_get_material(i) as BaseMaterial3D))
	shape(self,Vector3(0.,.724,0.),Vector3(1.57,.058,.68))
	shape(self,Vector3(-.681,.349,0.),Vector3(.102,.698,.571))
	shape(self,Vector3(.532,.35,.027),Vector3(.432,.70,.535))
	shape(self,Vector3(-.18,.58,.244),Vector3(1.03,.225,.03))
	for i: int in FACES.size():
		var drawer: AnimatableBody3D = AnimatableBody3D.new()
		drawer.sync_to_physics = false
		drawer.name = FACES[i]+"Slide"
		add_child(drawer)
		var face: MeshInstance3D = model.get_node(FACES[i]) as MeshInstance3D
		face.reparent(drawer)
		shape(drawer,Vector3(.532,HEIGHTS[i],-.012),Vector3(.386,[.15,.192,.252][i],.55))
		shape(drawer,Vector3(.532,HEIGHTS[i],-.299),Vector3(.05,.05,.048))
		drawers.append(drawer)
	chair.name = "RollingChair"
	add_child(chair)
	chair.setup(model)

func interact(hit: Object) -> void:
	if hit==chair:
		chair.face_desk()
	elif hit is AnimatableBody3D:
		var index: int = drawers.find(hit)
		if index>=0 and not (index==0 and writing):
			targets[index] = not targets[index]

func advance(dt: float, viewer: Vector3, radius: float) -> void:
	chair.advance(dt)
	var walker: Vector3 = to_local(viewer)
	for i: int in drawers.size():
		if i==0 and writing and paused:
			continue
		var target: float = 1. if targets[i] else 0.
		if travel[i]==target:
			continue
		var progress: float = move_toward(travel[i],target,dt/.75)
		var amount: float = smoothstep(0.,1.,progress)
		var front: float = -.323-DEPTH*amount
		var gap: Vector2 = Vector2(maxf(0.,absf(walker.x-.532)-.197),maxf(0.,front-walker.z))
		var seat_pos: Vector3 = chair.position
		var chair_gap: Vector2 = Vector2(maxf(0.,absf(seat_pos.x-.532)-.197),maxf(0.,front-seat_pos.z))
		if targets[i] and (gap.length()<radius+.006 or chair_gap.length()<RollingChair.CLEARANCE+.006):
			continue
		var panel_pose: Transform3D = drawers[i].global_transform
		panel_pose.origin.z = global_position.z-DEPTH*amount
		var obstructed: bool = false
		for shape_node: CollisionShape3D in drawers[i].find_children("*","CollisionShape3D",false,false):
			if chair.touches(shape_node.shape,panel_pose*shape_node.transform):
				obstructed = true
				break
		if obstructed:
			continue
		travel[i] = progress
		if i==0:
			stationery.visible = progress>0.
		drawers[i].position.z = -DEPTH*amount
		var panel: MeshInstance3D = drawers[i].get_child(0) as MeshInstance3D
		for j: int in panel.mesh.get_surface_count():
			var mat: ShaderMaterial = panel.get_surface_override_material(j) as ShaderMaterial
			mat.set_shader_parameter("opening",amount)
