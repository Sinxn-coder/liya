extends Node3D

const Controls = preload("res://furniture_controls.gd")
const Comfort = preload("res://comfort.gd")
var comfort: Comfort = Comfort.new()
var status_seconds: float = 0.
const Blanket = preload("res://blanket.gd")
const Sofa = preload("res://sofa.gd")
const GamingCorner = preload("res://gaming_corner.gd")
const DressingRoom = preload("res://dressing_room.gd")
const Wardrobe = preload("res://wardrobe.gd")
var wardrobe: Wardrobe = Wardrobe.new()
const Navigation = preload("res://room_navigation.gd")
const GroundFloor = preload("res://ground_floor.gd")
var extension: GroundFloor = GroundFloor.new()
var nav: Navigation = Navigation.new()
const Goals = preload("res://room_goals.gd")
var goals: Goals = Goals.new()
const WalkCamera = preload("res://walk_camera.gd")
var lens: WalkCamera = WalkCamera.new()
var resume_walk: bool = false
var stopping_for_bed: bool = false
var rack_open: bool = false
var makeup_open: bool = false
var shoes_open: bool = false
var shorts_open: bool = false
var shorts_shelf: bool = false
var shoe_preview: bool = false
var shoe_orbit: Vector2 = Vector2.ZERO
var shoe_pan: Vector2 = Vector2.ZERO
var makeup_tier: int = 0
var makeup_pan: Vector2 = Vector2.ZERO
var mirror_fov: float = 66.
const Computer = preload("res://computer.gd")
const ComputerUser = preload("res://computer_user.gd")
var pc_user: ComputerUser
var pc_seated: bool = false
var next_visit: String = ""
var after_draw: String = ""
var outfit_on_arrival: String = ""
const Reach = Wardrobe.RoomReach
const Transfer = preload("res://chair_transfer.gd")
var transfer: Transfer = Transfer.new()
enum DeskView { WIDE, HANDS, SCREEN }
var pc_view: DeskView = DeskView.WIDE
const Diary = preload("res://diary.gd")
const Writer = preload("res://diary_writer.gd")
var writer: Writer
const Sitter = preload("res://seated_liya.gd")
var sitter: Sitter
var seat_liya: bool = false
var after_writing: String = ""
var close_up: bool = false
var diary_from_writer: bool = false
var diary: Diary = Diary.new()
var restore_controls: bool = true
const DESK_CENTER: Vector3 = Vector3(1.36,0.,2.19)
const SOFA_CENTER: Vector3 = Vector3(-1.495,0.,2.101)
const Linen = preload("res://bed_linen.gd")
const Rug = preload("res://bedroom_rug.gd")
var carpet: Rug = Rug.new()
const PLUSHIES: PackedScene = preload("res://floorfriends.glb")
const BUNNY: Vector3 = Vector3(-.26,0.,2.277)
const STAR: Vector3 = Vector3(.091,0.,2.175)
const BED_CENTER: Vector3 = Vector3(-.915,0.,-1.418)
const MODEL: PackedScene = preload("res://bedroom.glb")
const FINISH: Shader = preload("res://bedroom.gdshader")
const INTERIOR: Shader = preload("res://interior.gdshader")
const SURFACES: Array[String] = ["Lime","Floor","Oak","Walnut","Roof","Dark","Bronze","Brass","Gasket",
	"Enamel","Matboard","Art","View","Voile","Glow","Washi","PetalBlush","RoofGlow","StarGlow"]
const WIDTH: float = .924
const STOP: float = 1.763
const HINGE: Vector3 = Vector3(1.52,0.,-2.594)
const POCKET_TRAVEL: float = Wardrobe.PocketPull.TRAVEL
const POCKET_HALF: float = Wardrobe.PocketPull.HALF_WIDTH
const START: Vector3 = Vector3(.34,0.,-.793)
const WINDOW_VIEW: Vector3 = Vector3(1.65,0.,-.60)
const BED_VIEW: Vector3 = Vector3(1.1,0.,1.46)
const START_YAW: float = -2.78
const START_PITCH: float = -.325
const START_FOV: float = 42.
var corner: GamingCorner = GamingCorner.new()
var computer: Computer = Computer.new()
const RollingChair = preload("res://rolling_chair.gd")
var riding: bool = false
var chair_gaze: Vector2
var moving_chair: bool = false
var chair_target: Vector3
var grabbed_height: float
var grabbed_offset: Vector3
const RADIUS: float = .205
var sash: MeshInstance3D
var curtains: MeshInstance3D
var half_fold: int
var full_fold: int
var window_open: bool = false
var curtains_closed: bool = false
var curtain_goal: float = 0.
var requested_cover: float = 0.
var pulling_chain: bool = false
var chain_grab: Vector3
var follow_draw: bool = false
var travel: float = 0.
var gathering: float = 0.
var hem_lag: float = 0.
var daylight_materials: Array[ShaderMaterial] = []
var clock_override: float = -1.
var clock_hour: float = 14.
var clock_tick: float = 0.
var roof_lights_mode: int = 0
var roof_lamp_level: float = .28
const DAY_KEYS: Array = [
	[0.0,  .00, .00, .00,  .40, 1.00,  .74,  .04,  .26, .31, .49,  .56, .70, 1.00,  .34, .48, .80,  .08, .11, .22],
	[4.5,  .02, .12, .00,  .26, 1.00,  .56,  .22,  .30, .35, .52,  .62, .68,  .94,  .46, .52, .78,  .14, .16, .30],
	[5.5,  .28, .78, .00,  .46,  .88,  .50,  .28,  .62, .56, .68, 1.00, .72,  .54, 1.00, .72, .68,  .60, .52, .68],
	[6.5,  .68, .96, .00,  .96,  .50,  .58,  .25,  .91, .81, .78, 1.00, .78,  .52, 1.00, .82, .70,  .95, .79, .73],
	[8.0,  .96, .18, .00,  .98,  .30,  .78,  .18,  .96, .95, .96, 1.00, .90,  .72,  .96, .96, 1.00, .88, .93, .97],
	[12.5, 1.00, .00, .00, 1.00,  .26, 1.12, -.04,  .97, .97, .98, 1.00, .93,  .76,  .94, .97, 1.00, .95, .94, .91],
	[15.0, 1.00, .00, .08, 1.04,  .28,  .91, -.28,  .98, .95, .92, 1.00, .842, .545, .98, .94, .88,  .95, .94, .91],
	[17.0,  .88, .00, .62, 1.16,  .46,  .64, -.30,  .95, .80, .69, 1.00, .68,  .36, 1.00, .72, .48,  .96, .77, .62],
	[18.1,  .54, .00, 1.00, 1.24,  .76,  .52, -.32,  .82, .62, .59, 1.00, .52,  .24, 1.00, .54, .36,  .88, .53, .46],
	[19.2,  .14, .00, .38,  .24,  .96,  .54, -.22,  .43, .41, .60,  .82, .60,  .72,  .68, .52, .76,  .24, .23, .42],
	[20.5,  .00, .00, .00,  .38, 1.00,  .66, -.14,  .27, .32, .50,  .55, .69, 1.00,  .34, .48, .80,  .09, .12, .24],
	[24.0,  .00, .00, .00,  .40, 1.00,  .74,  .04,  .26, .31, .49,  .56, .70, 1.00,  .34, .48, .80,  .08, .11, .22],
]
var mode: String = "walk"
var controls: Controls = Controls.new()
var grab_button: int = 0
var angle_view: Vector2
var sofa: Sofa = Sofa.new()
var sofa_review: bool = false
var sofa_pending: bool = false
var bed_pending: bool = false
var read_pending: bool = false
var bed: Linen = Linen.new()
var dragging_fabric: bool = false
var eye: Camera3D = Camera3D.new()
var viewer: CharacterBody3D = CharacterBody3D.new()
var pivot: AnimatableBody3D = AnimatableBody3D.new()
var pocket: AnimatableBody3D = AnimatableBody3D.new()
var dressing: DressingRoom = DressingRoom.new()
var pocket_shape: BoxShape3D
var pocket_closed: Vector3
var pocket_open: bool = false
var pocket_progress: float = 0.
var pocket_opened_frame: int = -1
var pocket_held: bool = false
var lever: MeshInstance3D
var bolt: MeshInstance3D
var bolt_rest: float
var room: Node3D
var materials: Dictionary[String,ShaderMaterial] = {}
var angle: float = 0.
var wanted: float = 0.
var opening: bool = false
var swing_time: float = -1.
var pressed: float = 0.
var blocked: bool = false
var yaw: float
var pitch: float
var exterior: bool = false
var distance: float = 9.6
var orbit: Vector2 = Vector2(2.51,.43)
var review: bool = false
var elapsed: float = 0.
var mouse_start: Vector2
var drag: bool = false

func _ready() -> void:
	# The diary client reads its one-use launcher environment before clearing it.
	get_tree().auto_accept_quit = false
	Engine.max_fps = 60
	get_viewport().msaa_3d = Viewport.MSAA_4X
	room = MODEL.instantiate() as Node3D
	add_child(room)
	for obj: MeshInstance3D in room.find_children("*","MeshInstance3D",true,false):
		for i: int in obj.mesh.get_surface_count():
			var key: String = obj.mesh.surface_get_material(i).resource_name
			if not materials.has(key):
				materials[key] = finish(key)
			obj.set_surface_override_material(i,materials[key])
	add_child(extension)
	extension.install(materials)
	carpet.build(materials["Floor"])
	add_child(carpet)
	place_plushies()
	sash = room.get_node("MovingSash") as MeshInstance3D
	curtains = room.get_node("Curtains") as MeshInstance3D
	half_fold = curtains.find_blend_shape_by_name("Halfway")
	full_fold = curtains.find_blend_shape_by_name("Drawn")
	curtains.extra_cull_margin = .13
	bed.position = BED_CENTER
	bed.name = "Bed"
	add_child(bed)
	box(bed,Vector3(0.,.271,0.),Vector3(1.49,.542,2.14))
	# Give walking avatars clearance around the overhanging foot and sides.
	box(bed,Vector3(0.,.369,.365),Vector3(2.*Linen.SIDE_EXTENT,.60,1.69))
	bed.stance_offset = Linen.SIDE_EXTENT+RADIUS+.024
	box(bed,Vector3(0.,.672,-1.059),Vector3(1.50,.772,.158))
	sofa.name = "Sofa"
	sofa.position = SOFA_CENTER
	sofa.rotation.y = PI
	add_child(sofa)
	box(sofa,Vector3(0.,.224,.006),Vector3(1.35*Sofa.WIDTH_SCALE,.448,.814))
	box(sofa,Vector3(0.,.649,-.25),Vector3(1.307*Sofa.WIDTH_SCALE,.402,.321))
	for side: float in [-1.,1.]:
		box(sofa,Vector3(side*.604*Sofa.WIDTH_SCALE,.536,.052),Vector3(.146*Sofa.WIDTH_SCALE,.19,.627))
	corner.name = "GamingCorner"
	corner.position = DESK_CENTER
	add_child(corner)
	computer.name = "Computer"
	computer.position = DESK_CENTER
	add_child(computer)
	box(computer,Vector3(.526,.981,.053),Vector3(.252,.462,.428))
	box(computer,Vector3(-.134,.819,.154),Vector3(.259,.133,.186))
	box(computer,Vector3(-.089,.774,-.151),Vector3(.327,.047,.116))
	computer.keyboard_hit = computer.get_child(-1) as CollisionShape3D
	box(computer,Vector3(-.413,.772,-.154),Vector3(.213,.044,.232))
	computer.mouse_hit = computer.get_child(-1) as CollisionShape3D
	for i: int in range(-3,4):
		var theta: float = float(i)*.96/7.
		var point: Vector3 = Computer.CURVE+Vector3(sin(theta)*.917,-.008,cos(theta)*.917)
		box(computer,point,Vector3(.129,.40,.048))
		(computer.get_child(-1) as CollisionShape3D).rotation.y = theta
	corner.chair.floor_mat = materials["Floor"]
	corner.chair.shadows()
	comfort.name = "ClimateAndLights"
	add_child(comfort)
	box(comfort.cord,Comfort.Cord.CENTER,Vector3(.154,1.59,.185))
	box(comfort.plate,Vector3.ZERO,Vector3(.155,.213,.039))
	box(comfort.unit,Vector3.ZERO,Vector3(1.01,.302,.249))
	for obj: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		for i: int in obj.mesh.get_surface_count():
			var mat: ShaderMaterial = obj.get_surface_override_material(i) as ShaderMaterial
			if mat and mat not in daylight_materials:
				daylight_materials.append(mat)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f3efe7")
	eye.environment = env
	eye.near = .018
	eye.far = 45.
	add_child(eye)
	eye.current = true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hour="):
			clock_override = fposmod(float(arg.trim_prefix("--hour=")),24.)
	apply_clock_lighting()
	var walls: StaticBody3D = StaticBody3D.new()
	walls.name = "ShellCollision"
	add_child(walls)
	box(walls,Vector3(-2.39,1.38,0.),Vector3(.18,2.76,5.2))
	setup_pocket(walls)
	dressing.name = "DressingRoom"
	add_child(dressing)
	dressing.install(eye)
	add_child(wardrobe)
	box(walls,Vector3(0.,2.852,0.),Vector3(5.04,.184,5.64))
	box(walls,Vector3(0.,1.38,2.69),Vector3(4.96,2.76,.18))
	box(walls,Vector3(-.944,1.38,-2.69),Vector3(3.072,2.76,.18))
	box(walls,Vector3(2.002,1.38,-2.69),Vector3(.956,2.76,.18))
	box(walls,Vector3(1.058,2.445,-2.69),Vector3(.932,.63,.18))
	box(walls,Vector3(0.,-.072,0.),Vector3(4.96,.144,5.56))
	for solid: AABB in extension.solids:
		box(walls,solid.get_center(),solid.size)
	pivot.name = "DoorHinge"
	pivot.sync_to_physics = false
	add_child(pivot)
	pivot.position = HINGE
	lever = room.get_node("Handles") as MeshInstance3D
	bolt = room.get_node("Latch") as MeshInstance3D
	var leaf: MeshInstance3D = room.get_node("Leaf") as MeshInstance3D
	for part: MeshInstance3D in [leaf,lever,bolt]:
		part.reparent(pivot)
	bolt_rest = bolt.position.x
	box(pivot,Vector3(-WIDTH*.5,1.069,-.030),Vector3(WIDTH,2.114,.05))
	box(pivot,Vector3(-.794,1.005,-.03),Vector3(.15,.054,.168))
	viewer.name = "Viewer"
	add_child(viewer)
	var collider: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.height = 1.74
	capsule.radius = RADIUS
	collider.shape = capsule
	collider.position.y = .87
	viewer.add_child(collider)
	reset_view()
	sofa_review = "--sofa-film" in OS.get_cmdline_user_args()
	review = sofa_review or "--room-film" in OS.get_cmdline_user_args()
	add_child(controls)
	add_child(diary)
	diary.closed.connect(close_diary)
	controls.command.connect(command)
	controls.requested.connect(ask_liya)
	controls.adjusted.connect(adjust)
	controls.visible = not review
	var sofa_preview: bool = "--sofa-liya" in OS.get_cmdline_user_args()
	if (sofa_preview or "--wardrobe" in OS.get_cmdline_user_args()) and not review:
		var bottoms_preview: int = -1
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--outfit="):
				wardrobe.wear(arg.trim_prefix("--outfit="))
			elif arg.begins_with("--bottoms=") and arg.trim_prefix("--bottoms=").is_valid_int():
				bottoms_preview = arg.trim_prefix("--bottoms=").to_int()
		show_furniture("wardrobe")
		if sofa_preview and wardrobe.active:
			show_furniture("sofa_liya")
			if "--sofa-read" in OS.get_cmdline_user_args():
				command("read_sofa")
		if "--rack" in OS.get_cmdline_user_args() and mode=="wardrobe":
			command("rack")
		elif "--shoe-shelves" in OS.get_cmdline_user_args() and mode=="wardrobe":
			command("shoes")
		elif mode=="wardrobe" and bottoms_preview>=0 and bottoms_preview<Controls.Shorts.TITLES.size():
			wardrobe.tee.bottoms.selected = bottoms_preview
			wardrobe.wear(wardrobe.choice if Wardrobe.with_shorts(wardrobe.choice) else "Original")
			command("shorts")
	elif "--liya-chair" in OS.get_cmdline_user_args() and not review:
		seat_liya = true
		corner.chair.position = Vector3(-.46,0.,-1.56)
		corner.chair.shadows()
		show_furniture("chair")
		if sitter and "--reclined" in OS.get_cmdline_user_args():
			sitter.choose("relaxed")
			adjust("tilt",1.)
			angle_view = Vector2(-1.38,.263)
	elif "--chair-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("chair")
	elif "--desk-preview" in OS.get_cmdline_user_args() and not review:
		pc_seated = true
		show_furniture("desk")
		if pc_user:
			command("pc_demo")
	elif "--drawer-preview" in OS.get_cmdline_user_args() and not review:
		preview_drawer()
	elif "--diary-preview" in OS.get_cmdline_user_args() and not review:
		preview_drawer()
		open_diary(false)
	elif "--writing" in OS.get_cmdline_user_args() and not review:
		show_furniture("writing")
	if "--door-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("walk")
		viewer.position = Vector3(.14,0.,.19)
		yaw = -.96
		pitch = -.156
		eye.fov = 55.
		update_view()
	if "--lights-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("walk")
		wardrobe.wear("Original")
		viewer.position = Vector3(.40,0.,1.45)
		yaw = 1.07
		pitch = -.175
		eye.fov = 71.
		controls.room_status("Click the beaded cord beside the left curtain")
		status_seconds = 7.
		update_view()
	if "--dressing-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("walk")
		pocket_open = true
		advance_pocket(1.2)
		viewer.position = Vector3(1.32,0.,-1.245)
		yaw = -PI*.5
		pitch = -.13
		eye.fov = 69.
		update_view()
	if "--liya-walk" in OS.get_cmdline_user_args() and not review:
		show_furniture("liya_walk")
	if "--hall-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("walk")
		viewer.position = Vector3(1.058,0.,-3.24)
		yaw = 0.
		pitch = -.115
		eye.fov = 71.
		controls.room_status("Ask LIYA to open the bedroom door or walk to the living room.")
		status_seconds = 12.
		update_view()
	if "--window-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("walk")
		viewer.position = Vector3(.78,0.,-7.56)
		yaw = 0.
		pitch = -.044
		eye.fov = 60.
		update_view()
		if "--from-dawn" in OS.get_cmdline_user_args() and clock_override<0.:
			preview_daylight()
	if "--bed-preview" in OS.get_cmdline_user_args() and not review:
		wardrobe.wear("Original")
		show_furniture("bed")
		command("rest_left")
		command("sleep")
	if "--rug-preview" in OS.get_cmdline_user_args() and not review:
		show_furniture("walk")
		viewer.position = Vector3(1.31,0.,-1.05)
		yaw = 2.344
		pitch = -.556
		eye.fov = 67.
		update_view()
	refresh_controls()
	DisplayServer.window_set_title("LIYA  /  Home")
	print("Bedroom ready | dressing room, hallway and living room connected")

func place_plushies() -> void:
	var pair: StaticBody3D = StaticBody3D.new()
	pair.name = "FloorPlushies"
	add_child(pair)
	var collection: Node3D = PLUSHIES.instantiate() as Node3D
	pair.add_child(collection)
	var cloth: ShaderMaterial = ShaderMaterial.new()
	cloth.shader = preload("res://floor_friends.gdshader")
	cloth.set_shader_parameter("fleece",preload("res://surfaces/rough_linen_diff_1k.jpg"))
	cloth.set_shader_parameter("nap",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
	for toy: MeshInstance3D in collection.find_children("*","MeshInstance3D",true,false):
		var rabbit: bool = toy.name=="Bunny"
		toy.position = BUNNY if rabbit else STAR
		toy.rotation.y = PI-.22 if rabbit else PI+.15
		toy.set_surface_override_material(0,cloth)
	box(pair,BUNNY+Vector3(0.,.201,-.026),Vector3(.372,.402,.295))
	box(pair,STAR+Vector3.UP*.129,Vector3(.31,.258,.16))
	materials["Floor"].set_shader_parameter("plush_centers",Vector4(BUNNY.x,BUNNY.z,STAR.x,STAR.z))

func open_diary(pen: bool) -> void:
	release_fabric()
	diary_from_writer = mode=="writing"
	restore_controls = controls.visible
	controls.hide()
	mode = "diary"
	diary.open(pen)

func close_diary() -> void:
	mode = "writing" if diary_from_writer else "walk"
	controls.visible = restore_controls
	drag = false
	# The released Close button must not also pick a drawer in the world.
	refresh_controls()

func stationery_hit(screen: Vector2) -> String:
	var ray: Vector3 = eye.project_ray_normal(screen)
	for id: String in ["Diary","Pen"]:
		var mesh: MeshInstance3D = corner.stationery.get_node(id) as MeshInstance3D
		if not mesh.visible:
			continue
		var bounds: AABB = mesh.get_aabb().grow(.004)
		if bounds.intersects_ray(mesh.to_local(eye.global_position),ray)!=null:
			return id
	return ""

func preview_drawer() -> void:
	viewer.position = DESK_CENTER+Vector3(.554,0.,-.884)
	var aim: Vector3 = DESK_CENTER+Vector3(.531,.588,-.426)
	var direction: Vector3 = (aim-viewer.position-Vector3.UP*1.51).normalized()
	yaw = atan2(-direction.x,-direction.z)
	pitch = asin(direction.y)
	eye.fov = 17.
	corner.targets[0] = true
	update_view()

func finish(key: String) -> ShaderMaterial:
	var id: int = SURFACES.find(key)
	assert(id>=0,key)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if key=="Voile":
		mat.shader = preload("res://curtain.gdshader")
		mat.set_shader_parameter("textile",preload("res://surfaces/rough_linen_diff_1k.jpg"))
		mat.set_shader_parameter("weave",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
		mat.set_shader_parameter("roughness_map",preload("res://surfaces/rough_linen_rough_1k.jpg"))
		mat.set_shader_parameter("embroidery",preload("res://surfaces/blossom_trim.svg"))
		return mat
	mat.shader = INTERIOR if id>=9 else FINISH
	mat.set_shader_parameter("finish",id)
	if id>=9:
		if key=="Art":
			mat.set_shader_parameter("picture",preload("res://surfaces/wall_prints.png"))
		elif key=="View":
			mat.set_shader_parameter("picture",preload("res://surfaces/spring_view.png"))
		return mat
	mat.set_shader_parameter("desk_center",Vector2(DESK_CENTER.x,DESK_CENTER.z))
	mat.set_shader_parameter("bed_center",Vector2(BED_CENTER.x,BED_CENTER.z))
	mat.set_shader_parameter("sofa_center",Vector2(SOFA_CENTER.x,SOFA_CENTER.z))
	if id<4:
		var base: String = "plastered_wall_02" if id==0 else "wood_floor" if id==1 else "oak_veneer_01"
		var size: String = "1k" if id==1 else "2k"
		for pair: Array in [["pigment","diff"],["relief","nor_gl"],["grain","rough"]]:
			var path: String = "res://surfaces/%s_%s_%s.jpg"%[base,pair[1],size]
			mat.set_shader_parameter(pair[0],load(path))
	return mat

func box(parent: PhysicsBody3D, center: Vector3, size: Vector3, tilt: float = 0.) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var body: CollisionShape3D = CollisionShape3D.new()
	body.shape = shape
	body.position = center
	body.rotation.z = tilt
	parent.add_child(body)

func reset_view() -> void:
	mode = "walk"
	sofa.stand(true)
	exterior = false
	viewer.position = START
	clear_walker()
	viewer.velocity = Vector3.ZERO
	yaw = START_YAW
	pitch = START_PITCH
	eye.fov = START_FOV
	release_fabric()
	update_view()

func update_view() -> void:
	if mode=="diary":
		return
	var approaching: bool = wardrobe.roam.destination in ["chair","desk","writing"] and viewer.position.distance_to(chair_stance())<.77
	if transfer.busy() or (approaching and lens.mode==WalkCamera.View.AUTO):
		eye.position = Vector3(-.56,1.27,-.15)
		eye.look_at(corner.chair.global_position+Vector3(-.36,.879,.0))
		eye.fov = 58.
		return
	if wardrobe.reach.active() and lens.mode==WalkCamera.View.AUTO:
		if wardrobe.reach.action=="window":
			var follow: float = wardrobe.reach.fraction
			# See the working hand from over the bed, clear of her hair.
			eye.position = Vector3(-1.59+follow*.81,1.76+follow*.47,-1.22-follow*.11)
			eye.look_at(Vector3(-2.13,1.37,.21-follow*.97))
		else:
			eye.position = Vector3(-.969,1.52,-1.71)
			eye.look_at(Vector3(.124,1.31,-2.32))
		eye.fov = 50.
		return
	if camera_available() and (wardrobe.roam.active or lens.mode!=WalkCamera.View.AUTO):
		if wardrobe.roam.active:
			var remain: float = viewer.position.distance_to(sofa.position+Vector3(0.,0.,-.655))
			lens.seat_blend = 1.-smoothstep(.44,1.56,remain) if wardrobe.roam.to_sofa else 0.
		lens.frame(eye,dressing.reflected_eye,wardrobe.actor,viewer,wardrobe.yaw,get_physics_process_delta_time())
		if wardrobe.pull.planted and lens.mode in [WalkCamera.View.AUTO,WalkCamera.View.HANDS]:
			frame_pull()
		elif wardrobe.hinge.active and lens.mode in [WalkCamera.View.AUTO,WalkCamera.View.HANDS]:
			frame_hinge()
		return
	lens.restore(eye,dressing.reflected_eye)
	if follow_draw and wardrobe.draw.moving and mode=="walk" and not exterior:
		var draw: Wardrobe.Draw = wardrobe.draw
		var time: float = draw.elapsed-draw.approach
		var close: float = smoothstep(-minf(1.05,draw.approach),.79,time)*(1.-smoothstep(draw.duration+1.21,draw.duration+2.13,time))
		var destination: Vector3 = Vector3(-1.55,1.46,2.38)
		var wide: Vector3 = viewer.position+Vector3.UP*1.51
		var start: float = 1.-smoothstep(-2.24,-.37,time)
		eye.position = wide.lerp(Vector3(.57,1.49,1.38),start).lerp(destination,close)
		var focus: Vector3 = wide+Vector3.FORWARD.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)*1.78
		focus = focus.lerp(Vector3(-1.13,1.,.85),start)
		eye.look_at(focus.lerp(Vector3(-1.934,1.38+.17*(draw.hand_y-1.3),1.435),close))
		eye.fov = lerpf(70.,51.,close)
		return
	if mode!="walk":
		furniture_view()
	elif exterior:
		var offset: Vector3 = Vector3(sin(orbit.x)*cos(orbit.y),sin(orbit.y),cos(orbit.x)*cos(orbit.y))
		var focus: Vector3 = Vector3(1.64,1.42,-3.67)
		eye.position = focus+offset*(distance+8.)
		eye.look_at(focus)
	else:
		eye.position = viewer.position+Vector3.UP*1.51
		# Give the lens clearance from billowing folds in the narrow bedside passage.
		var clearance: float = 1.-smoothstep(1.47,1.71,absf(eye.position.z-.12))
		eye.position.x = maxf(eye.position.x,-2.10+.086*clearance)
		eye.rotation = Vector3(pitch,yaw,0.)

func frame_pull() -> void:
	# Stay on the same side of the wall. The detail view looks along
	# the stile so the wrist never hides the brass lip behind the body.
	var pull: Wardrobe.PocketPull = wardrobe.pull
	var close: bool = lens.mode==WalkCamera.View.HANDS
	var amount: float = smoothstep(.0,.52,pull.elapsed)*(1.-smoothstep(2.10,Wardrobe.PocketPull.END,pull.elapsed))
	if close:
		amount = 1.
	var distance_x: float = lerpf(.32,.56,pull.slide)
	var offset: Vector3 = Vector3(pull.side*distance_x,1.34 if close else 1.46,-1.905 if pull.side>0. else -2.11)
	var at: Vector3 = offset+Vector3.RIGHT*pocket_closed.x
	var target: Vector3 = pull.handle().lerp(wardrobe.position+Vector3.UP*1.23,.18 if close else .51)
	var view: Transform3D = Transform3D(Basis.IDENTITY,at).looking_at(target)
	eye.global_transform = eye.global_transform.interpolate_with(view,amount)
	eye.fov = lerpf(eye.fov,50. if close else 84.,amount)

func frame_hinge() -> void:
	var hand: Wardrobe.HingeReach = wardrobe.hinge
	var close: bool = lens.mode==WalkCamera.View.HANDS
	var blend: float = smoothstep(0.,.55,hand.elapsed)*(1.-smoothstep(.03,.64,hand.release_time))
	var at: Vector3 = Vector3(-.33,1.37,-3.95) if hand.outside else Vector3(1.39,1.36,-.99)
	var focus: Vector3 = hand.target.lerp(wardrobe.position+Vector3.UP*.92,.54)
	if not hand.outside and not close:
		# Stay on the latch side as the leaf sweeps across the bedroom.
		at.x = lerpf(at.x,.53,smoothstep(.67,1.41,hand.elapsed+hand.release_time))
		if blend>.999:
			lens.bearing = -.36
			lens.bearing_rate = 0.
	if close:
		at = Vector3(.31,1.24,-3.30) if hand.outside else Vector3(1.11,1.29,-1.84)
		focus = hand.target
	var shot: Transform3D = Transform3D(Basis.IDENTITY,at).looking_at(focus)
	eye.global_transform = eye.global_transform.interpolate_with(shot,blend)
	eye.fov = lerpf(eye.fov,40. if close else 68.,blend)

func system_hour() -> float:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	return float(now.hour)+float(now.minute)/60.+float(now.second)/3600.

func preview_daylight() -> void:
	# Begin at the most recent dawn, even when launched just after midnight.
	const DAWN: float = 4.75
	var hours: float = fposmod(system_hour()-DAWN,24.)
	var seconds: float = maxf(1.,hours*2.)
	set_clock_hour(DAWN)
	var preview: Tween = create_tween()
	preview.tween_method(set_clock_hour,DAWN,DAWN+hours+seconds/3600.,seconds)
	preview.tween_callback(clear_clock_override)

func set_clock_hour(hour: float) -> void:
	clock_override = fposmod(hour,24.)
	apply_clock_lighting()

func clear_clock_override() -> void:
	clock_override = -1.
	apply_clock_lighting()

func toggle_roof_lights() -> void:
	roof_lights_mode = (roof_lights_mode+1)%3
	apply_clock_lighting()
	light_status()

func light_status() -> void:
	var state: String = ["Auto","On","Off"][roof_lights_mode]
	controls.room_status("Ceiling lights   ·   "+state+"     |     L   Change mode")
	status_seconds = 2.35

func wall_control(hit: Dictionary) -> bool:
	var body: Object = hit.get("collider")
	if body!=comfort.unit and body!=comfort.plate:
		return false
	var contact: Vector3 = hit.position
	if body==comfort.plate and not controls.buttons["wardrobe"].disabled:
		request_visit("light" if contact.y>=Comfort.PANEL.y else "air")
		return true
	if body==comfort.plate and contact.y>=Comfort.PANEL.y:
		# A rocker always changes the light, even when Auto was already on.
		roof_lights_mode = 2 if comfort.powered else 1
		apply_clock_lighting()
		light_status()
	else:
		comfort.toggle_air()
		controls.room_status("Air conditioner   ·   "+("Cooling   23 °C" if comfort.running else "Off"))
		status_seconds = 2.35
	return true

func apply_clock_lighting() -> void:
	clock_hour = clock_override if clock_override>=0. else system_hour()
	var a: Array = DAY_KEYS[0]
	var b: Array = DAY_KEYS[DAY_KEYS.size()-1]
	for i: int in DAY_KEYS.size()-1:
		if clock_hour<=float(DAY_KEYS[i+1][0]):
			a = DAY_KEYS[i]
			b = DAY_KEYS[i+1]
			break
	var span: float = maxf(float(b[0])-float(a[0]),.001)
	var u: float = clampf((clock_hour-float(a[0]))/span,0.,1.)
	var f: float = u*u*(3.-2.*u)
	var sky_day: float = lerpf(float(a[1]),float(b[1]),f)
	var dawn_mix: float = lerpf(float(a[2]),float(b[2]),f)
	var sunset_mix: float = lerpf(float(a[3]),float(b[3]),f)
	var sun_power: float = lerpf(float(a[4]),float(b[4]),f)
	var roof_auto: float = lerpf(float(a[5]),float(b[5]),f)
	var slope_y: float = lerpf(float(a[6]),float(b[6]),f)
	var slope_z: float = lerpf(float(a[7]),float(b[7]),f)
	# A local spring day for the painted coastline. Follow one continuous
	# night through midnight. The beam and its reflection use the same arc.
	var sun: float = (clock_hour-5.52)*PI/13.26
	var moon: float = minf(fposmod(clock_hour-19.15,24.),10.48)*PI/10.48
	var height: float = maxf(0.,sin(sun))
	var daytime: float = smoothstep(.0,.22,height)
	var solar: Vector2 = Vector2(.5-.254*cos(sun),.559-.694*sin(sun))
	var lunar: Vector2 = Vector2(.5-.251*cos(moon),.562-.237*sin(moon))
	var moonlight: float = smoothstep(0.,.34,sin(moon))*(1.-smoothstep(.03,.33,sky_day))
	sun_power *= daytime+.42*moonlight
	slope_y = lerpf(.15+.55*maxf(0.,sin(moon)),.055+height*(.87+.18*slope_y),daytime)
	slope_z = lerpf(.61*cos(moon),.607*cos(sun)+.20*slope_z,daytime)
	var room_ambient: Vector3 = Vector3(
		lerpf(float(a[8]),float(b[8]),f),
		lerpf(float(a[9]),float(b[9]),f),
		lerpf(float(a[10]),float(b[10]),f))
	var sun_color: Vector3 = Vector3(
		lerpf(float(a[11]),float(b[11]),f),
		lerpf(float(a[12]),float(b[12]),f),
		lerpf(float(a[13]),float(b[13]),f))
	var window_glow: Vector3 = Vector3(
		lerpf(float(a[14]),float(b[14]),f),
		lerpf(float(a[15]),float(b[15]),f),
		lerpf(float(a[16]),float(b[16]),f))
	var bg: Color = Color(
		lerpf(float(a[17]),float(b[17]),f),
		lerpf(float(a[18]),float(b[18]),f),
		lerpf(float(a[19]),float(b[19]),f))
	roof_auto *= 1.-smoothstep(.74,.99,sky_day)
	roof_lamp_level = roof_auto if roof_lights_mode==0 else (1. if roof_lights_mode==1 else 0.)
	comfort.powered = roof_lamp_level>.32
	if eye.environment:
		eye.environment.background_color = bg
	var ray: Vector3 = Vector3(-1.,slope_y,slope_z)
	for mat: ShaderMaterial in daylight_materials:
		mat.set_shader_parameter("day_hour",clock_hour)
		mat.set_shader_parameter("sky_day",sky_day)
		mat.set_shader_parameter("dawn_mix",dawn_mix)
		mat.set_shader_parameter("sunset_mix",sunset_mix)
		mat.set_shader_parameter("sun_power",sun_power)
		mat.set_shader_parameter("roof_lamp",roof_lamp_level)
		mat.set_shader_parameter("sun_ray",ray)
		mat.set_shader_parameter("sun_color",sun_color)
		mat.set_shader_parameter("room_ambient",room_ambient)
		mat.set_shader_parameter("window_glow",window_glow)
	for pane: ShaderMaterial in [materials["View"],extension.hall_view,extension.living_view]:
		pane.set_shader_parameter("solar",solar)
		pane.set_shader_parameter("lunar",lunar)
		pane.set_shader_parameter("moonlight",moonlight)
	window_tint()

func window_tint() -> void:
	if not wardrobe.draw.at_window and not wardrobe.lounge.active and not wardrobe.roam.active:
		return
	var ambient: Vector3 = materials["Floor"].get_shader_parameter("room_ambient")
	var daylight: float = materials["Floor"].get_shader_parameter("sky_day")
	ambient *= 1.-.192*daylight*smoothstep(.0,1.,gathering)
	var light: Vector3 = ambient+Vector3(.58,.483,.365)*roof_lamp_level
	wardrobe.draw.tint(light.min(Vector3.ONE))

func advance_clock(dt: float) -> void:
	if clock_override>=0.:
		return
	clock_tick += dt
	if clock_tick>=.5:
		clock_tick = 0.
		apply_clock_lighting()

func ask_for_curtains(covered: float) -> void:
	requested_cover = clampf(covered,0.,1.)
	if wardrobe.draw.moving:
		return
	if is_equal_approx(requested_cover,smoothstep(0.,1.,gathering)):
		curtain_goal = requested_cover
		return
	show_furniture("curtain")

func start_draw() -> void:
	var previous: float = smoothstep(0.,1.,gathering)
	curtain_goal = requested_cover
	curtains_closed = curtain_goal>=.5
	if wardrobe.active:
		wardrobe.pull_curtain(comfort.cord,previous,curtain_goal)
		window_tint()
		materials["Floor"].set_shader_parameter("chair_taken",true)
		viewer.position = Vector3(.12,0.,1.471)
		clear_walker()
		yaw = atan2(viewer.position.x+1.77,viewer.position.z-.93)
		pitch = -.209
		eye.fov = 70.
		follow_draw = true
	else:
		controls.room_status("Curtains   ·   LIYA's character model is unavailable")
		status_seconds = 3.

func advance_window(dt: float) -> void:
	var goal: float = 1. if window_open else 0.
	# Invert the track easing for an exact slider position. Keep the hand,
	# the moving brass ring and both shape keys on the same animation clock.
	var cover: float = .5-sin(asin(1.-2.*curtain_goal)/3.)
	var guided: bool = wardrobe.draw.at_window
	if wardrobe.reach.action!="window" and not wardrobe.draw.moving and travel==goal and is_equal_approx(gathering,cover) and is_zero_approx(hem_lag):
		return
	if wardrobe.reach.action=="window":
		var fraction: float = wardrobe.reach.fraction
		travel = .5-sin(asin(clampf(1.-2.*fraction,-1.,1.))/3.)
		if fraction==0. or fraction==1.:
			travel = fraction
	else:
		travel = move_toward(travel,goal,dt/1.24)
	var last: float = smoothstep(0.,1.,gathering)
	if guided:
		gathering = .5-sin(asin(clampf(1.-2.*wardrobe.draw.drawn,-1.,1.))/3.)
	else:
		gathering = move_toward(gathering,cover,dt/1.63)
	if gathering<.00001:
		gathering = 0.
	elif gathering>.99999:
		gathering = 1.
	var t: float = smoothstep(0.,1.,travel)
	var drawn: float = smoothstep(0.,1.,gathering)
	if not guided:
		comfort.cord.pose(drawn)
	else:
		window_tint()
	# The bottom follows the heading with damped lag. Limit its travel near the centre seam.
	var lag_goal: float = clampf(.12*(drawn-last)/maxf(.001,dt),-.094,.094)
	hem_lag = lerpf(hem_lag,lag_goal,1.-exp(-dt*12.))
	hem_lag = clampf(hem_lag,-.54*(1.-drawn),.54*drawn)
	materials["Voile"].set_shader_parameter("hem_lag",hem_lag)
	sash.position.z = -1.006*t
	# Interpolate neighbouring baked poses, keeping the rings on the rod.
	curtains.set_blend_shape_value(half_fold,1.-absf(2.*drawn-1.))
	curtains.set_blend_shape_value(full_fold,maxf(0.,2.*drawn-1.))
	for mat: ShaderMaterial in daylight_materials:
		mat.set_shader_parameter("slide_fraction",t)
		mat.set_shader_parameter("drawn",drawn)

func touch_window(screen: Vector2, hit: Vector3) -> void:
	var ray: Vector3 = eye.project_ray_normal(screen)
	if ray.x>=-.001:
		return
	var p: Vector3 = eye.position+ray*((-2.161-eye.position.x)/ray.x)
	# Match the flared outline baked in bedroom.py, including the two overlapping edges.
	var v: float = clampf((2.47-p.y)/2.438,0.,1.)
	var outer: float = 1.385+.023*v*v
	var width: float = .48+.24*pow(v,1.65)+.021*signf(p.z-.12)*sin(PI*v)
	var edge: float = outer-lerpf(width,1.403,smoothstep(0.,1.,gathering))
	edge += hem_lag*smoothstep(.038,.98,v)*(.82+.18*sin(7.+3.*v))
	if p.y>=.02 and p.y<=2.48 and absf(p.z-.12)<=outer and absf(p.z-.12)>=edge:
		if wardrobe.draw.at_window:
			ask_for_curtains(0. if curtains_closed else 1.)
		else:
			curtains_closed = not curtains_closed
			curtain_goal = 1. if curtains_closed else 0.
			requested_cover = curtain_goal
	elif absf(hit.z-.12)<1.045 and absf(hit.y-1.60)<.68:
		if wardrobe.active or (writer and writer.visible) or corner.chair.occupied:
			request_visit("window")
		else:
			window_open = not window_open

func setup_pocket(walls: StaticBody3D) -> void:
	# The side wall ends at the split jamb and resumes on the far side of the opening.
	var left: float = -1.30-POCKET_HALF
	var right: float = -1.30+POCKET_HALF
	box(walls,Vector3(2.39,1.38,(left-2.60)*.5),Vector3(.18,2.76,2.60+left))
	box(walls,Vector3(2.39,1.38,(right+2.60)*.5),Vector3(.18,2.76,2.60-right))
	box(walls,Vector3(2.39,2.36,-1.30),Vector3(.18,.8,2.*POCKET_HALF))
	var leaf: MeshInstance3D = room.get_node("PocketLeaf") as MeshInstance3D
	pocket_closed = leaf.position
	pocket.name = "PocketDoor"
	pocket.sync_to_physics = false
	add_child(pocket)
	pocket.position = pocket_closed
	leaf.reparent(pocket)
	pocket_shape = BoxShape3D.new()
	pocket_shape.size = leaf.get_aabb().size
	var hit: CollisionShape3D = CollisionShape3D.new()
	hit.shape = pocket_shape
	pocket.add_child(hit)
	wardrobe.pull.dragged.connect(move_pocket)

func request_pocket() -> void:
	if wardrobe.hinge.active:
		return
	if not wardrobe.roam.active:
		if not wardrobe.pull.active:
			pocket_held = false
			pocket_open = not pocket_open
		return
	if wardrobe.pull.active or wardrobe.jump.active() or wardrobe.jump.pending:
		return
	wardrobe.roam.cancel()
	wardrobe.pull.begin(wardrobe.actor,pocket_closed,viewer.position.x,pocket_progress,pocket_progress<1.)
	refresh_controls()

func advance_pocket(dt: float) -> void:
	if wardrobe.pull.active:
		wardrobe.pull.advance(dt)
		return
	if pocket_held:
		return
	var target: float = 1. if pocket_open else 0.
	if pocket_progress==target:
		return
	move_pocket(move_toward(pocket_progress,target,dt/1.16))

func move_pocket(next: float) -> void:
	if wardrobe.pull.active:
		pocket_open = wardrobe.pull.opening
	var travel_z: float = POCKET_TRAVEL*smoothstep(0.,1.,next)
	var center: Vector3 = pocket_closed+Vector3.FORWARD*travel_z
	# Only closing puts the leading edge into newly occupied space.
	if not pocket_open:
		var offset: Vector3 = (viewer.position-center).abs()-pocket_shape.size*.5
		var near: bool = Vector2(maxf(0.,offset.x),maxf(0.,offset.z)).length()<RADIUS+.004
		if near or corner.chair.touches(pocket_shape,Transform3D(Basis.IDENTITY,center)):
			if wardrobe.pull.active:
				wardrobe.pull.release_at(pocket_progress)
				pocket_held = true
				controls.room_status("The sliding door is blocked.")
				status_seconds = 3.
			return
	# A hand-driven leaf stays where it was released on a mode switch.
	pocket_held = wardrobe.pull.active and next>0. and next<1.
	pocket_progress = next
	pocket.position = center
	if next==1.:
		pocket_opened_frame = Engine.get_physics_frames()
	dressing.door_visible = next>0.
	materials["Floor"].set_shader_parameter("pocket_travel",travel_z)

func points_at_pocket(screen: Vector2, hit: Dictionary) -> bool:
	if hit.get("collider")==pocket:
		return true
	# The empty doorway remains clickable from both rooms without a blocking body.
	var ray: Vector3 = eye.project_ray_normal(screen)
	if pocket_progress==0. or absf(ray.x)<.001:
		return false
	var t: float = (pocket_closed.x-eye.position.x)/ray.x
	if t<=0. or (hit.has("position") and t>eye.position.distance_to(hit.position)):
		return false
	var on_plane: Vector3 = eye.position+t*ray
	return absf(on_plane.z+1.30)<POCKET_HALF and on_plane.y>0. and on_plane.y<1.96

func request_main_door() -> void:
	if wardrobe.hinge.active:
		return
	if not opening and (wardrobe.roam.active or (mode=="walk" and not controls.buttons["wardrobe"].disabled)):
		request_visit("open_door")
	else:
		toggle_door()

func toggle_door() -> void:
	swing_time = -1.
	opening = not opening
	wanted = STOP if opening else 0.

func obstructed(test: float) -> bool:
	var local: Vector3 = (viewer.position-HINGE).rotated(Vector3.UP,-test)
	var slab: Vector2 = Vector2(local.x,local.z)-Vector2(clampf(local.x,-WIDTH,0.),clampf(local.z,-.055,-.005))
	var knob: Vector2 = Vector2(local.x,local.z)-Vector2(clampf(local.x,-.869,-.719),clampf(local.z,-.114,.054))
	if minf(slab.length(),knob.length())<RADIUS+.008:
		return true
	var door_pose: Transform3D = Transform3D(Basis(Vector3.UP,test),HINGE)
	for part: CollisionShape3D in pivot.find_children("*","CollisionShape3D",false,false):
		if corner.chair.touches(part.shape,door_pose*part.transform):
			return true
	return false

func advance_door(dt: float) -> void:
	advance_pocket(dt)
	var hand: Wardrobe.HingeReach = wardrobe.hinge
	if hand.active:
		hand.advance(dt)
		if hand.caught and hand.pressure>=1. and not opening and not hand.released:
			opening = true
			wanted = STOP
			swing_time = 0.
		# Let go while the lever is still comfortably within the arm span.
		if angle>=(hand.PUSH_ARC if hand.outside else hand.PULL_ARC) or (angle>0. and hand.error>.005):
			hand.release(dt)
	var moving: bool = angle!=wanted
	var gliding: bool = swing_time>=0.
	pressed = hand.pressure if hand.active else move_toward(pressed,1. if moving and not gliding else 0.,dt*6.2)
	var amount: float = smoothstep(0.,1.,pressed)
	lever.rotation.z = -.36*amount
	bolt.position.x = bolt_rest+.013*amount
	blocked = false
	if moving and (pressed>=1. or gliding):
		var eased: float = .33+1.8*smoothstep(0.,.56,minf(angle,STOP-angle))
		var next: float = move_toward(angle,wanted,eased*dt)
		if gliding:
			next = hand.swing_angle(swing_time+dt,STOP)
		blocked = obstructed(next)
		if blocked and hand.active:
			hand.release()
		if not blocked:
			if gliding:
				swing_time = -1. if next>=STOP else swing_time+dt
			angle = next
			pivot.rotation.y = angle
			bed.light_from_door(angle)
			for mat: ShaderMaterial in materials.values():
				if mat.shader==FINISH:
					mat.set_shader_parameter("swing",angle)

func release_fabric() -> void:
	moving_chair = false
	grab_button = 0
	dragging_fabric = false
	sofa.pushing = false
	bed.release()
	refresh_controls()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		controls.stop_listening()
		diary.request_quit()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if controls.is_node_ready():
			controls.stop_listening()
		release_fabric()

func pick(screen: Vector2) -> Dictionary:
	var end: Vector3 = eye.position+eye.project_ray_normal(screen)*9.
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye.position,end,0xffffffff ^ DressingRoom.CLOTH_PICK)
	query.exclude = [viewer.get_rid()]
	if wardrobe.roam.active:
		query.exclude = [viewer.get_rid(),wardrobe.actor.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func chair_view() -> void:
	var rig: RollingChair = corner.chair
	if riding:
		eye.position = rig.back.to_global(Vector3(0.,.685,.225))
		eye.rotation = Vector3(clampf(rig.tilt-.26+chair_gaze.y,-1.42,1.42),rig.angle+PI+chair_gaze.x,0.)
		return
	var focus: Vector3 = rig.global_position+Vector3.UP*(.548+.54*rig.height-.078*rig.tilt)
	if rig.occupied:
		focus = rig.seat.to_global(Vector3(0.,.515-.045*rig.tilt,.118-.23*rig.tilt))
	var away: Vector3 = Vector3(sin(angle_view.x)*cos(angle_view.y),sin(angle_view.y),cos(angle_view.x)*cos(angle_view.y))
	var at: Vector3 = (focus+away*2.73).clamp(Vector3(-2.01,.31,-2.41),Vector3(2.12,2.6,2.405))
	if at.z>1.62 or at.x<-.06 and at.z<-.14:
		at.y = maxf(at.y,1.16)
	# Rise above the back when the walls shorten an orbit.
	at.y = maxf(at.y,lerpf(2.42,.31,smoothstep(.71,1.76,at.distance_to(focus))))
	eye.position = at
	eye.look_at(focus)

func clear_walker() -> void:
	# When switching back to Walk the chair might occupy the old camera position.
	var check: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.height = 1.70
	capsule.radius = RADIUS
	check.shape = capsule
	check.exclude = [viewer.get_rid()]
	check.collision_mask = 1
	for spot: Vector3 in [viewer.position,START,WINDOW_VIEW,Vector3(0.,0.,.733),Vector3(.8,0.,-1.53)]:
		check.transform = Transform3D(Basis.IDENTITY,spot+Vector3.UP*.87)
		if get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
			viewer.position = spot
			return

func chair_input(axes: Vector2) -> void:
	var rig: RollingChair = corner.chair
	rig.spin_input = float(Input.is_physical_key_pressed(KEY_Q))-float(Input.is_physical_key_pressed(KEY_E))
	if controls.request.has_focus():
		rig.spin_input = 0.
	var heading: float = rig.angle+PI if riding else angle_view.x
	rig.direction = Vector3(axes.x,0.,axes.y).rotated(Vector3.UP,heading)

func chair_settings() -> void:
	var rig: RollingChair = corner.chair
	var turn: float = wrapf(rig.want_angle,-PI,PI)
	controls.readout("turn",.5+.5*turn/PI,"%d°"%roundi(rad_to_deg(turn)))
	controls.readout("tilt",rig.want_tilt/rig.MAX_TILT,"%d°"%roundi(100.+rad_to_deg(rig.want_tilt)))
	controls.readout("lift",(rig.want_height-rig.LIFT_MIN)/rig.LIFT_RANGE,"%d cm"%roundi(51.+100.*rig.want_height))
	controls.readout("arms",(rig.want_arms-rig.ARM_MIN)/rig.ARM_RANGE,"%+d cm"%roundi(100.*rig.want_arms))
	controls.chair_state(riding,rig.blocked_time>0.)
	controls.seat_state(rig.occupied,sitter.style if sitter else "",sitter.mirror if sitter else false,
		sitter.hands if sitter else 0,rig.occupied and sitter.reclined)
	var lean: float = sitter.lean if sitter else .12
	var width: float = sitter.spread if sitter else .4
	controls.readout("posture",lean,"%d°"%roundi(29.*lean) if rig.occupied else "")
	controls.readout("stance",width,"%d%%"%roundi(100.*width) if rig.occupied else "")

func drag_chair(screen: Vector2) -> void:
	var ray: Vector3 = eye.project_ray_normal(screen)
	if ray.y>=-.01:
		return
	var point: Vector3 = eye.position+ray*((grabbed_height-eye.position.y)/ray.y)
	chair_target = (point+grabbed_offset)*Vector3(1.,0.,1.)

func writing_view(detail: bool) -> void:
	close_up = detail
	angle_view = Vector2(-1.02,.895) if detail else Vector2(2.094,.284)
	eye.fov = 39. if detail else 54.
	controls.buttons["hand_view"].text = "Wide view" if detail else "Hand view"

func camera_available() -> bool:
	return wardrobe.active and not exterior and (wardrobe.roam.active or wardrobe.lounge.active or (mode=="walk" and wardrobe.draw.at_window))

func choose_lens(index: int) -> void:
	if not camera_available():
		return
	lens.select(index,wardrobe.yaw)
	controls.views.select(lens.mode)
	if lens.mode==WalkCamera.View.AUTO:
		eye.fov = 48. if wardrobe.lounge.active else 70.
	update_view()

func start_roaming() -> void:
	stopping_for_bed = false
	if wardrobe.roam.active:
		if not wardrobe.reach.active() and not wardrobe.pull.active:
			wardrobe.roam.cancel()
			refresh_controls()
		return
	var from_mirror: bool = mode=="wardrobe" and next_visit.is_empty()
	if wardrobe.lounge.active and wardrobe.lounge.time>0.:
		wardrobe.lounge.sitting = false
		wardrobe.lounge.reading.wanted = false
		resume_walk = true
		refresh_controls()
		return
	var start: Vector3 = Wardrobe.CENTER
	var face: float = atan2(start.x-2.39,start.z+1.30)
	if wardrobe.active:
		start = wardrobe.position
		face = wardrobe.yaw
	if wardrobe.changing():
		wardrobe.end_change(true)
	if wardrobe.active:
		# Keep the same rig, clothing, planted feet and body orientation.
		# Re-entering wardrobe mode would reparent the avatar at the mirror.
		resume_walk = false
		wardrobe.pull.reset()
		if wardrobe.lounge.active:
			wardrobe.leave_lounge()
		wardrobe.draw.at_window = false
		follow_draw = false
		if rack_open:
			dressing.set_doors(false)
		rack_open = false
		makeup_open = false
		shoes_open = false
		lens.restore(eye,dressing.reflected_eye)
		lens.reset()
	else:
		show_furniture("wardrobe")
	if after_writing=="wardrobe":
		after_writing = "liya_walk"
		return
	if not wardrobe.active:
		return
	mode = "liya_walk"
	wardrobe.position = start
	wardrobe.swing = -1
	wardrobe.spin_time = -1.
	wardrobe.queued = false
	wardrobe.flourish = 0.
	wardrobe.jump.reset()
	wardrobe.roam.begin(start,face,wardrobe.tee.route)
	if from_mirror and absf(angle_difference(face,Wardrobe.FRONT))<.025:
		# Turn into the straight exit lane over the first few frames.
		wardrobe.roam.face_exit = true
	viewer.add_collision_exception_with(wardrobe.actor)
	viewer.velocity = Vector3.ZERO
	viewer.position = start
	wardrobe.draw.collect_finishes(wardrobe.actor,wardrobe.garment)
	wardrobe.lounge.from_wardrobe = true
	wardrobe.lounge.rig = wardrobe.actor.rig
	wardrobe.lounge.motion = wardrobe.actor.motion
	wardrobe.lounge.sofa = sofa
	wardrobe.lounge.time = 0.
	wardrobe.lounge.doorway = 0.
	materials["Floor"].set_shader_parameter("chair_taken",true)
	window_tint()
	wardrobe.advance(0.)
	lens.select(lens.mode,face)
	if not next_visit.is_empty():
		plan_visit()
	update_view()
	refresh_controls()

func leave_roaming() -> void:
	stopping_for_bed = false
	wardrobe.pull.reset()
	wardrobe.reset_drape()
	wardrobe.roam.active = false
	wardrobe.roam.cancel()
	wardrobe.tee.route.clear()
	viewer.remove_collision_exception_with(wardrobe.actor)
	viewer.velocity = Vector3.ZERO
	wardrobe.draw.tint(Vector3.ONE)
	materials["Floor"].set_shader_parameter("chair_taken",false)
	materials["Floor"].set_shader_parameter("train_shadow",Vector4.ZERO)
	lens.restore(eye,dressing.reflected_eye)

func should_connect(page: String) -> bool:
	if transfer.busy() or wardrobe.hinge.active:
		return true
	if wardrobe.reach.active() or wardrobe.draw.moving:
		return true
	if wardrobe.lounge.active:
		var in_bed: bool = wardrobe.lounge.sleep.bed!=null
		return page!="bed" if in_bed else page not in ["sofa","sofa_liya"]
	if wardrobe.roam.active:
		return page!="bed" or wardrobe.position.x<-.30 or wardrobe.position.z< -2.60
	if wardrobe.active and wardrobe.draw.at_window:
		return page!="curtain"
	if wardrobe.active:
		return page in ["chair","desk","writing","curtain"]
	if mode=="walk" and writer and writer.visible and not pc_user and page=="desk":
		# Free camera can still inspect the empty desktop after diary use.
		return false
	if pc_user or corner.chair.occupied or (writer and writer.visible):
		return page!=mode
	return false

func stop_goal() -> void:
	goals.alternatives.clear()
	next_visit = ""
	after_draw = ""
	outfit_on_arrival = ""
	resume_walk = false
	sofa_pending = false
	bed_pending = false
	read_pending = false
	stopping_for_bed = false
	wardrobe.roam.cancel()
	if wardrobe.hinge.active:
		wardrobe.hinge.release()
	var pull: Wardrobe.PocketPull = wardrobe.pull
	if pull.active and not pull.planted:
		pull.reset()
	elif pull.active and pull.elapsed<pull.RELEASE:
		pocket_held = true
		pull.release_at(pocket_progress,false)
	controls.room_status("Walk cancelled")
	status_seconds = 2.
	refresh_controls()

func ask_liya(text: String) -> void:
	if mode=="diary" or review:
		return
	var action: String = goals.parse(text)
	status_seconds = 4.
	if action.is_empty():
		controls.room_status("Try “walk to the bed”, “sit on the sofa”, “open the window” or “you decide”.")
		return
	if action=="stop":
		stop_goal()
		return
	if action=="open_door" and opening:
		controls.room_status("The bedroom door is already open.")
		return
	var choosing: bool = action in ["choose","wander","rest"]
	var options: Array[String] = []
	if choosing:
		var places: Dictionary[String,Vector3] = {
			"bed":bed.position, "window":Reach.WINDOW_START, "sofa":sofa.position, "desk":corner.position
		}
		var at: Vector3 = wardrobe.position if wardrobe.active else corner.chair.global_position
		if not wardrobe.active and not corner.chair.occupied and not pc_user:
			at = Wardrobe.CENTER
		options = goals.rank(action,clock_hour,at,places)
		action = options.pop_front()
	if action.ends_with("_on") or action.ends_with("_off"):
		var enabled: bool = action.ends_with("_on")
		action = action.get_slice("_",0)
		var state: Dictionary[String,bool] = {"window":window_open,"light":comfort.powered,
			"air":comfort.running,"curtain":not curtains_closed}
		if state[action]==enabled:
			controls.room_status("Already set that way.")
			return
		if action=="curtain":
			requested_cover = 0. if enabled else 1.
	if action==mode and ((action=="desk" and pc_user) or (action=="chair" and corner.chair.occupied)
			or (action in ["bed","sofa"] and wardrobe.lounge.active and wardrobe.lounge.sitting)):
		controls.room_status("Already there.")
		return
	var name_of_place: String = action.trim_prefix("near_")
	var messages: Dictionary[String,String] = {"open_door":"Opening the bedroom door","bed":"Lying down on the bed","sofa":"Sitting on the sofa",
		"desk":"Using the computer","writing":"Writing in the diary","chair":"Sitting in the chair",
		"window":"Going to the window handle","curtain":"Going to the curtain cord",
		"air":"Going to the AC switch","light":"Going to the light switch","liya_walk":"Standing up"}
	var detail: String = messages.get(action,"Walking to the "+name_of_place)
	controls.room_status(("LIYA chose  ·  " if choosing else "")+detail)
	request_visit(action,options)

func request_visit(page: String, alternatives: Array[String] = []) -> void:
	goals.alternatives.assign(alternatives)
	if page=="sofa_liya":
		page = "sofa"
	# If the destination no longer requires crossing the threshold,
	# stop the leaf under her fingers and finish the hand release first.
	if wardrobe.roam.active and wardrobe.pull.contact:
		var same_side: bool = page=="near_door" or (viewer.position.x>pocket_closed.x)==(page in ["wardrobe","near_wardrobe"])
		if same_side and pocket_progress>0. and pocket_progress<1.:
			wardrobe.roam.cancel()
			pocket_held = true
			wardrobe.pull.release_at(pocket_progress,false)
	next_visit = page
	stopping_for_bed = false
	bed_pending = false
	sofa_pending = false
	if page!="wardrobe":
		outfit_on_arrival = ""
	if page!="window":
		after_draw = ""
	if page=="window" and (gathering>.001 or wardrobe.draw.moving):
		requested_cover = 0.
		next_visit = "" if wardrobe.draw.moving else "curtain"
		after_draw = "window"
	continue_visit()

func continue_visit() -> void:
	if next_visit.is_empty() or transfer.busy() or wardrobe.reach.active() or wardrobe.draw.moving or wardrobe.pull.active or wardrobe.hinge.active:
		return
	if wardrobe.changing() or wardrobe.jump.active() or wardrobe.jump.pending:
		return
	if next_visit in ["walk","blanket"]:
		var inspection: String = next_visit
		next_visit = ""
		show_furniture(inspection,true)
		return
	if writer and writer.visible and not pc_user and not writer.routine.finished:
		writer.routine.put_away()
		return
	if pc_user or corner.chair.occupied or (writer and writer.visible):
		leave_seat()
		return
	if not wardrobe.active:
		show_furniture("wardrobe",true)
		if not wardrobe.active:
			next_visit = ""
			return
	if wardrobe.roam.active:
		plan_visit()
	else:
		start_roaming()

func plan_visit() -> void:
	var action: String = next_visit
	next_visit = ""
	if action=="liya_walk":
		wardrobe.roam.cancel()
	else:
		route_to(action)
	refresh_controls()

func route_to(action: String, retry: bool = false) -> void:
	var at: Vector3 = viewer.position
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var walk: Wardrobe.RoomWalk = wardrobe.roam
	nav.begin(viewer,wardrobe.actor,RADIUS,retry)
	var inside: bool = at.x>pocket_closed.x and at.z> -2.60
	var outside: bool = at.z< -2.69
	var main_crossing: bool = action=="open_door" or outside!=(action in ["near_hallway","near_living room"])
	var crossing: bool = action!="near_door" and inside!=(action in ["wardrobe","near_wardrobe"])
	# Plan the nearest closed door first. Wait outside the sweep of the
	# bedroom leaf, then recalculate the path through the actual opening.
	if main_crossing and (not inside or pocket_progress>=.999) and (not opening or angle<STOP):
		nav.hinged = true
		if outside:
			nav.consider(space,at,Wardrobe.HingeReach.OUTSIDE,PI+.17)
		else:
			nav.consider(space,at,Wardrobe.HingeReach.INSIDE,-.48)
	elif crossing and pocket_progress<.999:
		nav.opening = true
		nav.consider(space,at,Wardrobe.PocketPull.approach(pocket_closed,at.x if inside else 0.),PI*.5 if inside else -PI*.5)
	else:
		match action:
			"open_door":
				arrive_visit(action)
				return
			"near_living room":
				nav.consider(space,at,Vector3(.78,0.,-7.14),0.)
			"near_hallway":
				nav.consider(space,at,Vector3(.14,0.,-3.75),PI*.5)
			"near_bedroom":
				nav.consider(space,at,START,PI)
			"light","air","near_switch":
				nav.consider(space,at,Reach.SWITCH_STANCE,0.)
			"window","near_window":
				var slide: float = smoothstep(0.,1.,travel)
				nav.consider(space,at,Reach.WINDOW_START+Vector3.FORWARD*Reach.TRACK*slide,PI*.5)
			"curtain":
				nav.consider(space,at,Wardrobe.Draw.REST,Wardrobe.Draw.FACE)
			"wardrobe","near_wardrobe":
				nav.consider(space,at,Wardrobe.CENTER,Wardrobe.FRONT if action=="wardrobe" else -PI*.5)
			"bed":
				nav.consider(space,at,bed.position+Vector3(bed.stance_offset,0.,bed.ENTRY_Z),-PI*.5)
			"near_bed":
				# Choose the reachable side or foot nearest the approach.
				var along: float = clampf(at.z-bed.position.z,-.59,.62)
				for side: float in [1.,-1.]:
					for z: float in [along,0.,-.58,.62]:
						var offset: float = bed.stance_offset+(.085 if side>0. else .013)
						nav.consider(space,at,bed.position+Vector3(side*offset,0.,z),side*PI*.5)
				for x: float in [clampf(at.x-bed.position.x,-.63,.63),0.,-.63,.63]:
					nav.consider(space,at,bed.position+Vector3(x,0.,1.55),0.)
			"sofa","guide_sofa","near_sofa":
				var seat: Vector3 = sofa.position+Vector3((sofa.side-.5)*.42,0.,-.655)
				if action=="near_sofa":
					for x: float in [0.,-.45,.45]:
						nav.consider(space,at,seat+Vector3(x,0.,-.13),PI)
				else:
					nav.consider(space,at,seat,0.)
			"chair","desk","writing":
				prepare_chair()
				nav.consider(space,at,chair_stance(),chair_heading())
			"near_desk":
				for x: float in [0.,-.62,.62,-.88,.88]:
					var place: Vector3 = corner.global_position+Vector3(x,0.,-.70)
					nav.consider(space,at,place,atan2(x,-.70),.3*absf(x))
			"near_chair":
				var focus: Vector3 = corner.chair.global_position
				for i: int in 12:
					var offset: Vector3 = Vector3.BACK.rotated(Vector3.UP,i*TAU/12.)*.81
					nav.consider(space,at,focus+offset,atan2(offset.x,offset.z))
			"near_door":
				nav.consider(space,at,Wardrobe.PocketPull.approach(pocket_closed,at.x if inside else 0.),PI*.5 if inside else -PI*.5)
	# Jolt can still report the old leaf position until the next physics
	# sync. Recheck the same request once before treating it as blocked.
	if nav.path.is_empty() and crossing and pocket_progress==1. and pocket_opened_frame==Engine.get_physics_frames():
		next_visit = action
		return
	# A different activity is allowed only when the user asked LIYA to choose.
	if nav.path.is_empty() and not nav.opening and not goals.alternatives.is_empty():
		var other: String = goals.alternatives.pop_front()
		controls.room_status("Path blocked  ·  LIYA chose the "+other.trim_prefix("near_")+" instead.")
		status_seconds = 3.
		route_to(other,true)
		return
	if nav.path.is_empty() or nav.retries>Navigation.MAX_REPLANS:
		blocked_goal()
		return
	walk.follow(action,nav.path,nav.facing)

func blocked_goal() -> void:
	goals.alternatives.clear()
	wardrobe.roam.cancel()
	wardrobe.roam.blocked = true
	after_draw = ""
	outfit_on_arrival = ""
	read_pending = false
	controls.room_status("No clear path. Move the obstruction or choose another place.")
	status_seconds = 4.
	refresh_controls()

func check_route(dt: float) -> void:
	var walk: Wardrobe.RoomWalk = wardrobe.roam
	nav.elapsed += dt
	if nav.elapsed>40.:
		blocked_goal()
		return
	var action: String = walk.destination
	if nav.hinged:
		if opening and angle>=STOP:
			route_to(action,true)
			return
		if walk.aiming and walk.settled(viewer.position):
			if blocked or (nav.tried_handle and not opening):
				blocked_goal()
			elif not opening and angle==0. and not nav.tried_handle:
				nav.tried_handle = true
				wardrobe.hinge.begin(wardrobe.actor,lever,viewer.position.z< -2.69)
			return
	if nav.opening and pocket_progress>=.999:
		route_to(action,true)
		return
	if nav.opening and nav.tried_handle:
		# A failed grip must not restart the pull indefinitely.
		blocked_goal()
		return
	if nav.opening and viewer.position.distance_to(nav.target)<.10:
		if not pocket_open or pocket_held:
			nav.tried_handle = true
			wardrobe.pull.begin(wardrobe.actor,pocket_closed,viewer.position.x,pocket_progress,true)
		return
	nav.scan -= dt
	if nav.scan>0.:
		return
	nav.scan = .16
	var approaching: bool = nav.opening or nav.hinged
	var moved: bool = action in ["chair","desk","writing"] and not approaching and nav.target.distance_to(chair_stance())>.035
	if action=="near_chair" and not approaching:
		var relative: Vector3 = nav.target-corner.chair.global_position
		moved = absf(relative.length()-.81)>.045 or absf(angle_difference(nav.facing,atan2(relative.x,relative.z)))>.12
	if moved or walk.wait>.33 or not nav.passable(get_world_3d().direct_space_state,viewer.position,walk.path):
		route_to(action,true)

func chair_heading() -> float:
	return PI+Transfer.ANGLE

func chair_stance() -> Vector3:
	return corner.chair.global_position+Vector3.BACK.rotated(Vector3.UP,Transfer.ANGLE)*.697

func prepare_chair() -> void:
	var chair: RollingChair = corner.chair
	chair.direction = Vector3.ZERO
	chair.velocity = Vector3.ZERO
	chair.spin_input = 0.
	chair.want_tilt = 0.
	chair.want_height = 0.
	chair.want_arms = 0.
	chair.want_angle = chair.angle+angle_difference(chair.angle,Transfer.ANGLE)

func take_seat(action: String) -> void:
	transfer.capture(writer,Transfer.Phase.SIT,1.58)
	transfer.parked = corner.chair.position
	transfer.work = action
	leave_roaming()
	wardrobe.occupy(writer,false,true)
	seat_liya = true
	sitter.choose("upright")
	sitter.occupy(writer,true)
	mode = "chair"
	angle_view = Vector2(-1.99,.215)
	eye.fov = 50.
	viewer.position = START
	clear_walker()
	refresh_controls()

func leave_seat() -> void:
	if transfer.busy():
		return
	riding = false
	writer.actor.show()
	if not wardrobe.actor:
		wardrobe.setup(writer,dressing)
		wardrobe.choice = "Original"
	if writer.visible:
		transfer.capture(writer,Transfer.Phase.RELEASE,.88)
		if pc_user:
			pc_user.finish()
			pc_user = null
		pc_view = DeskView.WIDE
		var parked: Vector3 = corner.chair.position
		writer.occupy(false)
		# Keep the chair under the torso until the legs are safely clear.
		var chair: RollingChair = corner.chair
		chair.position = parked
		chair.angle = 0.
		chair.want_angle = 0.
		chair.height = 0.
		chair.tilt = 0.
		chair.arm_height = 0.
		chair.apply_pose()
		sitter.choose("upright")
		sitter.occupy(writer,true)
		mode = "chair"
		seat_liya = true
		angle_view = Vector2(-1.99,.215)
		refresh_controls()
		return
	if next_visit=="chair":
		next_visit = ""
		show_furniture("chair",true)
		return
	var working: bool = next_visit in ["desk","writing"]
	transfer.work = next_visit if working else ""
	if working:
		next_visit = ""
		transfer.parked = corner.chair.position
	elif transfer.parked.is_zero_approx() or corner.chair.position.distance_to(Writer.DESK_OFFSET+Vector3.FORWARD*.473)>.02:
		transfer.parked = corner.chair.position
		if transfer.parked.z>-.85:
			transfer.parked.z = -.888
	sitter.choose("upright")
	corner.chair.want_tilt = 0.
	corner.chair.want_height = 0.
	corner.chair.want_arms = 0.
	corner.chair.spin_input = 0.
	corner.chair.velocity = Vector3.ZERO
	corner.chair.direction = Vector3.ZERO
	var angle_to_face: float = absf(angle_difference(corner.chair.angle,0. if working else Transfer.ANGLE))
	var turn_time: float = maxf(1.76,angle_to_face*1.12+corner.chair.position.distance_to(transfer.parked)*2.)
	transfer.capture(writer,Transfer.Phase.TURN_IN if working else Transfer.Phase.TURN_OUT,turn_time)

func advance_transfer(dt: float) -> void:
	if not transfer.busy():
		return
	if not transfer.advance(writer,dt):
		return
	var previous: Transfer.Phase = transfer.phase
	transfer.phase = Transfer.Phase.IDLE
	match previous:
		Transfer.Phase.SIT:
			if next_visit.is_empty() and transfer.work!="chair":
				next_visit = transfer.work
			continue_visit()
		Transfer.Phase.TURN_IN:
			var page: String = transfer.work
			transfer.capture(writer,Transfer.Phase.WORK,.88)
			pc_seated = true
			show_furniture(page,true)
		Transfer.Phase.WORK:
			if next_visit.is_empty() and pc_user:
				pc_user.start_demo()
			continue_visit()
		Transfer.Phase.RELEASE,Transfer.Phase.RISE:
			continue_visit()
		Transfer.Phase.TURN_OUT:
			var stance: Vector3 = chair_stance()
			var action: String = next_visit
			next_visit = ""
			transfer.capture(writer,Transfer.Phase.RISE,1.60)
			seat_liya = false
			sitter.occupy(writer,false)
			wardrobe.occupy(writer,true)
			wardrobe.position = stance
			wardrobe.yaw = chair_heading()
			wardrobe.rotation.y = wardrobe.yaw
			wardrobe.turning = wardrobe.yaw
			wardrobe.headings.fill(wardrobe.yaw)
			start_roaming()
			next_visit = action
	refresh_controls()

func arrive_visit(action: String) -> void:
	wardrobe.roam.cancel()
	if action=="open_door":
		controls.room_status("Bedroom door open")
		status_seconds = 2.5
		refresh_controls()
		return
	goals.remember(action)
	if action.begins_with("near_"):
		controls.room_status("Arrived at the "+action.trim_prefix("near_")+".")
		status_seconds = 2.5
		refresh_controls()
		return
	if action=="guide_sofa":
		action = "sofa"
	if action in ["light","air","window"]:
		var rocker: Node3D = comfort.air_key if action=="air" else comfort.lamp_key
		var on: bool = comfort.running if action=="air" else comfort.powered
		var pad: Vector3 = rocker.to_global(Vector3(-.005,-.023 if on else .023,.007))
		wardrobe.reach.begin(wardrobe.actor,action,pad,smoothstep(.0,1.,travel))
		refresh_controls()
		return
	if action=="bed":
		show_furniture("bed",true)
		return
	if action in ["desk","chair","writing"]:
		take_seat(action)
		return
	var at: Vector3 = wardrobe.position
	var facing: float = wardrobe.yaw
	leave_roaming()
	match action:
		"wardrobe":
			mode = "wardrobe"
			wardrobe.position = Wardrobe.CENTER
			wardrobe.yaw = Wardrobe.FRONT
			wardrobe.turning = Wardrobe.FRONT
			wardrobe.headings.fill(Wardrobe.FRONT)
			wardrobe.rotation.y = Wardrobe.FRONT
			wardrobe.studio.shoe_shadows(true)
			eye.fov = 66.
			if not outfit_on_arrival.is_empty():
				wardrobe.select_outfit(outfit_on_arrival)
				outfit_on_arrival = ""
		"sofa":
			wardrobe.sit_on_sofa(sofa,at,facing)
			wardrobe.lounge.reading.wanted = read_pending
			read_pending = false
			mode = "sofa"
			eye.fov = 48.
			angle_view = Vector2(2.39,.205)
			materials["Floor"].set_shader_parameter("chair_taken",true)
			window_tint()
			clear_walker()
		"curtain":
			wardrobe.draw.at_window = true
			mode = "walk"
			start_draw()
	refresh_controls()
	update_view()

func apply_reach() -> void:
	var arm: Reach = wardrobe.reach
	if arm.action=="window":
		if arm.releasing and not arm.blocked:
			window_open = arm.opening
		return
	if arm.caught and not arm.clicked:
		arm.clicked = true
		if arm.action=="air":
			comfort.toggle_air()
		else:
			roof_lights_mode = 2 if comfort.powered else 1
			apply_clock_lighting()
			light_status()
		arm.release()
		refresh_controls()

func guide_sofa() -> void:
	if wardrobe.roam.guided():
		stop_goal()
	else:
		request_visit("guide_sofa")

func walk_input(axes: Vector2, strafe: bool, dt: float) -> void:
	var walk: Wardrobe.RoomWalk = wardrobe.roam
	if wardrobe.hinge.active:
		# Keep both planted feet and the settled heading until hand release.
		walk.mouse_turn = 0.
		return
	if wardrobe.reach.active():
		var reach: Reach = wardrobe.reach
		var step: float = reach.sidestep(viewer.position)
		walk.mouse_turn = 0.
		walk.update(viewer,wardrobe.tee.route,Vector2(step/.68,0.),true,1.,dt,null,true)
		wardrobe.position = viewer.position
		reach.advance(dt,viewer.position)
		if not reach.active():
			if reach.blocked:
				controls.room_status("Couldn't reach the control. Clear the space and try again.")
				status_seconds = 3.
			lens.reset()
			refresh_controls()
			continue_visit()
		return
	if stopping_for_bed:
		axes = Vector2.ZERO
		walk.mouse_turn = 0.
	var guided: bool = walk.guided()
	var pull: Wardrobe.PocketPull = wardrobe.pull
	var gap: float = viewer.position.x-pocket_closed.x
	var toward: float = signf(gap)*(-axes.y*sin(walk.heading)-axes.x*cos(walk.heading)*float(strafe))
	var near_door: bool = absf(gap)<.94 and absf(viewer.position.z+1.30)<POCKET_HALF-.01
	if wardrobe.jump.active() or wardrobe.jump.pending:
		axes = Vector2.ZERO
		walk.mouse_turn = 0.
	elif pull.active and not pull.planted and (toward<-.24 or absf(axes.x)>.45 or absf(walk.mouse_turn)>.03):
		pull.reset()
	elif guided and not pull.active and axes.is_zero_approx() and absf(walk.mouse_turn)<.001:
		check_route(dt)
	elif not pull.active and (not pocket_open or pocket_held) and near_door and toward>.26:
		pull.begin(wardrobe.actor,pocket_closed,viewer.position.x,pocket_progress,true)
	walk.update(viewer,wardrobe.tee.route,axes,strafe,wardrobe.lounge.walk_speed,dt,pull if pull.active else null,stopping_for_bed)
	wardrobe.position = viewer.position
	var slider_gap: float = maxf(absf(gap),absf(viewer.position.z+1.30)-POCKET_HALF)
	var hinge_gap: float = maxf(absf(viewer.position.z+2.69),absf(viewer.position.x-1.058)-.46)
	wardrobe.lounge.doorway = 1.-smoothstep(.24,.74,minf(slider_gap,hinge_gap))
	if stopping_for_bed and walk.settled(viewer.position) and not pull.active and not wardrobe.jump.active() and not wardrobe.jump.pending:
		show_furniture("bed")
		return
	if guided and not walk.guided():
		if walk.blocked:
			blocked_goal()
		else:
			goals.alternatives.clear()
			controls.room_status("")
			refresh_controls()
	if walk.guided() and not nav.opening and not nav.hinged and walk.aiming and not pull.active and walk.settled(viewer.position):
		arrive_visit(walk.destination)

func show_furniture(page: String, arrived: bool = false) -> void:
	if wardrobe.hinge.active:
		request_visit(page)
		return
	var to_bed: bool = page=="bed"
	var bedside: bool = wardrobe.lounge.active and wardrobe.lounge.sleep.bed!=null
	if not arrived and page in ["walk","blanket"] and (transfer.busy() or wardrobe.reach.active()):
		request_visit(page)
		return
	if page=="sofa" and mode=="wardrobe" and wardrobe.active:
		# Use the fitted mirror-to-sofa walk, including the pocket door.
		page = "sofa_liya"
	if not arrived and page=="sofa" and wardrobe.lounge.active and not bedside:
		wardrobe.lounge.sitting = true
		resume_walk = false
		next_visit = ""
		refresh_controls()
		return
	if not arrived and page=="liya_walk" and (transfer.busy() or pc_user or corner.chair.occupied or (writer and writer.visible)):
		request_visit(page)
		return
	if not arrived and page in ["desk","chair","writing","wardrobe","curtain","sofa","sofa_liya","bed"] and should_connect(page):
		request_visit(page)
		return
	if page=="desk" and (wardrobe.active or corner.chair.occupied):
		pc_seated = true
	if pc_user:
		pc_user.finish()
		pc_user = null
		writer.occupy(false)
		pc_view = DeskView.WIDE
	if bedside and (to_bed or page=="walk"):
		resume_walk = false
		mode = page
		lens.restore(eye,dressing.reflected_eye)
		lens.reset()
		if to_bed:
			wardrobe.lounge.sitting = true
			eye.fov = 52.
		else:
			lens.select(WalkCamera.View.AUTO,wardrobe.yaw)
			clear_walker()
			eye.fov = 70.
		refresh_controls()
		update_view()
		return
	if to_bed and wardrobe.roam.active and (not wardrobe.roam.settled(viewer.position) or wardrobe.pull.active or wardrobe.jump.active() or wardrobe.jump.pending):
		wardrobe.roam.cancel()
		stopping_for_bed = true
		refresh_controls()
		return
	var walking_to_bed: bool = to_bed and wardrobe.roam.active
	var walk_from: Vector3 = wardrobe.position
	var walk_yaw: float = wardrobe.yaw
	if page!="sofa_liya":
		read_pending = false
	if page=="liya_walk":
		start_roaming()
		return
	resume_walk = false
	if wardrobe.roam.active:
		if page in ["sofa","sofa_liya"]:
			guide_sofa()
			return
		leave_roaming()
		yaw = wardrobe.yaw
		pitch = -.17
		if not walking_to_bed:
			wardrobe.occupy(writer,false)
		if page=="walk":
			eye.fov = 70.
	lens.restore(eye,dressing.reflected_eye)
	lens.reset()
	pulling_chain = false
	sofa_pending = page=="sofa_liya" and wardrobe.changing()
	bed_pending = to_bed and wardrobe.changing()
	if bed_pending:
		controls.room_status("Heading to bed after dressing    ·    Enter to finish now")
		status_seconds = 4.
		return
	if sofa_pending:
		mode = "sofa"
		refresh_controls()
		controls.room_status("Heading to the sofa after dressing   ·   Enter to finish now")
		status_seconds = 4.
		return
	var curtain: bool = page=="curtain"
	var start: Vector3 = Wardrobe.Lounge.START
	var facing: float = 0.
	if walking_to_bed:
		start = walk_from
		facing = walk_yaw
	elif (page=="sofa_liya" or to_bed) and wardrobe.active and not wardrobe.draw.at_window and not wardrobe.lounge.active:
		start = Wardrobe.CENTER
		facing = wardrobe.yaw if to_bed else Wardrobe.FRONT
	if wardrobe.lounge.active:
		materials["Floor"].set_shader_parameter("chair_taken",false)
		materials["Floor"].set_shader_parameter("train_shadow",Vector4.ZERO)
		wardrobe.occupy(writer,false)
	if wardrobe.draw.at_window and not curtain and page!="walk":
		if (page=="sofa_liya" or to_bed) and not wardrobe.draw.moving:
			start = wardrobe.position
			facing = wardrobe.yaw
		curtain_goal = smoothstep(0.,1.,gathering)
		requested_cover = curtain_goal
		comfort.cord.pose(curtain_goal)
		materials["Floor"].set_shader_parameter("chair_taken",false)
		wardrobe.occupy(writer,false)
	if wardrobe.changing() and page!="sofa":
		wardrobe.end_change(page=="walk")
		eye.fov = 66.
	if rack_open:
		dressing.set_doors(false)
	rack_open = false
	makeup_open = false
	shoes_open = false
	shoe_preview = false
	makeup_pan = Vector2.ZERO
	release_fabric()
	if mode=="wardrobe" and page=="walk":
		viewer.position = Vector3(2.79,0.,-1.245)
		yaw = -PI*.5
		pitch = -.22
	if writer and writer.visible and page in ["desk","chair","wardrobe","curtain","sofa_liya","bed"] and not writer.routine.finished:
		after_writing = page
		writer.routine.put_away()
		if mode!="writing":
			mode = "writing"
			exterior = false
			sofa.stand(true)
			writing_view(false)
			refresh_controls()
		return
	after_writing = ""
	exterior = false
	if mode=="chair":
		corner.chair.velocity = Vector3.ZERO
		corner.chair.direction = Vector3.ZERO
		corner.chair.spin_input = 0.
		corner.chair.query.exclude = [corner.chair.get_rid()]
		clear_walker()
	riding = false
	if sitter:
		sitter.actor.show()
	if page=="writing":
		seat_liya = true
	if (page in ["writing","wardrobe","curtain","sofa_liya","bed"] or (page=="chair" and seat_liya) or (page=="desk" and pc_seated)) and not writer:
		writer = Writer.new()
		add_child(writer)
		writer.position = DESK_CENTER+Writer.DESK_OFFSET
		writer.rotation.y = PI
		if not writer.setup(eye,corner,computer):
			writer.queue_free()
			writer = null
			controls.buttons["writing"].disabled = true
			controls.buttons["wardrobe"].disabled = true
			controls.buttons["sofa_liya"].disabled = true
			controls.buttons["wardrobe"].tooltip_text = "Wardrobe needs LIYA's Free3 rig."
			controls.buttons["writing"].tooltip_text = "Writing needs LIYA's Free3 hand rig."
			controls.buttons["occupant"].tooltip_text = "Seating needs LIYA's Free3 hand rig."
			seat_liya = false
			pc_seated = false
			if page in ["writing","wardrobe","curtain","sofa_liya","bed"]:
				page = "walk"
		else:
			writer.actor.legs.bedroom_rug = true
			sitter = Sitter.new()
			sitter.setup(writer)
	if writer and page in ["writing","chair","desk","wardrobe","curtain","sofa_liya","bed"]:
		if wardrobe.active and page!="wardrobe" and not walking_to_bed and not (curtain and wardrobe.draw.at_window):
			wardrobe.occupy(writer,false)
		if page!="chair" or not seat_liya:
			sitter.occupy(writer,false)
		var use_pc: bool = page=="desk" and pc_seated
		writer.occupy(page=="writing" or use_pc,use_pc)
		if use_pc:
			pc_user = ComputerUser.new()
			pc_user.begin(writer)
		if page in ["wardrobe","curtain","sofa_liya","bed"]:
			if not wardrobe.actor:
				wardrobe.setup(writer,dressing)
			wardrobe.occupy(writer,true)
		if page=="chair" and seat_liya:
			sitter.occupy(writer,true)
		clear_walker()
	if page in ["sofa_liya","bed"]:
		if start.x>2.48 and (pocket_progress<1. or not pocket_open):
			wardrobe.pull.begin(wardrobe.actor,pocket_closed,start.x,pocket_progress,true)
		wardrobe.sit_on_sofa(sofa,start,facing,bed if to_bed else null)
		wardrobe.lounge.reading.wanted = read_pending
		read_pending = false
		window_tint()
		materials["Floor"].set_shader_parameter("chair_taken",true)
		page = "bed" if to_bed else "sofa"
	elif curtain:
		page = "walk"
	mode = page
	if mode=="walk" and writer and (writer.visible or wardrobe.active):
		clear_walker()
	# The close-up camera can cross the swivel chair's back. Keep its pose for Walk.
	corner.chair.visible = mode!="desk" or pc_user!=null
	drag = false
	if mode!="sofa":
		sofa.stand(true)
	if curtain:
		start_draw()
	elif mode=="wardrobe":
		eye.fov = 66.
	elif mode=="writing":
		writing_view(false)
	elif mode=="bed":
		angle_view = Vector2(1.17,.49)
		eye.fov = 52.
	elif mode=="blanket":
		angle_view = Vector2(.63,.64)
		eye.fov = 49.
	elif mode=="sofa":
		angle_view = Vector2(2.39,.205) if wardrobe.lounge.active else Vector2(2.56,.442)
		eye.fov = 48. if wardrobe.lounge.active else 41.
	elif mode=="desk":
		desk_view()
	elif mode=="chair":
		angle_view = Vector2(-1.99,.215) if corner.chair.occupied else Vector2(-2.56,.366)
		eye.fov = 50. if corner.chair.occupied else 46.
		corner.chair.query.exclude = [corner.chair.get_rid(),viewer.get_rid()]
	elif mode=="walk" and wardrobe.active:
		eye.fov = 70.
	else:
		eye.fov = START_FOV
	update_view()
	refresh_controls()

func toggle_shoes() -> void:
	if wardrobe.changing():
		return
	if rack_open:
		toggle_rack()
	if makeup_open:
		toggle_makeup()
	if not shoes_open:
		mirror_fov = eye.fov
	shoes_open = not shoes_open
	shoe_preview = false
	shoe_pan = Vector2.ZERO
	eye.fov = 40. if shoes_open else mirror_fov
	update_view()

func fit_shoes(index: int) -> void:
	if not shoes_open or wardrobe.changing() or index< -1 or index>=DressingRoom.PAIRS.size():
		return
	wardrobe.footwear.equip(wardrobe.actor,dressing,index)
	wardrobe.lounge.contact_edge = Wardrobe.Lounge.SHOE_EDGE if index>=0 else Wardrobe.Lounge.SOLE_EDGE
	if not shoe_preview:
		shoe_orbit = Vector2(wardrobe.yaw-.57,.35)
		eye.fov = 32.
	shoe_preview = true
	update_view()
	refresh_controls()

func toggle_rack() -> void:
	if shoes_open:
		toggle_shoes()
	if wardrobe.changing():
		wardrobe.end_change(false)
		eye.fov = 66.
	if makeup_open:
		makeup_open = false
		eye.fov = mirror_fov
	if not rack_open:
		mirror_fov = eye.fov
	else:
		dressing.set_doors(false)
	rack_open = not rack_open
	eye.fov = 55. if rack_open else mirror_fov
	update_view()

func toggle_makeup(tier: int = -1) -> void:
	if shoes_open:
		toggle_shoes()
	if wardrobe.changing():
		wardrobe.end_change(false)
		eye.fov = 66.
	if rack_open:
		dressing.set_doors(false)
		rack_open = false
		eye.fov = mirror_fov
	if tier>=0:
		if not makeup_open:
			mirror_fov = eye.fov
		makeup_open = true
		makeup_tier = tier%DressingRoom.MAKEUP_TIERS.size()
	else:
		if not makeup_open:
			mirror_fov = eye.fov
		makeup_open = not makeup_open
	makeup_pan = Vector2.ZERO
	eye.fov = 44. if makeup_open else mirror_fov
	update_view()

func nearest_makeup_tier(y: float) -> int:
	var best: int = 0
	var dist: float = INF
	for i: int in DressingRoom.MAKEUP_TIERS.size():
		var d: float = absf(y-DressingRoom.MAKEUP_TIERS[i])
		if d<dist:
			dist = d
			best = i
	return best

func furniture_view() -> void:
	if mode=="bed":
		bed_view()
		return
	if mode=="sofa" and wardrobe.changing():
		wardrobe.tee.frame_view(eye)
		return
	if mode=="wardrobe":
		if wardrobe.changing():
			wardrobe.tee.frame_view(eye)
			return
		if shorts_shelf:
			var shelf: Vector3 = Wardrobe.TeeChange.Shorts.SHELF
			eye.position = shelf+Vector3(-.131,.154,.771)
			eye.fov = 50.
			eye.look_at(shelf+Vector3(-.028,.041,.062))
			return
		if shoes_open:
			if shoe_preview:
				var target: Vector3 = wardrobe.global_position+Vector3(0.,.113,0.)+Vector3.FORWARD.rotated(Vector3.UP,wardrobe.yaw)*.049
				var offset: Vector3 = Vector3.FORWARD.rotated(Vector3.RIGHT,shoe_orbit.y).rotated(Vector3.UP,shoe_orbit.x)
				eye.position = target+offset*.727
				var right: Vector3 = Vector3.UP.cross(offset).normalized()
				eye.look_at(target+right*.29*tan(deg_to_rad(eye.fov*.5)))
				return
			var center: Vector3 = Vector3(3.06+shoe_pan.x,.398+shoe_pan.y,-2.168)
			var margin: float = .145*tan(deg_to_rad(eye.fov*.5))/.364
			eye.position = center+Vector3(.064,.235,.964)
			eye.look_at(center+Vector3.RIGHT*margin)
			return
		if rack_open:
			# Both rails and every clip stay in view beside the outfit panel.
			eye.position = Vector3(3.23,1.424,-.58)
			eye.look_at(Vector3(3.23,1.424,-2.196))
			return
		if makeup_open:
			var sy: float = clampf(DressingRoom.MAKEUP_TIERS[makeup_tier]+makeup_pan.y,.49,2.22)
			var sx: float = clampf(5.00+makeup_pan.x,4.72,5.26)
			eye.position = Vector3(sx-.16,sy+.13,-.34)
			eye.look_at(Vector3(sx+.14,sy-.02,.58))
			return
		var detail: float = smoothstep(66.,27.,eye.fov)
		var lift: float = lerpf(.058,.195,detail) if wardrobe.raised() else 0.
		eye.position = Vector3(2.56,1.053+.402*detail,-.34)
		var skirt: float = (1.-detail) if wardrobe.choice=="WeddingDress" else 0.
		var follow: float = wardrobe.jump.camera*lerpf(1.+.59*skirt,1.74,detail)
		eye.look_at(Wardrobe.CENTER+Vector3(.0,.94+.44*detail+lift-.067*skirt+follow,.18-.08*detail))
		return
	if mode=="writing":
		var aim: Vector3 = Vector3(.043,.787,.001) if close_up else Vector3(.0,1.005,.209)
		if close_up:
			aim = aim.lerp(writer.gaze,.37)
		var offset: Vector3 = Vector3.BACK.rotated(Vector3.RIGHT,-angle_view.y).rotated(Vector3.UP,angle_view.x)
		var routine: Writer.Routine = writer.routine
		var mix_view: float = routine.camera_weight
		var at: Vector3 = aim+offset*(.332 if close_up else .993)
		var side: Vector3 = Vector3(-1.042,1.421,.951)
		var focus: Vector3 = Vector3(-.423,.855+.076*routine.idle,.285)
		# Move in front of the shoulder before crossing to the writing side.
		var exchange: float = routine.progress(7.99,9.36)
		side = side.lerp(Vector3(-.601,1.308,-.041),exchange)
		focus = focus.lerp(Vector3(-.058,.951,.175),exchange)
		if close_up:
			focus = focus.lerp(routine.camera_focus,.78)
			var pass_view: float = routine.progress(7.79,8.82)
			side = focus+Vector3(-.37,.46,.315-.54*pass_view)
		var delta: Vector2 = angle_view-(Vector2(-1.02,.895) if close_up else Vector2(2.094,.284))
		var swing: Vector3 = (side-focus).rotated(Vector3.UP,clampf(delta.x,-.45,.54))
		swing = swing.rotated(Vector3.UP.cross(swing).normalized(),-clampf(delta.y,-.26,.55))
		side = focus+swing
		side.x = maxf(-1.044,side.x)
		at = at.lerp(side,mix_view)
		at.y += .084*sin(mix_view*PI)
		at.z -= .074*sin(mix_view*PI)
		aim = aim.lerp(focus,mix_view)
		eye.position = writer.to_global(at)
		eye.look_at(writer.to_global(aim))
		return
	if mode=="desk":
		var focus: Vector3 = DESK_CENTER+Vector3(-.017,.929,.022)
		var radius: float = 1.042
		if pc_user:
			match pc_view:
				DeskView.WIDE:
					focus = DESK_CENTER+Vector3(-.124,.982,-.237)
					radius = 1.22
				DeskView.HANDS:
					focus = DESK_CENTER+Vector3(-.103-.252*pc_user.focus,.798,-.178)
					radius = .397
				DeskView.SCREEN:
					focus = DESK_CENTER+Vector3(-.134,1.053,.14)
					radius = .46
		var offset: Vector3 = Vector3.BACK.rotated(Vector3.RIGHT,-angle_view.y).rotated(Vector3.UP,angle_view.x)
		eye.position = focus+radius*offset
		eye.look_at(focus)
		return
	if mode=="chair":
		chair_view()
		return
	var quilt: bool = mode=="blanket"
	var aim: Vector3 = BED_CENTER+Vector3(0.,.31,.24) if quilt else SOFA_CENTER+Vector3(0.,.34,0.)
	var direction: Vector3 = Vector3(sin(angle_view.x)*cos(angle_view.y),sin(angle_view.y),cos(angle_view.x)*cos(angle_view.y))
	if wardrobe.lounge.active:
		var action: Wardrobe.Lounge = wardrobe.lounge
		if action.from_wardrobe and (action.approach>2.33 or wardrobe.pull.active):
			aisle_view(action)
			if wardrobe.pull.planted:
				frame_pull()
			return
		var settle: float = smoothstep(.28,2.22,action.time)
		var focus: Vector3 = wardrobe.position.lerp(action.mark,.45*smoothstep(.0,1.37,action.approach))
		focus += Vector3(0.,.766,.06)
		focus += Vector3(.55*action.shift,-.227*settle,.229*action.down)
		var ease: float = smoothstep(.0,1.86,action.approach)
		var follow: Vector3 = direction.rotated(Vector3.UP,-.51*ease)
		# Keep both slippers above the control strip as she comes toward the seat.
		eye.position = focus+follow*(lerpf(2.95,2.34,settle)+.39*ease)
		eye.position = eye.position.clamp(Vector3(-2.14,.33,-2.45),Vector3(2.12,2.56,2.45))
		if action.from_wardrobe and action.approach>1.4:
			eye.fov = lerpf(48.,60.,smoothstep(1.4,2.33,action.approach))
		eye.look_at(focus)
		if action.reading.clock>0.:
			var follow_read: float = smoothstep(.0,3.62,action.reading.clock)
			var centre: Vector3 = sofa.position+Vector3(.029,.693,-.164)
			var side_view: float = clampf(angle_view.x+.46,1.66,3.68)
			var tilt: float = angle_view.y-.074
			var camera: Vector3 = centre+Vector3(sin(side_view)*cos(tilt),sin(tilt),cos(side_view)*cos(tilt))*1.85
			camera.x = maxf(camera.x,-2.13)
			eye.position = eye.position.lerp(camera,follow_read)
			eye.fov = lerpf(48.,38.,follow_read)
			eye.look_at(focus.lerp(centre,follow_read))
		return
	var at: Vector3 = aim+direction*(3.26 if quilt else 2.68)
	at = at.clamp(Vector3(-2.18,.36,-2.47),Vector3(2.18,2.60,2.47))
	eye.position = at
	eye.look_at(aim)
	if not quilt and sofa.blend>0.:
		# Look down toward the seat during the turn, then lift the gaze.
		var target: Transform3D = sofa.camera_pose()
		var t: float = sofa.blend
		var viewpoint: Vector3 = at.lerp(target.origin,t)
		var turn: float = lerp_angle(eye.rotation.y,target.basis.get_euler().y,t)
		var tilt: float = lerpf(eye.rotation.x,target.basis.get_euler().x,t)
		eye.position = viewpoint+Vector3.UP*.124*sin(t*PI)
		eye.rotation = Vector3(maxf(-1.39,tilt-.80*sin(t*PI)),turn,0.)

func bed_view() -> void:
	var action: Wardrobe.Lounge = wardrobe.lounge
	if action.from_wardrobe and (wardrobe.position.x>1.84 or wardrobe.pull.active):
		aisle_view(action)
		if wardrobe.pull.planted:
			frame_pull()
		return
	var lying: float = smoothstep(.18,4.42,action.sleep.clock)
	var target: Vector3 = wardrobe.position+Vector3(-.27*action.down,.79-.035*action.down,0.)
	target = target.lerp(BED_CENTER+Vector3(-.046,.602,-.035),lying)
	var walk: float = smoothstep(.12,2.3,action.approach)
	var yaw_view: float = lerpf(angle_view.x,.29,walk)
	var elevation: float = lerpf(angle_view.y,.29,walk)
	var entering: float = action.down*(1.-lying)
	target += Vector3(-.23,.015,.32)*entering
	var away: Vector3 = Vector3.BACK.rotated(Vector3.RIGHT,-elevation).rotated(Vector3.UP,yaw_view)
	eye.position = (target+away*lerpf(2.69,2.21,lying)).clamp(Vector3(-2.14,.5,-2.46),Vector3(2.12,2.57,2.39))
	if walk>0.:
		eye.fov = lerpf(52.,62.,walk)
	eye.look_at(target)

func aisle_view(action: Wardrobe.Lounge) -> void:
	# Reverse angle as the door opens, then track from the bedroom side.
	# The camera stays on the centreline until both shoulders clear the jamb.
	var actor: Vector3 = wardrobe.position
	var elapsed: float = wardrobe.tee.route.out_seconds-action.approach
	var focus: Vector3 = actor+Vector3.UP*.829
	if wardrobe.pull.active or (elapsed<1.06 and action.origin.x>3.):
		eye.position = Vector3(2.56,1.0,-.27)
		eye.fov = lerpf(66.,88.,smoothstep(.14,1.06,elapsed))
		focus.y += .038
		eye.look_at(focus)
		return
	var cross_door: float = 1.-smoothstep(1.13,2.62,actor.x)
	var pan: float = 1.-smoothstep(.28,1.96,actor.x)
	eye.position = Vector3(.04-1.81*cross_door,1.13+.34*pan,-1.30+1.78*pan)
	# The wider bends can bring her close to the lens. Keep the whole
	# stride between the toolbar and the sofa controls.
	var half_height: float = 1.21 if controls.visible else 1.04
	eye.fov = maxf(52.+10.*pan,rad_to_deg(2.*atan2(half_height,eye.position.distance_to(focus))))
	eye.look_at(focus)

func finish_sofa_request() -> void:
	if bed_pending:
		controls.room_status("")
		show_furniture("bed")
		return
	if sofa_pending:
		controls.room_status("")
		show_furniture("sofa_liya")

func refresh_controls() -> void:
	if mode!="wardrobe" or rack_open or makeup_open or shoes_open:
		shorts_open = false
	if not shorts_open and shorts_shelf:
		shorts_shelf = false
		if mode=="wardrobe" and not shoes_open and not rack_open and not makeup_open:
			eye.fov = 66.
	if not is_instance_valid(controls) or not controls.is_node_ready():
		return
	controls.show_page(mode,sofa.seated,sofa.inspect,bed.blanket.keep_lift,wardrobe.lounge.active,wardrobe.lounge.sitting,sofa_pending)
	controls.view_panel.visible = camera_available()
	controls.buttons["liya_walk"].disabled = controls.buttons["wardrobe"].disabled
	controls.buttons["bed"].disabled = controls.buttons["wardrobe"].disabled
	controls.buttons["light"].text = "Lights off" if comfort.powered else "Lights on"
	controls.buttons["air"].text = "AC off" if comfort.running else "AC on"
	controls.buttons["window"].text = "Close window" if window_open else "Open window"
	controls.buttons["curtain_pull"].text = "Open curtains" if curtains_closed else "Close curtains"
	if mode=="desk":
		controls.buttons["pc_seat"].disabled = controls.buttons["writing"].disabled
		controls.buttons["pc_seat"].text = "Desk only" if pc_user else "Liya at PC"
		controls.buttons["pc_demo"].visible = pc_user!=null
		controls.buttons["pc_view"].visible = pc_user!=null
		controls.buttons["pc_demo"].text = "Take over" if pc_user and pc_user.demo else "Watch Liya"
		controls.buttons["pc_view"].text = ["Hands","Screen","Wide"][pc_view]
	if mode=="bed":
		var rest: Wardrobe.Lounge.Rest = wardrobe.lounge.sleep
		for key: String in rest.STYLES:
			controls.mark("rest_"+key,rest.style==key)
		controls.mark("sleep",rest.sleeping)
		controls.buttons["sleep"].text = "Wake" if rest.sleeping else "Sleep"
		controls.buttons["get_up"].text = "Get up" if wardrobe.lounge.sitting else "Lie down"
		controls.readout("knees",rest.knees,"%d%%"%roundi(100.*rest.knees))
		controls.readout("cover",rest.cover,"%d%%"%roundi(100.*rest.cover))
	elif mode=="liya_walk":
		controls.buttons["guide_sofa"].text = "Stop walking" if wardrobe.roam.guided() else "Walk to sofa"
		controls.readout("roam_speed",wardrobe.lounge.walk_speed,"%.2fx"%wardrobe.lounge.walk_speed)
	elif mode=="wardrobe":
		var mirror: bool = not rack_open and not makeup_open and not shoes_open
		controls.buttons["hood"].visible = wardrobe.choice=="Hoodie" and mirror
		controls.buttons["twirl"].visible = wardrobe.can_twirl() and mirror
		controls.satin_controls(wardrobe.satin_index,wardrobe.choice=="RoseSet",rack_open,dressing.doors_open,
			makeup_open,DressingRoom.MAKEUP_TITLES[makeup_tier],shoes_open)
		controls.shoe_controls(shoes_open,shoe_preview,wardrobe.footwear.selected,wardrobe.footwear.original[0]!=null)
		controls.shorts_controls(shorts_open,mirror,shorts_shelf,wardrobe)
		controls.buttons["hood"].text = "Lower hood" if wardrobe.hood_up else "Raise hood"
		for item: String in Wardrobe.NAMES:
			controls.mark("wear_"+item,(wardrobe.tee.target if wardrobe.changing() else wardrobe.choice)==item)
		if wardrobe.changing():
			controls.buttons["turn_outfit"].visible = false
			controls.buttons["hood"].visible = false
			controls.buttons["makeup"].visible = false
			controls.buttons["shoes"].visible = false
			controls.buttons["makeup_tier"].visible = false
			var outfit: String = Wardrobe.NAMES[wardrobe.tee.target]
			if shorts_open:
				var pair: Wardrobe.TeeChange.Shorts = wardrobe.tee.bottoms
				outfit = pair.TITLES[pair.wanted if pair.swapping else pair.selected]
			elif wardrobe.tee.target=="RoseSet":
				outfit = DressingRoom.SET_NAMES[wardrobe.satin_index]
			controls.wardrobe_hint.text = "Trying on "+outfit+"\nEnter   Finish   ·   Esc   Cancel"
	elif mode=="chair":
		chair_settings()
	elif mode=="blanket":
		var cloth: Blanket = bed.blanket
		controls.readout("fold",cloth.fold,"%d%%"%roundi(100.*cloth.fold))
		controls.readout("size",(cloth.reach-.20)/.50,"%d cm"%roundi(cloth.reach*100.))
		controls.buttons["undo"].disabled = cloth.history.is_empty()
	elif mode=="sofa":
		var reading: bool = wardrobe.lounge.active and wardrobe.lounge.reading.wanted
		controls.buttons["read_sofa"].text = "Sit up" if reading else "Read"
		controls.mark("read_sofa",reading)
		controls.buttons["read_sofa"].disabled = sofa_pending or controls.buttons["sofa_liya"].disabled
		controls.sliders["side"].editable = not reading
		controls.sliders["lean"].editable = not reading
		if reading:
			controls.hint.text = "Sit up   Return to the seat     Space   Stand up     Drag to orbit"
		elif wardrobe.lounge.active:
			controls.hint.text = "Read   Lie down with a book     Space   Sit or stand     A / D   Shift weight     W / S   Change posture     Drag to orbit"
		var pos: int = roundi((sofa.side-.5)*(15.8 if wardrobe.lounge.active else 72.))
		controls.readout("side",sofa.side,"Middle" if pos==0 else ("%d L"%(-pos) if pos<0 else "%d R"%pos))
		controls.readout("lean",sofa.lean,"%d%%"%roundi(100.*sofa.lean))
		controls.readout("walk_speed",wardrobe.lounge.walk_speed,"%.2fx"%wardrobe.lounge.walk_speed)

func adjust(key: String, value: float) -> void:
	match key:
		"knees": wardrobe.lounge.sleep.knees = value
		"cover": wardrobe.lounge.sleep.adjust_cover(value)
		"fold": bed.blanket.set_fold(value)
		"size": bed.blanket.reach = .20+.50*value
		"side": sofa.side = value
		"lean": sofa.lean = value
		"walk_speed","roam_speed": wardrobe.lounge.walk_speed = clampf(value,.4,1.8)
		"turn": corner.chair.want_angle = corner.chair.angle+angle_difference(corner.chair.angle,(value*2.-1.)*PI)
		"tilt": corner.chair.want_tilt = value*RollingChair.MAX_TILT
		"lift": corner.chair.want_height = RollingChair.LIFT_MIN+value*RollingChair.LIFT_RANGE
		"arms": corner.chair.want_arms = RollingChair.ARM_MIN+value*RollingChair.ARM_RANGE
		"posture": sitter.lean = value
		"stance": sitter.spread = value
	refresh_controls()

func command(key: String) -> void:
	if key=="send_request":
		controls.submit(controls.request.text)
		return
	if mode=="bed" and (key in ["sleep","get_up"] or key.begins_with("rest_")):
		resume_walk = false
	if mode=="bed" and key.begins_with("rest_"):
		wardrobe.lounge.sitting = true
		wardrobe.lounge.sleep.choose(key.trim_prefix("rest_"))
		refresh_controls()
		return
	if key=="shorts" and mode=="wardrobe" and not wardrobe.changing():
		shorts_open = not shorts_open
		refresh_controls()
		update_view()
		return
	if key=="shorts_shelf" and shorts_open and not wardrobe.changing():
		shorts_shelf = not shorts_shelf
		eye.fov = 66.
		refresh_controls()
		update_view()
		return
	if key.begins_with("shorts_") and shorts_open and key.trim_prefix("shorts_").is_valid_int():
		if shorts_shelf:
			command("shorts_shelf")
		wardrobe.select_shorts(key.trim_prefix("shorts_").to_int())
		refresh_controls()
		return
	if key=="shoe_shelves" and shoes_open:
		shoe_preview = false
		eye.fov = 40.
		update_view()
		refresh_controls()
		return
	if key.begins_with("shoe_") and key.trim_prefix("shoe_").is_valid_int():
		fit_shoes(key.trim_prefix("shoe_").to_int())
		return
	if key.begins_with("view_"):
		choose_lens(key.trim_prefix("view_").to_int())
		return
	if key.begins_with("wear_"):
		shorts_open = false
		if mode!="wardrobe":
			outfit_on_arrival = key.trim_prefix("wear_")
			request_visit("wardrobe")
			return
		if shoes_open:
			toggle_shoes()
		if rack_open:
			toggle_rack()
		if makeup_open:
			toggle_makeup()
		if wardrobe.changing():
			eye.fov = 66.
		wardrobe.select_outfit(key.trim_prefix("wear_"))
		refresh_controls()
		return
	match key:
		"light","air","window": request_visit(key)
		"curtain_pull":
			requested_cover = 0. if curtains_closed else 1.
			request_visit("curtain")
		"rack": toggle_rack()
		"shoes": toggle_shoes()
		"makeup": toggle_makeup()
		"makeup_tier":
			if makeup_open:
				makeup_tier = (makeup_tier+1)%DressingRoom.MAKEUP_TIERS.size()
				makeup_pan = Vector2.ZERO
				update_view()
		"cabinet":
			if rack_open:
				dressing.set_doors(not dressing.doors_open)
		"walk","liya_walk","bed","sofa","blanket","chair","desk","writing","wardrobe":
			if key!=mode or key not in ["desk","chair","writing"]:
				show_furniture(key)
		"pc_seat":
			pc_seated = not pc_seated
			show_furniture("desk")
		"pc_demo":
			if pc_user.demo:
				pc_user.end_demo()
			else:
				pc_user.start_demo()
			refresh_controls()
		"pc_view":
			pc_view = ((pc_view+1)%3) as DeskView
			desk_view()
			update_view()
			refresh_controls()
		"sleep":
			wardrobe.lounge.sitting = true
			wardrobe.lounge.sleep.sleeping = not wardrobe.lounge.sleep.sleeping
		"get_up":
			wardrobe.lounge.sitting = not wardrobe.lounge.sitting
			wardrobe.lounge.sleep.sleeping = false
			if wardrobe.lounge.sitting:
				resume_walk = false
				next_visit = ""
		"guide_sofa": guide_sofa()
		"slide_door": request_pocket()
		"turn_outfit": wardrobe.turning += PI
		"twirl": wardrobe.request_twirl()
		"hood": wardrobe.toggle_hood()
		"hand_view":
			writing_view(not close_up)
			update_view()
		"replay":
			if writer.routine.finished:
				writer.replay()
			else:
				writer.routine.put_away()
		"my_diary": open_diary(false)
		"occupant":
			seat_liya = not seat_liya
			show_furniture("chair")
		"upright","relaxed","perch","ankles","side_sit","stretch":
			sitter.choose(key)
			chair_settings()
		"hands":
			sitter.hands = ((sitter.hands+1)%Sitter.Hands.size()) as Sitter.Hands
			chair_settings()
		"mirror":
			sitter.mirror = not sitter.mirror
			chair_settings()
		"ride":
			riding = not riding
			if corner.chair.occupied:
				sitter.actor.visible = not riding
			chair_gaze = Vector2.ZERO
			eye.fov = 65. if riding else (50. if corner.chair.occupied else 46.)
			update_view()
		"reset_chair":
			corner.chair.reset_chair()
			if corner.chair.occupied:
				sitter.reset()
			show_furniture("chair")
		"hide": controls.visible = not controls.visible
		"fold_start": bed.blanket.checkpoint()
		"pin": bed.blanket.keep_lift = not bed.blanket.keep_lift
		"drop","undo","reset":
			release_fabric()
			if key=="drop":
				bed.blanket.drop()
			elif key=="undo":
				bed.blanket.undo()
			else:
				bed.blanket.reset()
				bed.blanket.keep_lift = false
				bed.blanket.reach = .37
		"read_sofa":
			if not wardrobe.lounge.active:
				read_pending = true
				show_furniture("sofa_liya")
			else:
				wardrobe.lounge.sitting = true
				wardrobe.lounge.reading.wanted = not wardrobe.lounge.reading.wanted
		"sit","sofa_liya":
			if sofa_pending:
				return
			release_fabric()
			if wardrobe.lounge.active:
				if key=="sofa_liya" and wardrobe.tee.route.active:
					return
				wardrobe.lounge.sitting = not wardrobe.lounge.sitting
				if not wardrobe.lounge.sitting:
					wardrobe.lounge.reading.wanted = false
			elif key=="sofa_liya":
				show_furniture("sofa_liya")
			elif sofa.seated:
				sofa.stand()
			else:
				sofa.sit(sofa.side)
		"inspect":
			if sofa.seated:
				sofa.inspect = not sofa.inspect
		"reset_sofa":
			sofa.reset()
			wardrobe.lounge.walk_speed = 1.
			show_furniture("sofa")
	refresh_controls()

func shortcut(event: InputEventKey) -> void:
	if camera_available():
		if event.keycode==KEY_V:
			choose_lens((lens.mode+1)%WalkCamera.NAMES.size())
			return
		if event.keycode>=KEY_0 and event.keycode<=KEY_9:
			choose_lens(event.keycode-KEY_0)
			return
		if wardrobe.roam.active:
			match event.keycode:
				KEY_SPACE:
					if wardrobe.pull.active or wardrobe.hinge.active:
						return
					wardrobe.roam.cancel()
					wardrobe.request_jump()
					refresh_controls()
					return
				KEY_E:
					if viewer.position.x>1.6 and viewer.position.z> -2.60:
						request_pocket()
					else:
						request_main_door()
					return
				KEY_R:
					choose_lens(WalkCamera.View.AUTO)
					return
	if wardrobe.changing() and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]:
		wardrobe.end_change(event.keycode!=KEY_ESCAPE)
		eye.fov = 66.
		if event.keycode==KEY_ESCAPE:
			next_visit = ""
			after_draw = ""
			bed_pending = false
			sofa_pending = false
			read_pending = false
			controls.room_status("")
		finish_sofa_request()
		refresh_controls()
		update_view()
		return
	match event.keycode:
		KEY_F1: command("hide")
		KEY_B: show_furniture("blanket")
		KEY_F: show_furniture("sofa")
		KEY_SPACE:
			if rack_open or makeup_open or shoes_open or shorts_shelf:
				return
			if mode=="bed":
				command("sleep")
			elif mode=="sofa":
				command("sit")
			elif mode=="wardrobe" or (mode=="walk" and not exterior and wardrobe.active):
				wardrobe.request_jump()
		KEY_Z:
			if event.ctrl_pressed and mode=="blanket":
				command("undo")
		KEY_ESCAPE:
			if shorts_shelf:
				command("shorts_shelf")
			elif shorts_open:
				command("shorts")
			elif shoes_open:
				command("shoes")
			elif rack_open:
				command("rack")
			elif makeup_open:
				command("makeup")
			elif dragging_fabric:
				bed.blanket.cancel()
				release_fabric()
			elif mode=="bed" and wardrobe.lounge.sitting:
				command("get_up")
			elif sofa.seated or wardrobe.lounge.sitting:
				command("sit")
			else:
				show_furniture("walk")
		KEY_E:
			var center: Vector2 = get_viewport().get_visible_rect().get_center()
			if mode=="walk" and not exterior and ((viewer.position.x>2.39 and viewer.position.z> -2.60) or points_at_pocket(center,pick(center))):
				request_pocket()
			elif mode not in ["chair","wardrobe"]:
				toggle_door()
		KEY_R:
			if mode=="bed":
				angle_view = Vector2(1.17,.49)
				eye.fov = 52.
			elif mode=="blanket":
				command("reset")
				show_furniture("blanket")
			elif mode=="sofa":
				command("reset_sofa")
			elif mode=="chair":
				command("reset_chair")
			elif mode=="wardrobe":
				if shoes_open:
					command("shoes")
				elif rack_open:
					command("rack")
				elif makeup_open:
					command("makeup")
				eye.fov = 66.
				wardrobe.face_front()
			else:
				reset_view()
		KEY_L:
			toggle_roof_lights()
		KEY_C:
			var was_outside: bool = exterior
			show_furniture("walk")
			exterior = not was_outside
			eye.fov = 46. if exterior else START_FOV
			update_view()

func pull_side_chain(point: Vector3, drop: float = 0.) -> void:
	var current: float = requested_cover if wardrobe.draw.moving else smoothstep(0.,1.,gathering)
	var side: float = 1. if point.z>=Comfort.Cord.Z else -1.
	if absf(drop)<.032:
		var close: bool = side>0. if current>.001 and current<.999 else current<.5
		ask_for_curtains(1. if close else 0.)
	else:
		ask_for_curtains(current+side*drop/Comfort.Cord.TRAVEL)

func click_object(screen: Vector2) -> void:
	if mode=="wardrobe" and shorts_shelf:
		var pair: int = wardrobe.tee.bottoms.pick(eye,screen)
		if pair>=0:
			command("shorts_"+str(pair))
		return
	if mode=="wardrobe" and shoes_open:
		if not shoe_preview:
			var hit_pair: int = dressing.shoe_at(screen)
			if hit_pair>=0:
				fit_shoes(hit_pair)
		return
	if mode in ["chair","writing","bed"]:
		return
	var hit: Dictionary = pick(screen)
	if mode=="liya_walk" and hit.get("collider")==bed:
		show_furniture("bed")
		return
	if mode=="liya_walk" and hit.get("collider")==sofa:
		guide_sofa()
		return
	if mode in ["walk","liya_walk"] and points_at_pocket(screen,hit):
		request_pocket()
		return
	if mode in ["walk","liya_walk"] and hit.get("collider")==comfort.cord:
		pull_side_chain(hit.position)
		return
	if mode in ["walk","liya_walk","blanket"] and wall_control(hit):
		return
	var leaf: AnimatableBody3D = hit.get("collider") as AnimatableBody3D
	if leaf and mode in ["walk","wardrobe"] and leaf in dressing.cabinet_doors:
		if controls.buttons["wardrobe"].disabled:
			return
		if mode=="walk":
			show_furniture("wardrobe")
		if mode=="wardrobe":
			if not rack_open:
				toggle_rack()
			command("cabinet")
		return
	if mode in ["walk","wardrobe"] and hit.get("collider")==dressing:
		var at: Vector3 = hit.position
		if at.z< -1.98 and at.x>3.659 and at.x<4.467 and at.y>.43 and at.y<.84 and not controls.buttons["wardrobe"].disabled:
			if mode=="walk":
				show_furniture("wardrobe")
			if mode=="wardrobe" and not wardrobe.changing():
				if not shorts_open:
					command("shorts")
				command("shorts_shelf")
			return
		if at.z< -1.98 and at.x>2.59 and at.x<3.53 and at.y>.14 and at.y<.72 and not controls.buttons["wardrobe"].disabled:
			if mode=="walk":
				show_furniture("wardrobe")
			if mode=="wardrobe" and not shoes_open:
				command("shoes")
			return
		var item: String = ""
		if wardrobe.active and not wardrobe.tee.stored.is_empty() and hit.position.distance_to(Wardrobe.TeeChange.STOOL)<.314:
			item = wardrobe.tee.stored
		else:
			item = dressing.hanger_at(hit.position,screen)
		if not item.is_empty() and not controls.buttons["wardrobe"].disabled:
			if mode=="walk":
				show_furniture("wardrobe")
			command("wear_"+item)
		elif item.is_empty() and hit.position.x>4.52 and hit.position.z>.20 and not controls.buttons["wardrobe"].disabled:
			if mode=="walk":
				show_furniture("wardrobe")
			toggle_makeup(nearest_makeup_tier(hit.position.y))
			refresh_controls()
		return
	if wardrobe.active and hit.get("collider")==wardrobe.actor:
		if mode=="walk" and not wardrobe.draw.at_window:
			show_furniture("wardrobe")
		return
	if mode=="wardrobe":
		return
	if hit.get("collider")==pivot:
		request_main_door()
	elif hit.get("collider")==sofa and not (sofa.seated and not sofa.inspect):
		var contact: Vector3 = hit.position
		if wardrobe.lounge.active:
			wardrobe.lounge.sitting = true
		elif mode=="walk" and not controls.buttons["sofa_liya"].disabled:
			sofa.side = clampf(.5+(contact.x-SOFA_CENTER.x)/.42,0.,1.)
			show_furniture("sofa_liya")
		else:
			if mode!="sofa":
				show_furniture("sofa")
			sofa.sit(.5+(contact.x-SOFA_CENTER.x)/.72)
		refresh_controls()
	elif mode=="walk" and writer and writer.visible and hit.has("position") and writer.over_book(hit.position):
		show_furniture("writing")
	elif hit.get("collider")==computer and mode in ["walk","liya_walk"]:
		show_furniture("desk")
	elif hit.get("collider")==corner.chair and mode=="liya_walk":
		request_visit("chair")
	elif hit.get("collider")==bed and mode=="walk":
		show_furniture("blanket")
	elif mode in ["walk","liya_walk"] and hit.get("collider")==get_node("ShellCollision") and hit.position.x < -2.299:
		touch_window(screen,hit.position)
	elif mode=="walk" and hit.get("collider")==get_node("ShellCollision") and hit.position.y > 2.75:
		toggle_roof_lights()
	elif mode=="walk" and hit.has("collider"):
		# Only pick stationery through the open top. The drawer face and pull occlude it.
		if hit.collider==corner.drawers[0] and hit.normal.y>.9 and corner.travel[0]>=.99:
			var item: String = stationery_hit(screen)
			if not item.is_empty():
				open_diary(item=="Pen")
				return
		corner.interact(hit.collider)

func mouse_button(event: InputEventMouseButton) -> void:
	var button: int = event.button_index
	if button==MOUSE_BUTTON_LEFT and mode=="walk" and not exterior:
		if event.pressed:
			var hit: Dictionary = pick(event.position)
			if hit.get("collider")==comfort.cord:
				pulling_chain = true
				var normal: Vector3 = eye.project_ray_normal(event.position)
				chain_grab = hit.position
				if absf(normal.x)>.04:
					chain_grab = eye.position+normal*((Comfort.Cord.X-eye.position.x)/normal.x)
				return
		elif pulling_chain:
			pulling_chain = false
			var ray: Vector3 = eye.project_ray_normal(event.position)
			var drop: float = 0.
			if absf(ray.x)>.04:
				drop = chain_grab.y-eye.position.y-ray.y*(chain_grab.x-eye.position.x)/ray.x
			pull_side_chain(chain_grab,drop)
			return
	if button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		follow_draw = false
	if event.pressed and button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if rack_open:
			return
		var step: float = -1. if button==MOUSE_BUTTON_WHEEL_UP else 1.
		if camera_available() and (wardrobe.roam.active or lens.mode!=WalkCamera.View.AUTO):
			lens.zoom = clampf(lens.zoom+step*.08,.43,1.72)
		elif mode=="wardrobe" and shoes_open:
			eye.fov = clampf(eye.fov+step*3.,17.,50.)
		elif dragging_fabric:
			bed.wanted.y = clampf(bed.wanted.y-step*.055,-.60,.62) if bed.held=="Duvet" else clampf(bed.wanted.y-step*.015,-.062,.09)
		elif exterior:
			distance = clampf(distance+step*.47,6.8,14.)
		else:
			eye.fov = clampf(eye.fov+step*3.,14. if mode in ["walk","writing"] else 27.,78.)
		return
	if button not in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]:
		return
	if not event.pressed:
		if button==grab_button:
			release_fabric()
		elif button==MOUSE_BUTTON_LEFT and not drag and not exterior and not dragging_fabric:
			click_object(event.position)
		return
	if dragging_fabric:
		return
	if button==MOUSE_BUTTON_LEFT:
		mouse_start = event.position
		drag = false
	if exterior or mode in ["chair","wardrobe","liya_walk","bed"] or (button==MOUSE_BUTTON_LEFT and mode!="blanket"):
		return
	var hit: Dictionary = pick(event.position)
	if mode=="walk" and hit.get("collider")==corner.chair:
		if writer and writer.visible:
			show_furniture("writing")
			return
		moving_chair = true
		grab_button = button
		grabbed_height = hit.position.y
		grabbed_offset = corner.chair.global_position-hit.position
		chair_target = corner.chair.global_position
		return
	if hit.get("collider")==sofa:
		if sofa.press(hit.position):
			grab_button = button
		return
	if hit.get("collider")==pivot or points_at_pocket(event.position,hit):
		return
	dragging_fabric = bed.grab(eye,event.position)
	if dragging_fabric:
		grab_button = button
		drag = true

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and controls.visible and mode!="diary":
		if event.keycode==KEY_ESCAPE and (controls.request.has_focus() or controls.speech.pid!=-1):
			controls.stop_listening()
			controls.request.release_focus()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_ENTER and not controls.request.has_focus() and mode!="desk" and not wardrobe.changing() and controls.request.editable:
			controls.request.grab_focus()
			get_viewport().set_input_as_handled()
			return
	# Releases over the overlay must end a world drag as well.
	if pulling_chain and event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		mouse_button(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index==grab_button:
		release_fabric()
		drag = true

func desk_view() -> void:
	if pc_user:
		angle_view = [Vector2(-2.16,.36),Vector2(-2.98,1.30),Vector2(-PI,.056)][pc_view]
		eye.fov = [47.,36.,64.][pc_view]
	else:
		angle_view = Vector2(-2.937,.37)
		eye.fov = 49.

func desk_input(event: InputEvent) -> void:
	if pc_user and pc_user.demo and ((event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT)):
		pc_user.end_demo()
		refresh_controls()
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_ESCAPE,KEY_F1]:
			if not event.echo:
				shortcut(event)
		else:
			computer.type_key(event)
	elif event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			angle_view.x = clampf(angle_view.x-event.relative.x*.004,-4.82 if pc_user else -4.13,-1.24 if pc_user else -2.03)
			angle_view.y = clampf(angle_view.y+event.relative.y*.004,.035,1.46)
			update_view()
		elif not pc_user or not pc_user.demo:
			computer.move_pointer(eye,event.position)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				computer.click(eye,event.position)
			MOUSE_BUTTON_RIGHT:
				if not pc_user or not pc_user.demo:
					computer.press_button(1)
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				var step: float = -1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.
				if pc_user:
					if not pc_user.demo:
						pc_user.scroll(step)
				else:
					computer.wheel.rotate_x(step*.41)
				eye.fov = clampf(eye.fov+step*3.,24.,64.)

func _unhandled_input(event: InputEvent) -> void:
	if review or mode=="diary" or (event is InputEventKey and controls.request.has_focus()):
		return
	if mode=="desk":
		desk_input(event)
		return
	if wardrobe.changing() and event is InputEventMouse:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		shortcut(event)
	elif event is InputEventMouseButton:
		mouse_button(event)
	elif event is InputEventMouseMotion and pulling_chain:
		return
	elif event is InputEventMouseMotion and moving_chair:
		drag_chair(event.position)
	elif event is InputEventMouseMotion and sofa.pushing:
		var hit: Dictionary = pick(event.position)
		if hit.get("collider")==sofa:
			sofa.press(hit.position)
	elif event is InputEventMouseMotion and dragging_fabric:
		bed.tug(eye,event.relative,grab_button==MOUSE_BUTTON_LEFT or event.shift_pressed)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		drag = drag or event.position.distance_to(mouse_start)>3.
		if drag:
			follow_draw = false
			if camera_available() and (wardrobe.roam.active or lens.mode!=WalkCamera.View.AUTO):
				if wardrobe.roam.active and lens.mode==WalkCamera.View.EYES:
					wardrobe.roam.mouse_turn = clampf(wardrobe.roam.mouse_turn-event.relative.x*.005,-PI,PI)
				else:
					lens.pan.x -= event.relative.x*.005
				lens.pan.y = clampf(lens.pan.y+event.relative.y*.004,-1.45,1.45)
			elif exterior:
				orbit.x -= event.relative.x*.005
				orbit.y = clampf(orbit.y+event.relative.y*.004,.02,1.42)
			elif mode=="walk":
				yaw -= event.relative.x*.0034
				pitch = clampf(pitch-event.relative.y*.0034,-1.49,1.49)
			elif mode=="wardrobe":
				if shoes_open and shoe_preview:
					shoe_orbit.x -= event.relative.x*.006
					shoe_orbit.y = clampf(shoe_orbit.y+event.relative.y*.004,.035,1.1)
				elif shoes_open:
					shoe_pan = (shoe_pan+Vector2(-event.relative.x,event.relative.y)*.0011).clamp(Vector2(-.32,-.16),Vector2(.32,.16))
				elif makeup_open:
					makeup_pan.x = clampf(makeup_pan.x-event.relative.x*.0018,-.28,.26)
					makeup_pan.y = clampf(makeup_pan.y+event.relative.y*.0022,-1.10,1.10)
				elif not rack_open and not shorts_shelf:
					wardrobe.drag_turn(-event.relative.x*.008)
			elif mode=="writing":
				angle_view.x = clampf(angle_view.x-event.relative.x*.005,-1.52 if close_up else .55,.45 if close_up else 2.18)
				angle_view.y = clampf(angle_view.y+event.relative.y*.004,.64 if close_up else .08,1.34)
			elif mode=="chair":
				if riding:
					chair_gaze = (chair_gaze-event.relative*.004).clamp(Vector2(-1.65,-1.36),Vector2(1.65,1.36))
				else:
					angle_view.x -= event.relative.x*.005
					angle_view.y = clampf(angle_view.y+event.relative.y*.004,-.10,1.41)
			elif mode=="bed":
				angle_view.x = clampf(angle_view.x-event.relative.x*.005,-1.81,2.32)
				angle_view.y = clampf(angle_view.y+event.relative.y*.004,.11,1.48)
			elif sofa.seated and not sofa.inspect:
				sofa.gaze = (sofa.gaze-event.relative*.004).clamp(Vector2(-1.58,-1.3),Vector2(1.58,1.22))
			else:
				var low: float = -.46 if mode=="blanket" else 1.52
				var high: float = 1.97 if mode=="blanket" else 3.41
				angle_view.x = clampf(angle_view.x-event.relative.x*.005,low,high)
				angle_view.y = clampf(angle_view.y+event.relative.y*.004,.10,1.43)

func _physics_process(dt: float) -> void:
	transfer.restore(writer)
	dressing.advance_doors(dt)
	if sofa_review:
		review_sofa(dt)
	elif review:
		review_shot(dt)
	elif not exterior:
		var axes: Vector2 = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).limit_length(1.)
		if controls.request.has_focus():
			axes = Vector2.ZERO
		if transfer.busy():
			corner.chair.direction = Vector3.ZERO
		elif wardrobe.roam.active:
			walk_input(axes,Input.is_physical_key_pressed(KEY_SHIFT),dt)
		elif mode=="walk":
			if not axes.is_zero_approx():
				follow_draw = false
			var target: Vector3 = Vector3(axes.x,0.,axes.y).rotated(Vector3.UP,yaw)*1.7
			viewer.velocity = viewer.velocity.move_toward(target,dt*6.2)
			viewer.move_and_slide()
		elif mode=="chair":
			chair_input(axes)
		elif mode=="sofa" and not wardrobe.lounge.reading.wanted and not axes.is_zero_approx():
			sofa.side = clampf(sofa.side+axes.x*dt*.68,0.,1.)
			sofa.lean = clampf(sofa.lean+axes.y*dt*.84,0.,1.)
			refresh_controls()
	advance_door(dt)
	extension.boards.set_shader_parameter("visitor",Vector2(wardrobe.position.x,wardrobe.position.z) if wardrobe.roam.active else Vector2(100.,100.))
	advance_clock(dt)
	comfort.advance(dt)
	materials["Voile"].set_shader_parameter("airflow",comfort.breeze)
	if status_seconds>0. and controls.speech.pid==-1:
		status_seconds = maxf(0.,status_seconds-dt)
		if status_seconds==0.:
			controls.room_status("")
	if mode!="chair":
		corner.chair.direction = (chair_target-corner.chair.global_position)*5. if moving_chair else Vector3.ZERO
	if corner.writing and mode=="diary":
		corner.paused = true
	corner.advance(dt,viewer.global_position if mode in ["walk","liya_walk"] or not corner.writing else START,RADIUS)
	if transfer.phase in [Transfer.Phase.TURN_IN,Transfer.Phase.TURN_OUT]:
		advance_transfer(dt)
	if corner.chair.occupied:
		sitter.advance(dt)
	if wardrobe.active:
		var dressing_before: bool = wardrobe.changing()
		var drawing_before: bool = wardrobe.draw.moving
		wardrobe.advance(dt)
		if wardrobe.reach.active():
			apply_reach()
		if resume_walk and wardrobe.lounge.active and wardrobe.lounge.time<=0. and not wardrobe.tee.route.active:
			start_roaming()
		# Retain the shadows of the slippers where they were set down.
		if wardrobe.draw.at_window or wardrobe.roam.active or (wardrobe.lounge.active and wardrobe.lounge.reading.worn.is_empty()):
			sitter.shade_feet()
		if (wardrobe.lounge.active or wardrobe.roam.active) and wardrobe.choice=="WeddingDress":
			materials["Floor"].set_shader_parameter("train_shadow",wardrobe.lounge.train_shadow)
		if drawing_before and not wardrobe.draw.moving and not is_equal_approx(curtain_goal,requested_cover):
			start_draw()
		if dressing_before and not wardrobe.changing():
			eye.fov = 66.
			finish_sofa_request()
			refresh_controls()
		if (dressing_before and not wardrobe.changing()) or (drawing_before and not wardrobe.draw.moving):
			if not after_draw.is_empty():
				if next_visit.is_empty():
					next_visit = after_draw
				after_draw = ""
			continue_visit()
	advance_window(dt)
	if pc_user:
		var demo_before: bool = pc_user.demo
		pc_user.advance(dt)
		if demo_before!=pc_user.demo:
			refresh_controls()
	elif writer and writer.visible and mode!="diary":
		advance_writing(dt)
	if transfer.busy() and transfer.phase not in [Transfer.Phase.TURN_IN,Transfer.Phase.TURN_OUT]:
		advance_transfer(dt)
	if wardrobe.at_desk or transfer.phase==Transfer.Phase.RISE:
		wardrobe.desk_clothes(dt,transfer.phase in [Transfer.Phase.SIT,Transfer.Phase.RISE],corner.chair.seat.to_global(Vector3(.0,.494,.246)))
	if mode=="chair":
		chair_settings()
	if not next_visit.is_empty() and not resume_walk and wardrobe.active:
		continue_visit()
	bed.settle(dt,dragging_fabric)
	sofa.advance(dt)
	if not review:
		update_view()

func advance_writing(dt: float) -> void:
	writer.advance(dt)
	var done: bool = writer.routine.finished
	var busy: bool = writer.routine.returning and not done
	var action: Button = controls.buttons["replay"]
	action.disabled = busy
	action.text = "Putting away…" if busy else ("Replay" if done else "Put away")
	if done and not after_writing.is_empty():
		show_furniture(after_writing,true)
	elif done and not next_visit.is_empty():
		continue_visit()

func review_shot(dt: float) -> void:
	elapsed += dt
	var t: float = elapsed
	var start: Vector3 = BED_VIEW+Vector3.UP*1.51
	var wide: Vector3 = start+Vector3.FORWARD.rotated(Vector3.RIGHT,-.266).rotated(Vector3.UP,.505)*3.4
	var near: float = smoothstep(.75,6.,t)
	var scan: float = smoothstep(6.25,11.8,t)
	var arc: float = smoothstep(11.8,16.8,t)
	var back: float = smoothstep(16.8,20.5,t)
	var from: Vector3 = start.lerp(Vector3(-.76,1.59,-1.569),near)
	from.x += .56*sin(near*PI)
	from.y -= .156*sin(near*PI)
	var aim: Vector3 = wide.lerp(Vector3(-.946,.67,-2.043),near)
	from = from.lerp(Vector3(.11,1.06,.29),scan)
	aim = aim.lerp(Vector3(-.52,.515,-.69),scan)
	from = from.lerp(Vector3(-1.63,1.21,1.04),arc)
	aim = aim.lerp(Vector3(-.85,.53,-1.36),arc)
	eye.position = from.lerp(start,back)
	eye.look_at(aim.lerp(wide,back))
	eye.fov = lerpf(49.,41.,near*(1.-arc))
	if t>=5.25 and t<6.17:
		if not dragging_fabric:
			bed.grab(eye,eye.unproject_position(BED_CENTER+Vector3(.12,.717,-.681)))
			dragging_fabric = bed.held=="Pillow"
		bed.wanted = Vector3.DOWN*.062*smoothstep(5.25,5.88,t)
	elif t>=8.85 and t<9.96:
		if not dragging_fabric:
			bed.grab(eye,eye.unproject_position(BED_CENTER+Vector3(.26,.619,.24)))
			dragging_fabric = bed.held=="Duvet"
		bed.wanted = Vector3(.035,.192,.014)*smoothstep(8.85,9.53,t)
	elif dragging_fabric:
		release_fabric()
	if t>=20.85:
		print("Bedroom walkthrough complete")
		get_tree().quit()

func review_sofa(dt: float) -> void:
	elapsed += dt
	var t: float = elapsed
	var start: Vector3 = Vector3(-.17,1.51,.114)
	var close: float = smoothstep(.8,4.1,t)
	var slide: float = smoothstep(4.25,8.85,t)
	var return_view: float = smoothstep(9.,13.,t)
	var pos: Vector3 = start.lerp(Vector3(-1.33,.974,.94),close)
	var aim: Vector3 = SOFA_CENTER+Vector3(0.,.47,0.)
	var focus: Vector3 = aim.lerp(SOFA_CENTER+Vector3(-.098,.56,-.045),close)
	pos = pos.lerp(Vector3(-.307,.625,1.187),slide)
	focus = focus.lerp(SOFA_CENTER+Vector3(.237,.431,-.17),slide)
	eye.position = pos.lerp(start,return_view)
	eye.look_at(focus.lerp(aim,return_view))
	eye.fov = 41.
	if t>=5.31 and t<5.93:
		sofa.press(SOFA_CENTER+Vector3(.116,.446,-.183))
	else:
		sofa.pushing = false
	if t>=13.25:
		get_tree().quit()
