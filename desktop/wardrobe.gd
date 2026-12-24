extends Node3D
## One existing avatar moves between the writing, chair and fitting views.
const Writer = preload("res://diary_writer.gd")
const Room = preload("res://dressing_room.gd")
const Footwear = preload("res://wardrobe_footwear.gd")
var footwear: Footwear = Footwear.new()
const Gown = preload("res://skirt_motion.gd")
const Jump = preload("res://wardrobe_jump.gd")
const TeeChange = preload("res://tee_change.gd")
const PATTERNS: PackedScene = preload("res://outfits.glb")
const NAMES: Dictionary[String,String] = {
	"Original":"Original", "Hoodie":"Bunny hoodie", "CatTee":"Kitten tee",
	"SailorTop":"Sailor blouse", "KnitDress":"Honey knit", "Sundress":"Mint floral",
	"LilacDress":"Lilac check", "WeddingDress":"Ivory lace", "SwimDress":"Sky ruffles",
	"Swimsuit":"Coral swimsuit", "StrawberryDress":"Strawberry", "StarryDress":"Midnight",
	"RoseSet":"Lavender daisy"
}
const FITTED_BOTTOMS: Array[String] = ["Swimsuit","RoseSet"]
# Hem movement relative to the original sweater. A ribbed waistband
# holds the hoodie closer than a plain jersey edge.
const TOPS: Dictionary[String,float] = {"Hoodie":.82,"CatTee":1.19,"SailorTop":1.02}
const CENTER: Vector3 = TeeChange.Shorts.HOME
const FRONT: float = 1.84
const Draw = preload("res://curtain_action.gd")
var draw: Draw = Draw.new()
const Lounge = preload("res://sofa_action.gd")
var lounge: Lounge = Lounge.new()
const RoomWalk = preload("res://room_walk.gd")
var roam: RoomWalk = RoomWalk.new()
const PocketPull = preload("res://pocket_pull.gd")
var pull: PocketPull = PocketPull.new()
const HingeReach = preload("res://hinge_reach.gd")
var hinge: HingeReach = HingeReach.new()
const RoomReach = preload("res://room_reach.gd")
var reach: RoomReach = RoomReach.new()
const Footfalls = preload("res://footfalls.gd")
var footsteps: Footfalls = Footfalls.new()
const WalkGestures = preload("res://walk_gestures.gd")
var gestures: WalkGestures = WalkGestures.new()
const TORSO_BINDS: int = 20
var choice: String = "Sundress"
var satin_index: int = 0
var hood_up: bool = true
var active: bool = false
var at_desk: bool = false
var actor: Writer.Actor
var studio: Room
var library: Node3D
var garment: MeshInstance3D
var cuts: Dictionary[String,ArrayMesh] = {}
var fabrics: Dictionary[String,ShaderMaterial] = {}
var yaw: float = FRONT
var turning: float = FRONT
var headings: Array[float] = [FRONT,FRONT]
var swing: int = -1
var stride_from: float
var stride_to: float
var stride_time: float
var pivot_start: float
var pivot_entry: float
var pivot_exit: float
var lead: float = 0.
var travel_velocity: Vector3
var inertia: Vector3
var turn_follow: float
var settle: float
var shift: float = 0.
var pelvis: Vector3 = Vector3.ZERO
var walk_height: float = INF
var drape: Vector3 = Vector3.ZERO
var hem_twist: float = 0.
var twist_speed: float = 0.
var flourish: float = 0.
var beat: float = 0.
var spin_time: float = -1.
var spin_start: float = FRONT
var queued: bool = false
var interrupted: bool = false
var gown: Gown = Gown.new()
var jump: Jump = Jump.new()
var tee: TeeChange
var saved_set: int = 0
var saved_pair: int = 0
var shorts_mesh: MeshInstance3D
var shorts_surface: int = -1
var shorts_original: Material
var hidden_shorts: ShaderMaterial
var skin_materials: Array[ShaderMaterial] = []

func _init() -> void:
	add_child(footsteps)
	add_child(draw)
	add_child(lounge)
	add_child(pull)
	add_child(hinge)
	add_child(reach)

func hide_shorts(hide_it: bool) -> void:
	if tee and tee.bottoms.panels:
		tee.bottoms.show_fit(not hide_it)
	if shorts_mesh and shorts_surface >= 0:
		shorts_mesh.set_surface_override_material(shorts_surface, hidden_shorts if hide_it else shorts_original)
	for mat: ShaderMaterial in skin_materials:
		mat.set_shader_parameter("swimwear", hide_it)

func setup(source: Writer, room: Room) -> void:
	studio = room
	actor = source.actor
	footwear.bind(actor)
	tee = TeeChange.new()
	add_child(tee)
	position = CENTER
	var blank: Shader = Shader.new()
	blank.code = "shader_type spatial;\nvoid fragment() { discard; }\n"
	hidden_shorts = ShaderMaterial.new()
	hidden_shorts.shader = blank
	skin_materials.clear()
	for mesh: MeshInstance3D in actor.rig.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == "Body":
			for i: int in mesh.mesh.get_surface_count():
				var src: Material = mesh.mesh.surface_get_material(i)
				if src and ("Onepiece" in src.resource_name or "Bottoms" in src.resource_name):
					shorts_mesh = mesh
					shorts_surface = i
					shorts_original = mesh.get_surface_override_material(i)
				elif src and "Body_00_SKIN" in src.resource_name:
					var sm: ShaderMaterial = mesh.get_surface_override_material(i) as ShaderMaterial
					if sm:
						skin_materials.append(sm)
	library = PATTERNS.instantiate() as Node3D
	add_child(library)
	library.hide()
	var skin: Skin = Skin.new()
	for index: int in TORSO_BINDS:
		var id: int = actor.motion.bones[index]
		skin.add_named_bind(actor.rig.get_bone_name(id),actor.rig.get_bone_global_rest(id).affine_inverse())
	# The original sweater is already skinned to the secondary chains. The
	# generated garments need the same attachment points in their own skin.
	actor.hem.chest.bind(actor.rig)
	if actor.hem.chest.tips.size()==2:
		for tip: int in actor.hem.chest.tips:
			skin.add_named_bind(actor.rig.get_bone_name(tip),actor.rig.get_bone_global_rest(tip).affine_inverse())
	garment = MeshInstance3D.new()
	garment.name = "Worn"
	garment.skin = skin
	garment.skeleton = NodePath("..")
	actor.rig.add_child(garment)
	garment.extra_cull_margin = .32
	garment.hide()
	tee.bottoms.build(shorts_mesh,shorts_surface,studio,actor.body_skin)

static func with_shorts(key: String) -> bool:
	return key=="Original" or key in TOPS

static func torso_weight(p: Vector3) -> float:
	# Share this falloff between every panel, trim and shoulder insert.
	# The strap crest, side seams, back, sleeves and waist remain anchored.
	var height: float = smoothstep(1.062,1.147,p.y)*(1.-smoothstep(1.176,1.241,p.y))
	var front: float = smoothstep(.024,.094,-p.z)
	return height*front*(1.-smoothstep(.086,.140,absf(p.x)))

func tailor(key: String) -> ArrayMesh:
	var variant_key: String = "HoodieFolded" if key=="Hoodie" and not hood_up else key
	if cuts.has(variant_key):
		return cuts[variant_key]
	var pattern: MeshInstance3D = library.get_node(key) as MeshInstance3D
	var secondary: bool = garment.skin.get_bind_count()==TORSO_BINDS+2
	var cut: ArrayMesh = ArrayMesh.new()
	for i: int in pattern.mesh.get_surface_count():
		var fabric: String = pattern.mesh.surface_get_material(i).resource_name
		var hood: bool = fabric in ["HoodShell","HoodPink","HoodLining"]
		if (hood and not hood_up) or (fabric=="HoodDown" and hood_up):
			continue
		if not fabrics.has(fabric):
			fabrics[fabric] = studio.garment_surface(fabric)
			fabrics[fabric].set_shader_parameter("worn",true)
		var arrays: Array = pattern.mesh.surface_get_arrays(i)
		var ease: float = preload("res://hip_fit.gd").TOP_EASE if key in TOPS else 1.
		preload("res://hip_fit.gd").apply(arrays,key not in FITTED_BOTTOMS,ease)
		if Gown.CUTS.has(key) and fabric!="ArmInsert":
			gown.bind_panel(key,arrays,fabrics[fabric])
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var binds: PackedInt32Array = PackedInt32Array()
		var weights: PackedFloat32Array = PackedFloat32Array()
		binds.resize(vertices.size()*4)
		weights.resize(vertices.size()*4)
		for j: int in vertices.size():
			var p: Vector3 = vertices[j]
			var first: int = 0
			var second: int = 1
			var blend: float = smoothstep(.90,.995,p.y)
			if key in FITTED_BOTTOMS and p.y<.90:
				# The two elastic bindings follow their own thighs. Share
				# the weight with the pelvis across the central seam.
				second = 6 if p.x<0. else 13
				var side: float = smoothstep(.018,.145,absf(p.x))
				var low: float = 1.-smoothstep(.774+.022*side,.858+.042*side,p.y)
				blend = low*smoothstep(0.,.012+.062*smoothstep(.775,.85,p.y),absf(p.x))
			elif hood:
				# The neck opening stays on the torso as the crown follows the head.
				first = 3
				second = 5
				blend = smoothstep(1.272,1.397,p.y)
			elif colors[j].g>.5:
				var arm: int = 10 if p.x<0. else 17
				if absf(p.x)<.20:
					first = 3
					second = arm
					# The shoulder cap under the straps shares the torso's
					# weights until the outer edge of the widest ribbon.
					blend = smoothstep(.094,.151,absf(p.x))
				else:
					first = arm
					second = arm+1
					blend = smoothstep(.281,.378,absf(p.x))
			elif p.y>=1.112:
				first = 2
				second = 3
				blend = smoothstep(1.112,1.204,p.y)
			elif p.y>=.995:
				first = 1
				second = 2
				blend = smoothstep(.995,1.112,p.y)
			var response: float = 0.
			if secondary and not hood and colors[j].g<.5 and p.z<-.024 and p.y>1.062 and p.y<1.241:
				response = torso_weight(p)
				var right: float = smoothstep(-.042,.042,p.x)
				binds[4*j+2] = TORSO_BINDS
				binds[4*j+3] = TORSO_BINDS+1
				weights[4*j+2] = response*(1.-right)
				weights[4*j+3] = response*right
			binds[4*j] = first
			binds[4*j+1] = second
			weights[4*j] = (1.-response)*(1.-blend)
			weights[4*j+1] = (1.-response)*blend
		arrays[Mesh.ARRAY_BONES] = binds
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		if key=="RoseSet":
			# Cabinet trim and jersey need the same reference even when
			# the legs are bent and the pelvis is below the knees.
			var bind: PackedVector2Array = PackedVector2Array()
			for p: Vector3 in vertices:
				bind.append(Vector2(p.x,p.y))
			arrays[Mesh.ARRAY_TEX_UV2] = bind
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		cut.surface_set_material(cut.get_surface_count()-1,fabrics[fabric])
	cuts[variant_key] = cut
	return cut

func raised() -> bool:
	return (active or at_desk) and choice=="Hoodie" and hood_up

func tuck_hair() -> void:
	if not raised() or not actor.hair_motion.material:
		return
	var head: int = actor.motion.bones[5]
	var rig: Skeleton3D = actor.rig
	var to_rest: Transform3D = rig.get_bone_global_rest(head)*rig.get_bone_global_pose(head).affine_inverse()
	actor.hair_motion.material.set_shader_parameter("to_rest_head",to_rest)

func toggle_hood() -> void:
	if active and choice=="Hoodie":
		hood_up = not hood_up
		wear(choice)

func can_twirl() -> bool:
	return (active or at_desk) and not changing() and Gown.CUTS.has(choice)

func changing() -> bool:
	return tee!=null and tee.running

func select_shorts(index: int) -> void:
	if not active or changing() or index<0 or index>=TeeChange.Shorts.TITLES.size():
		return
	if not with_shorts(choice):
		# Start from the folded pair and put on a matching top as usual.
		select_outfit("Original")
		tee.bottoms.selected = index
		tee.bottoms.park(true)
		tee.bottoms.pending = true
		return
	if tee.bottoms.selected==index:
		return
	saved_set = satin_index
	saved_pair = tee.bottoms.selected
	tee.bottoms.prepare_base(garment,tailor("RoseSet"),satin_index)
	tee.start_shorts(actor,studio,garment,choice,index)
	drag_turn(0.)
	jump.pending = false
	turning = yaw+angle_difference(yaw,tee.goal_yaw(FRONT))

func select_outfit(key: String) -> void:
	if changing():
		end_change(false)
	var variant: int = Room.SET_IDS.find(key)
	var destination: String = "RoseSet" if variant>=0 else key
	if not active or choice==destination or not NAMES.has(destination):
		wear(key)
		return
	saved_set = satin_index
	saved_pair = tee.bottoms.selected
	if variant>=0:
		satin_index = variant
	key = destination
	var cut: Mesh = shorts_mesh.mesh if key=="Original" else tailor(key)
	tee.prepare(actor,studio,garment,shorts_mesh,key,cut,CENTER,FRONT)
	drag_turn(0.)
	jump.pending = false
	tee.start(choice,Room.SET_IDS[saved_set])
	tee.bottoms.pending = with_shorts(choice)!=with_shorts(key)
	tee.bottoms.putting_on = with_shorts(key)
	turning = yaw+angle_difference(yaw,tee.goal_yaw(FRONT))

func end_change(complete: bool, in_tick: bool = false) -> void:
	if not changing():
		return
	for side: int in 2:
		footwear.leave_on_rug(actor,studio,side,false)
	if tee.bottoms.swapping:
		tee.bottoms.finish_exchange(complete)
	tee.finish()
	if not complete:
		satin_index = saved_set
		tee.bottoms.selected = saved_pair
	position = CENTER
	yaw = FRONT
	turning = FRONT
	rotation.y = yaw
	headings.fill(yaw)
	spin_time = -1.
	interrupted = false
	queued = false
	swing = -1
	lead = 0.
	flourish = 0.
	jump.reset()
	wear(tee.target if complete else tee.previous)
	# An interrupt can happen between ticks with a foot still in the air.
	# Rebuild both ankle goals and palms in the restored mirror frame now.
	if not in_tick:
		advance(1./60.)

func wear(key: String) -> void:
	var variant: int = Room.SET_IDS.find(key)
	if variant>=0:
		satin_index = variant
		key = "RoseSet"
	if not NAMES.has(key):
		return
	if tee and not changing() and key!=tee.target:
		tee.clear_stool()
	var change_cut: bool = choice!=key or not garment or not garment.visible
	if change_cut:
		reset_drape()
	choice = key
	if not active:
		return
	if not can_twirl():
		queued = false
		if spin_time>=0.:
			drag_turn(0.)
	elif change_cut:
		gown.fit(key)
	studio.rug.set_shader_parameter("skirt_radius",.426 if key=="WeddingDress" else 0.)
	var changed: bool = key!="Original"
	if changed:
		garment.mesh = tailor(key)
		if key=="RoseSet":
			for fabric: String in ["RoseJersey","RoseBand","RoseBinding"]:
				Room.dye_set(fabrics[fabric],satin_index)
	garment.visible = changed
	if change_cut:
		hem_twist = 0.
		twist_speed = 0.
		drape = Vector3.ZERO
		if TOPS.has(key):
			update_top(0.,0.)
	if actor.hair_motion.material:
		actor.hair_motion.material.set_shader_parameter("hood_up",raised())
	tuck_hair()
	actor.hem.sweater.set_shader_parameter("replaced",changed)
	actor.hem.chest.supported = key=="RoseSet"
	hide_shorts(not with_shorts(key))
	if not changing():
		tee.bottoms.park(not with_shorts(key))
	studio.show_on_rail(Room.SET_IDS[satin_index] if key=="RoseSet" else key,tee.stored)

func reset_drape() -> void:
	gestures.reset()
	if actor and actor.body_skin:
		actor.body_skin.set_shader_parameter("skirt_cover",0.)
	if Gown.CUTS.has(choice) and garment and garment.mesh:
		for i: int in garment.mesh.get_surface_count():
			var panel: ShaderMaterial = garment.mesh.surface_get_material(i) as ShaderMaterial
			panel.set_shader_parameter("lap_pose",Vector4.ZERO)
			panel.set_shader_parameter("reading_pose",0.)
			panel.set_shader_parameter("reading_tuck",0.)

func leave_lounge() -> void:
	reset_drape()
	lounge.finish()
	actor.seated_shorts(false)
	tee.route.clear()

func occupy(source: Writer, on: bool, keep_outfit: bool = false) -> void:
	if active==on:
		return
	pull.reset()
	end_change(false)
	if draw.at_window or lounge.active:
		draw.tint(Vector3.ONE)
	if lounge.active:
		leave_lounge()
	draw.moving = false
	draw.at_window = false
	tee.route.clear()
	position = CENTER
	active = on
	at_desk = not on and keep_outfit
	gown.reset()
	jump.reset()
	studio.rug.set_shader_parameter("jump_clearance",0.)
	spin_time = -1.
	beat = 0.
	pivot_exit = 0.
	travel_velocity = Vector3.ZERO
	inertia = Vector3.ZERO
	turn_follow = 0.
	settle = 0.
	flourish = 0.
	queued = false
	interrupted = false
	studio.shoe_shadows(on)
	actor.hem.chest.reset(actor.rig)
	actor.hem.chest.supported = false
	actor.rotation = Vector3.ZERO
	actor.legs.resting = false
	actor.legs.last_points.clear()
	actor.greeting = 0.
	actor.desk_weight = 0. if on else 1.
	if actor.source_hair:
		actor.hair_motion.writing = not on
	if not on and not at_desk and actor.hair_motion.material:
		actor.hair_motion.material.set_shader_parameter("hood_up",false)
	actor.motion.state = ""
	actor.motion.change("rest" if on else "chair")
	actor.motion.floor_offset = 0.
	actor.rig.position = Vector3.ZERO
	if on:
		actor.reparent(self,false)
		actor.position = Vector3.ZERO
		actor.collision_layer = 1
		turning = FRONT
		yaw = FRONT
		headings.fill(FRONT)
		swing = -1
		lead = 0.
		shift = 0.
		rotation.y = yaw
		wear(choice)
		advance(.016)
	else:
		actor.collision_layer = 0
		actor.reparent(source,false)
		actor.position = Vector3(0.,0.,.473)
		if at_desk:
			lounge.rig = actor.rig
			lounge.motion = actor.motion
			lounge.doorway = 0.
			lounge.time = Lounge.SETTLED
			actor.hem.chest.supported = choice=="RoseSet"
			return
		actor.hem.sweater.set_shader_parameter("replaced",false)
		hide_shorts(false)
		garment.hide()
		tee.clear_stool()
		tee.bottoms.park(false)
		studio.show_on_rail("")

func sit_on_sofa(seat: Lounge.Sofa, start: Vector3, face: float, bed: Lounge.Rest.Linen = null) -> void:
	draw.collect_finishes(actor,garment)
	lounge.begin(actor,seat,tee.route,start,face,pull,bed)
	lounge.skirt = Gown.CUTS.has(choice)
	lounge.sleep.layer.skirt = lounge.skirt
	lounge.sleep.long_sleeves = choice in ["Original","Hoodie","KnitDress"]
	actor.seated_shorts(with_shorts(choice))
	position = start
	yaw = tee.route.yaw
	turning = yaw
	headings.assign(tee.route.headings)
	rotation.y = yaw
	advance(0.)

func pull_curtain(cord: Draw.Cord, closed: float, wanted: float) -> void:
	jump.reset()
	if not draw.at_window:
		draw.collect_finishes(actor,garment)
	swing = -1
	draw.begin(actor,tee.route,cord,closed,wanted)
	position = draw.origin+tee.route.offset
	yaw = tee.route.yaw
	turning = yaw
	headings.assign(tee.route.headings)
	rotation.y = yaw

func request_jump() -> void:
	if draw.moving:
		return
	if not active or changing() or jump.active() or jump.pending:
		return
	# Finish the current footfall and bring both shoes down before loading.
	drag_turn(0.)
	turning = yaw
	jump.pending = true

func request_twirl() -> void:
	if can_twirl() and spin_time<0.:
		queued = true

func drag_turn(delta: float) -> void:
	queued = false
	if spin_time>=0. and not interrupted:
		interrupted = true
		turning = yaw
	turning = clampf(turning+delta,yaw-PI,yaw+PI)

func face_front() -> void:
	queued = false
	interrupted = spin_time>=0.
	turning = yaw+angle_difference(yaw,FRONT)

func facing(step: float) -> float:
	# Integrate a trapezoidal speed curve. The torso passes smoothly
	# through the footfalls, with time to push off and brake.
	var u: float = clampf(step/8.,0.,1.)
	var edge: float = minf(u,1.-u)
	var d: float = edge*edge/.44 if edge<.22 else edge-.11
	return spin_start+TAU*(d/.78 if u<=.5 else 1.-d/.78)

func landing(index: int) -> float:
	if index<0:
		return spin_start
	if index>=6:
		return spin_start+TAU
	return facing(float(index)+1.5)

func twirl_step(dt: float) -> float:
	var last_step: int = floori(beat)
	spin_time += dt
	beat = clampf((spin_time-.25)/.396,0.,8.)
	var i: int = mini(7,floori(beat))
	var u: float = beat-i
	# A drag or reset takes over at touchdown, never in mid-air.
	var release: bool = interrupted and (i!=last_step or beat<=0. or beat>=8.)
	if release and i!=last_step and beat<8.:
		i = last_step
		u = 1.
	var moving: int = i%2
	headings[moving] = lerpf(landing(i-2),landing(i),smoothstep(.055,.945,u))
	headings[1-moving] = landing(i-1)
	swing = moving if u>0. and u<1. else -1
	yaw = facing(beat)
	var arms: float = smoothstep(.06,1.12,spin_time)*(1.-smoothstep(2.82,3.93,spin_time))
	flourish = lerpf(flourish,arms,1.-exp(-dt*13.))
	if release or spin_time>=3.98:
		yaw = (headings[0]+headings[1])*.5
		swing = -1
		spin_time = -1.
		interrupted = false
	rotation.y = yaw
	return 0. if swing<0 else sin(PI*u)**2

func step_turn(dt: float) -> float:
	var planted: bool = spin_time<0. and swing<0 and absf(headings[0]-headings[1])<.001
	jump.advance(dt,planted)
	if jump.active():
		flourish *= exp(-dt*8.)
		return 0.
	if queued and planted and absf(turning-yaw)<.012:
		queued = false
		spin_start = yaw
		spin_time = 0.
		beat = 0.
		turning = spin_start+TAU
	if spin_time>=0.:
		return twirl_step(dt)
	flourish *= exp(-dt*6.)
	# Step outward first. The following foot closes the stance before the
	# next step, including when the player reverses the drag mid-stride.
	if swing<0:
		var left: float = headings[0]
		var right: float = headings[1]
		if absf(left-right)>.001:
			swing = 1 if (turning>yaw)==(left>right) else 0
			stride_to = clampf(turning,minf(left,right),maxf(left,right))
		elif absf(turning-yaw)>.012:
			swing = 0 if turning>yaw else 1
			stride_to = move_toward(yaw,turning,1.08)
		else:
			pivot_exit = 0.
			return 0.
		stride_from = headings[swing]
		stride_time = 0.
		pivot_start = yaw
		pivot_entry = pivot_exit
	var seconds: float = .176+.117*absf(stride_to-stride_from)
	if changing() and not tee.bottoms.swapping and with_shorts(tee.previous)!=with_shorts(tee.target):
		seconds *= .86
	stride_time += dt/seconds
	var phase: float = minf(stride_time,1.)
	headings[swing] = lerpf(stride_from,stride_to,smoothstep(.107,.896,phase))
	# Carry angular velocity across the support change. Averaging both
	# shoe angles directly would bring the waist to rest at every plant.
	var finish: float = .5*(stride_to+headings[1-swing])
	var delta: float = finish-pivot_start
	var speed: float = delta/seconds
	var entry: float = clampf(pivot_entry/speed,0.,1.25) if absf(speed)>.01 else 0.
	var exit: float = smoothstep(.0,.34,signf(delta)*(turning-finish))
	pivot_exit = exit*speed
	var ease: float = smoothstep(0.,1.,phase)+phase*(1.-phase)*(entry*(1.-phase)-exit*phase)
	yaw = lerpf(pivot_start,finish,ease)
	rotation.y = yaw
	if phase>=1.:
		swing = -1
		return 0.
	return sin(phase*PI)**2*smoothstep(0.,.46,absf(stride_to-stride_from))

func balance_walk(dt: float, travel: Vector3, rate: float) -> void:
	# Filter actual travel in world space before projecting it into the
	# body frame. This captures braking and curved paths at any speed.
	var speed: Vector3 = travel.limit_length(1.9)
	var change: Vector3 = (speed-travel_velocity).rotated(Vector3.UP,-yaw)
	var slowing: float = maxf(0.,travel_velocity.length()-speed.length())
	travel_velocity = travel_velocity.lerp(speed,1.-exp(-dt*6.8))
	inertia = inertia.lerp(change.limit_length(.72),1.-exp(-dt*12.))
	turn_follow = lerpf(turn_follow,clampf(rate/2.6,-1.,1.),1.-exp(-dt*8.))
	settle = lerpf(settle,minf(1.,slowing*2.),1.-exp(-dt*(14. if slowing>.14 else 8.)))

func stand(dt: float, lift: float, t: float) -> void:
	var m: Writer.Actor.Motion = actor.motion
	var rig: Skeleton3D = actor.rig
	var weight: float = lerpf(.013*sin(.84*t)+.006*cos(1.22*t),.048 if swing==0 else -.048,lift)
	if draw.moving or ((lounge.active or roam.active) and tee.route.active) or (changing() and not tee.aligning):
		if tee.route.active:
			weight = lerpf(weight,.040*tee.route.load,tee.route.pulse)
		elif tee.bottoms.active:
			weight += tee.bottoms.tilt
		else:
			weight += clampf(.033*(tee.foot(0).y-tee.foot(1).y)/.045,-.063,.063)
	if spin_time>=0.:
		# Move over the supporting shoe before lifting the opposite foot.
		var phase: float = (spin_time-.25)/.396
		var moving: float = smoothstep(0.,.23,spin_time)*(1.-smoothstep(7.65,8.42,phase))
		weight = lerpf(weight,.050*sin(PI*(phase+.14)),moving)
	weight -= .021*inertia.x
	shift = lerpf(shift,weight,1.-exp(-dt*17.))
	# Lead with the advancing hip. Let the free side settle a little
	# while the supporting knee takes the load. Solve the legs afterward
	# so this rotation cannot pull a planted ankle across the floor.
	var hips: Vector3 = Vector3.ZERO
	if (roam.active or lounge.active) and tee.route.active:
		var separation: Vector3 = (tee.route.feet[1]-tee.route.feet[0]).rotated(Vector3.UP,-yaw)
		hips.y = clampf(-.174*separation.z,-.085,.085)*tee.route.drive
		hips.z = .031*tee.route.load*tee.route.pulse
	hips.y -= .094*turn_follow
	hips.z -= .039*inertia.x
	pelvis = pelvis.lerp(hips,1.-exp(-dt*23.))
	if not pelvis.is_zero_approx():
		actor.desk_pose.rotate_joint(rig,m.bones[0],pelvis)
	rig.position = Vector3(shift,.028+.002*cos(.84*t)-.006*lift,.003-.012*flourish+.052*jump.bend)
	rig.position.z -= .027*inertia.z
	rig.global_position.y += jump.rise+tee.route.lift
	if pull.planted:
		rig.global_position += global_basis*pull.balance()
	if changing() and tee.bottoms.active:
		var pair: TeeChange.Shorts = tee.bottoms
		rig.position.y -= pair.crouch
		# Anchor the actual pelvis to the cushion regardless of avatar
		# scale, footwear, breathing or the current idle animation.
		var hip_now: Vector3 = tee.joint(0)
		rig.global_position += global_basis*(pair.seat_hip()-hip_now)*pair.seated
	if lounge.active:
		lounge.lower_body(actor)
	var goals: Array[Vector3] = []
	var drops: Vector2 = Vector2.ZERO
	var stance_drop: float = 0.
	for i: int in 2:
		var s: float = -1. if i==0 else 1.
		var height: float = .015+(.086+actor.legs.sole_thickness)*rig.global_basis.get_scale().y
		if changing() and tee.bottoms.active:
			height -= actor.legs.sole_thickness*rig.global_basis.get_scale().y*tee.bottoms.barefoot(i)*(1.-tee.bottoms.lift(i))
		var goal: Vector3 = global_position+Vector3(s*.107,height,.017+s*.025).rotated(Vector3.UP,headings[i])
		if tee.route.active:
			var origin: Vector3 = global_position if roam.active else (lounge.origin if lounge.active else (draw.origin if draw.moving else CENTER))
			goal = origin+tee.route.feet[i]+Vector3.UP*height
		elif roam.active:
			goal = roam.plants[i]+Vector3.UP*height
		elif lounge.active:
			goal += lounge.footprint(i)
		elif changing() and not tee.aligning:
			goal += tee.foot(i)
		if lounge.active or roam.active or draw.moving or draw.at_window:
			var foot_yaw: float = roam.angles[i] if roam.active else headings[i]
			var floor_y: float = lounge.sole_floor(goal,foot_yaw-s*.10,tee.route.pitch[i],rig.global_basis.get_scale().y)
			goal.y += floor_y-.015
			if tee.route.active:
				var offset: Vector3 = tee.route.ankle_offset(i,.086+actor.legs.sole_thickness)
				if tee.route.touchdown==i and dt>0. and not jump.active():
					footsteps.contact(i,goal,floor_y,tee.route.impact,tee.route.stride_length,actor.elapsed,footwear.selected)
				goal += offset*rig.global_basis.get_scale().y
		if jump.active():
			goal += jump.foot_offset(s,height-.015).rotated(Vector3.UP,headings[i]-s*.10)
		if i==swing:
			goal += Vector3(s*.016,.038,-.021).rotated(Vector3.UP,headings[i])*lift
		goals.append(goal)
		var hip: Vector3 = rig.to_global(rig.get_bone_global_pose(m.bones[6+i*7]).origin)
		var dxz: float = Vector2(hip.x-goal.x,hip.z-goal.z).length_squared()
		var reach: float = actor.legs.reach[i]-tee.route.compression-.009*settle
		drops[i] = hip.y-goal.y-sqrt(maxf(0.,reach*reach-dxz))
		if tee.route.active and (lounge.active or roam.active):
			var straight: float = height-.015+lounge.floor_height(global_position)+actor.legs.reach[i]
			stance_drop += .5*(hip.y-straight+.003+tee.route.descent)
	# Measure both legs from the same pelvis before lowering it. A smooth
	# maximum shares support between the legs without favouring one side.
	var margin: float = .016*tee.route.drive
	var ease: float = maxf(0.,margin-absf(drops.x-drops.y))
	var drop: float = maxf(drops.x,drops.y)+ease*ease/maxf(.0001,4.*margin)
	drop = maxf(drop,stance_drop)
	rig.global_position.y -= maxf(0.,drop)
	if (roam.active or (lounge.active and tee.route.active)) and not jump.active() and dt>0.:
		# Reach limits must take effect immediately. Release them more
		# gradually so lifting a heel cannot spring the whole body up.
		var level: float = rig.global_position.y
		if level>walk_height:
			level = minf(walk_height+dt*.29,lerpf(walk_height,level,1.-exp(-dt*47.)))
		walk_height = level
		rig.global_position.y = level
	else:
		walk_height = INF
	for i: int in 2:
		var slot: int = 8+i*7
		var s: float = -1. if i==0 else 1.
		var foot_yaw: float = roam.angles[i] if roam.active else headings[i]
		var angle: float = foot_yaw-yaw-s*.10
		var pole: Vector3 = Vector3.FORWARD.rotated(Vector3.UP,angle*.73-s*.16*jump.bend)
		if changing() and tee.bottoms.active:
			# The shin swings forward while the hands bracket the knees.
			# Construct the bend plane from the actual hip-to-ankle axis.
			var upper: Vector3 = rig.get_bone_global_pose(m.bones[slot-2]).origin
			var axis: Vector3 = (rig.to_local(goals[i])-upper).normalized()
			var forward: Vector3 = Vector3(-.106*s,-axis.z,axis.y).normalized()
			pole = pole.lerp(forward,tee.bottoms.lift(i))
		m.solve(m.bones[slot-2],m.bones[slot-1],m.bones[slot],rig.to_local(goals[i]),pole,1.)
		var sole: Basis = Basis(Vector3.UP,angle)
		if jump.active():
			sole *= Basis(Vector3.RIGHT,-jump.pitch)
		if tee.route.active:
			sole *= Basis(Vector3.RIGHT,tee.route.pitch[i])
		if changing() and tee.bottoms.active:
			sole *= Basis(Vector3.RIGHT,tee.bottoms.heel_pitch(i)+.26*tee.bottoms.lift(i)-.14*tee.bottoms.stride[i])
		if swing==i:
			sole *= Basis(Vector3.RIGHT,-.13*lift)
		preload("res://joint_rotation.gd").apply(rig,m.bones[slot],Transform3D(sole,Vector3.ZERO))
		rig.set_bone_pose_rotation(m.bones[slot+1],Quaternion.IDENTITY)
		if changing() and tee.bottoms.active:
			footwear.leave_on_rug(actor,studio,i,tee.bottoms.shoe_time(i)>=.245)

func update_top(dt: float, rate: float) -> void:
	# The original sweater already integrates pelvic acceleration, including
	# the compression on landing. Feed the same impulse to each sewn layer.
	var ease: float = TOPS[choice]
	var goal: float = clampf(-rate*.031,-.125,.125)*ease
	var steps: int = maxi(1,ceili(dt*120.))
	var h: float = dt/steps
	for i: int in steps:
		twist_speed += ((goal-hem_twist)*119.-twist_speed*15.)*h
		hem_twist += twist_speed*h
	drape = actor.hem.drift*Vector3(.64,1.,.57)*ease
	var motion: Vector4 = Vector4(drape.x,drape.y,drape.z,hem_twist)
	for i: int in garment.mesh.get_surface_count():
		var mat: ShaderMaterial = garment.mesh.surface_get_material(i) as ShaderMaterial
		mat.set_shader_parameter("top_motion",motion)
		mat.set_shader_parameter("top_stride",actor.hem.stride*ease)

func desk_clothes(dt: float, transferring: bool, seat: Vector3) -> void:
	if at_desk:
		actor.seated_shorts(with_shorts(choice))
	if at_desk and TOPS.has(choice):
		update_top(dt,0.)
	elif Gown.CUTS.has(choice):
		# The walk rig has already taken over during the rise. Drape the
		# skirt on the final IK pose until both thighs point down.
		var seated: float = 1.
		if transferring:
			var reach: float = 0.
			for slot: int in [6,13]:
				var hip: Vector3 = actor.rig.get_bone_global_pose(actor.motion.bones[slot]).origin
				var knee: Vector3 = actor.rig.get_bone_global_pose(actor.motion.bones[slot+1]).origin
				reach = maxf(reach,hip.z-knee.z)
			seated = smoothstep(.023,.168,reach)
		lounge.dress_pose(garment.mesh,seated,seat)
		if at_desk:
			gown.advance(dt,0.,0.,Vector2.ZERO,actor.rig.to_local(seat).y,0.)
	tuck_hair()

func fabric_motion(dt: float, rate: float) -> void:
	if TOPS.has(choice):
		update_top(dt,rate)
	elif can_twirl():
		var rig: Skeleton3D = actor.rig
		var left: Vector3 = rig.get_bone_global_pose(actor.motion.bones[7]).origin
		var right: Vector3 = rig.get_bone_global_pose(actor.motion.bones[14]).origin
		var knees: Vector2 = (-Vector2(left.z,right.z)-Vector2.ONE*.082).clamp(Vector2.ZERO,Vector2.ONE*.071)
		var floor_y: float = rig.to_local(Vector3(CENTER.x,.022,CENTER.z)).y
		if lounge.active or roam.active:
			lounge.dress_pose(garment.mesh)
			if actor.body_skin:
				var cover: float = maxf(.665,Gown.CUTS[choice].x+.086)
				actor.body_skin.set_shader_parameter("skirt_cover",cover if lounge.reading.clock>0. or lounge.sleep.clock>0. else 0.)
			gestures.contact(actor,garment.mesh)
			floor_y = minf(floor_y,.026)
		gown.advance(dt,rate,shift,knees,floor_y,jump.rise)
		if choice=="WeddingDress":
			studio.rug.set_shader_parameter("skirt_radius",.426+gown.peak)

func advance(dt: float) -> void:
	if lounge.reading.clock>0. or lounge.sleep.clock>0.:
		actor.rig.rotation = Vector3.ZERO
	var prior: float = yaw
	var old_position: Vector3 = position
	if roam.active:
		yaw = roam.heading
		rotation.y = yaw
		turning = yaw
		if tee.route.active:
			headings.assign(tee.route.headings)
		else:
			headings.fill(yaw)
	if lounge.active:
		var walking: bool = tee.route.active
		lounge.advance(dt,tee.route,swing<0 and absf(yaw-lounge.facing_goal)<.012)
		if walking:
			position = lounge.origin+tee.route.offset if tee.route.active else lounge.mark
			yaw = tee.route.yaw
			rotation.y = yaw
			headings.assign(tee.route.headings)
		lounge.doorway = (1.-smoothstep(.24,.74,absf(position.x-2.39))) if lounge.from_wardrobe else 0.
		turning = lounge.facing_goal
	if draw.moving:
		draw.advance(dt)
		position = draw.origin+tee.route.offset if draw.moving else draw.end
		yaw = tee.route.yaw
		rotation.y = yaw
		turning = yaw
		headings.assign(tee.route.headings)
	if changing() and tee.aligning:
		var facing_goal: float = tee.goal_yaw(FRONT)
		turning = yaw+angle_difference(yaw,facing_goal)
		if not jump.active() and spin_time<0. and swing<0 and absf(headings[0]-headings[1])<.001 and absf(turning-yaw)<.013:
			yaw = facing_goal
			turning = yaw
			headings.fill(yaw)
			rotation.y = yaw
			prior = yaw
			tee.aligning = false
			if tee.bottoms.swapping:
				if tee.bottoms.pending:
					hide_shorts(true)
					studio.show_on_rail(choice,Room.SET_IDS[satin_index])
					tee.bottoms.begin()
				else:
					end_change(true,true)
			else:
				if tee.removing:
					tee.take_off(shorts_mesh)
				elif tee.bottoms.pending:
					tee.bottoms.begin()
				wear("RoseSet")
				tee.base_layer(satin_index)
				var layer_under: String = tee.previous if tee.removing else tee.target
				if not tee.bottoms.active and with_shorts(layer_under):
					hide_shorts(false)
					tee.cover_briefs(shorts_mesh,shorts_surface)
	if changing() and tee.bottoms.active:
		var done: bool = tee.bottoms.advance(dt)
		position = CENTER+tee.bottoms.travel().rotated(Vector3.UP,yaw)
		if done:
			if tee.bottoms.swapping:
				tee.bottoms.settle()
				hide_shorts(false)
				studio.show_on_rail(choice)
			else:
				tee.bottoms.park(not tee.bottoms.putting_on)
				if tee.bottoms.putting_on:
					hide_shorts(false)
					tee.cover_briefs(shorts_mesh,shorts_surface)
			tee.aligning = true
	elif changing() and not tee.aligning and tee.removing:
		tee.remove_clock(dt)
		if tee.elapsed>4.28:
			turning = TeeChange.FACE_STOOL
			# Once the previous top has left both palms it lands in room
			# space. Use that time to face the shorts shelf across the aisle.
			if tee.bottoms.pending and tee.elapsed>TeeChange.RELEASE:
				turning = yaw+angle_difference(yaw,0.)
	elif changing() and not tee.aligning:
		tee.clock(dt)
		position = CENTER+tee.route.offset
		if tee.route.active:
			yaw = tee.route.yaw
			rotation.y = yaw
			turning = yaw
			headings.assign(tee.route.headings)
		elif tee.time>=TeeChange.RETURN:
			turning = yaw+angle_difference(yaw,FRONT)
		if tee.time>=TeeChange.END:
			end_change(true,true)
	if changing() and tee.target=="RoseSet" and not tee.removing and not tee.bottoms.pending and not tee.bottoms.active:
		end_change(true,true)
	var lift: float = 0. if tee.route.active else step_turn(dt)
	var look: float = tee.route.look if tee.route.active else clampf(turning-yaw,-1.,1.)
	if jump.active():
		look = 0.
	if spin_time>=0. and not interrupted:
		look = smoothstep(.0,.49,spin_time)*(1.-smoothstep(5.28,7.84,beat))
	var pivoting: bool = swing>=0 and spin_time<0. and not changing() and not jump.active()
	var travel: Vector3 = Vector3.ZERO
	if roam.active:
		travel = roam.velocity
		look = roam.turn_lead
	elif tee.route.active and (lounge.active or draw.moving) and dt>0.:
		travel = (position-old_position)/dt
	var rate: float = angle_difference(prior,yaw)/maxf(.0001,dt) if spin_time<0. else 0.
	balance_walk(dt,travel,rate if roam.active or lounge.active or pivoting or draw.moving else 0.)
	lead = lerpf(lead,look,1.-exp(-dt*(15. if absf(look)>absf(lead) else 8.)))
	var m: Writer.Actor.Motion = actor.motion
	var rig: Skeleton3D = actor.rig
	actor.elapsed += dt
	var t: float = actor.elapsed
	actor.fingers.reset_palms()
	m.update(dt,0.,0.,0.)
	stand(dt,lift,t)
	var counter: float = flourish*sin(PI*beat-.45)
	var walk: float = tee.route.drive
	var gait_twist: float = tee.route.swing*.079 if lounge.active or roam.active else 0.
	var spine: Vector3 = Vector3(-.019*flourish-.135*jump.bend-.039*walk,lead*.057+.35*gait_twist,shift*.34)
	spine += Vector3(-.034*settle,.034*turn_follow,-.026*inertia.x)
	actor.desk_pose.rotate_joint(rig,m.bones[1],spine-pelvis*.86)
	actor.desk_pose.rotate_joint(rig,m.bones[2],Vector3(.009*sin(t*1.49)-.095*jump.bend+.04*jump.reach,lead*.13-.047*counter+.65*gait_twist,shift*.57))
	var feet: PackedVector3Array = PackedVector3Array()
	for slot: int in [8,15]:
		var sole_y: float = -.086-actor.legs.sole_thickness
		if tee.bottoms.active:
			sole_y += actor.legs.sole_thickness*tee.bottoms.barefoot(0 if slot==8 else 1)
		var foot: Transform3D = rig.global_transform*rig.get_bone_global_pose(m.bones[slot])
		feet.append(foot*Vector3(0.,sole_y,.012))
		feet.append(foot*Vector3(0.,sole_y,-.105))
	studio.rug.set_shader_parameter("feet",feet)
	studio.floorboards.set_shader_parameter("feet",feet)
	studio.rug.set_shader_parameter("jump_clearance",jump.air+.041*jump.tuck)
	actor.fingers.update(dt,"rest",0.,0.,false,m)
	actor.animate_face(dt,lounge.sleep.closure)
	var glance: float = (.10*sin(t*.81)+.06*sin(t*1.32))*(1.-flourish)+.40*lead
	glance += flourish*(.19*cos(beat*PI*.5)+.09)
	for i: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,m.bones[i],Vector3(-.012+.014*sin(t*1.5)+.074*jump.bend+.018*walk,glance*.5-.32*gait_twist,.018*sin(t*.92)))
	for side: String in ["L","R"]:
		actor.pose("J_Adj_"+side+"_FaceEye",Vector3(.01,.041*sin(t*.84),0.))
	if changing() and not tee.aligning:
		tee.pose_body()
	elif draw.at_window:
		draw.pose_torso(actor)
	elif lounge.active:
		lounge.pose_torso(actor)
	if pull.planted:
		pull.torso(actor)
	elif hinge.active:
		hinge.torso(actor)
	elif reach.active():
		reach.torso(actor)
	var walking_arms: bool = lounge.active or roam.active or draw.moving or pivoting or (gestures.blend>0. and spin_time<0.)
	var skirt: bool = Gown.CUTS.has(choice)
	if walking_arms:
		var release: bool = jump.active() or jump.pending or roam.aiming or reach.active()
		var swing_drive: float = maxf(walk,tee.route.pulse if draw.moving else 0.)
		var turning_arm: float = .62*turn_follow+.38*lead
		gestures.update(dt,swing_drive,tee.route.swing,lounge.doorway,skirt,(roam.active or pivoting) and not release,turning_arm,inertia)
		if jump.active():
			gestures.blend = minf(gestures.blend,1.-smoothstep(.0,.18,jump.clock))
	else:
		gestures.reset()
	for side: int in 2:
		var upper: int = m.bones[10+side*7]
		var lower: int = m.bones[11+side*7]
		var s: float = -1. if side==0 else 1.
		var spread: float = .53 if choice=="WeddingDress" else (.422 if choice.ends_with("Dress") or choice=="Sundress" else .32)
		if lounge.active or roam.active:
			spread = lerpf(spread,.197,lounge.doorway)
		# The leading hand opens first. The trailing elbow stays softer,
		# then the two hands trade height as the torso comes back around.
		var reach: float = sin(.58*beat+.72)
		var open: float = flourish*(.815-.21*s*reach+.048*sin(beat*PI*.5+s))
		var drive: float = jump.reach*(.95-.05*s)
		var gait: float = s*tee.route.swing
		var release: float = maxf(open*.81,drive*.48)
		if release>.0001:
			actor.fingers.shape(side,"open",release,dt,1.5)
		var aim: Vector3 = Vector3(s*(spread+.021*sin(1.53*t+s)+.53*open),-1.+.25*open,.13+.20*s*open)
		aim += Vector3(-s*.07*tee.route.pulse+s*.15*drive,.24*drive,.61*jump.backswing-.82*drive-(.28-.078*walk)*gait)
		m.orient(upper,rig.get_bone_global_pose(lower).origin-rig.get_bone_global_pose(upper).origin,aim,.87)
		var hand: int = m.bones[12+side*7]
		var forearm: Vector3 = Vector3(s*(spread-.082+.64*open),-1.+.56*open,-.24-.30*open+.08*s*open)
		forearm += Vector3(s*.08*drive,.96*drive,.70*jump.backswing-.82*drive-.32*gait-.06*tee.route.pulse)
		m.orient(lower,rig.get_bone_global_pose(hand).origin-rig.get_bone_global_pose(lower).origin,forearm,.94)
		# The rest clip was authored with bent elbows. Once we reposition
		# them, rebuild the palm's local frame from its own neutral joint.
		var rest: Quaternion = rig.get_bone_rest(hand).basis.get_rotation_quaternion()
		var trail: float = .025*sin(t*1.63+s)+open*(.10+.045*cos(beat*PI-.65))
		trail += .089*drive-.064*jump.backswing
		var tilt: Vector3 = Vector3(-.052-.10*open,-s*(.093+trail),-s*(.083+.102*open))
		rig.set_bone_pose_rotation(hand,rest*Quaternion.from_euler(tilt))
		if walking_arms:
			gestures.pose(actor,lounge,side,gown if skirt else null,lounge.doorway)
		if changing() and not tee.aligning:
			tee.pose_arm(side)
		elif lounge.active:
			lounge.pose_hand(actor,side)
	if pull.planted:
		pull.pose_hand(actor)
	elif hinge.active:
		hinge.pose_hand(actor)
	elif reach.active():
		reach.pose_hand(actor)
	elif changing() and not tee.aligning:
		tee.cloth_pose(dt)
	elif draw.moving:
		draw.pose_hand(actor)
	if lounge.active:
		if lounge.sleep.bed:
			lounge.sleep.pose(actor,lounge.reading,lounge.sofa,lounge.load_fraction,dt)
		else:
			lounge.reading.apply(actor,lounge.sofa)
	actor.deformation.apply()
	if lounge.active and not lounge.sleep.bed:
		lounge.contacts()
	actor.hem.update(dt,rig,m,actor.shorts_material,jump.compliance())
	fabric_motion(dt,(yaw-prior)/maxf(.0001,dt))
	if actor.source_hair:
		actor.hair_motion.forward_fold = smoothstep(.36,.89,tee.bottoms.bend) if tee.bottoms.active else 0.
	actor.update_hair(dt)
	tuck_hair()
