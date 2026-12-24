extends "res://check_room_walk.gd"
## Exercise the actual controller, including contacts on the raised sill.
const Gestures = Room.Wardrobe.WalkGestures
var slip: float = 0.
var below: float = 0.
var above: float = 0.
var prior: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var locked: Array[bool] = [false,false]
var samples: int = 0
var rug_contacts: Vector2i = Vector2i.ZERO
var previous_wrist: Array[Transform3D] = []
var hand_step: float = 0.
var twist: float = 0.
var solo: Vector2i
var pitch_min: float = 0.
var pitch_max: float = 0.
var soles: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
var ticks: int = 0

func measure(i: int) -> void:
	var w: Room.Wardrobe = room.wardrobe
	var rig: Skeleton3D = w.actor.rig
	var route: Room.Wardrobe.Lounge.Route = w.tee.route
	var ankle: int = w.actor.motion.bones[8+i*7]
	var foot: Transform3D = rig.global_transform*rig.get_bone_global_pose(ankle)
	var flat: bool = not route.active or (route.feet[i].y<.00001 and absf(route.pitch[i])<.00001)
	if flat and locked[i]:
		slip = maxf(slip,prior[i].distance_to(foot.origin))
		samples += 1
		if Room.Rug.elevation(foot.origin)>.007:
			rug_contacts[i] += 1
	locked[i] = flat
	prior[i] = foot.origin
	pitch_min = minf(pitch_min,route.pitch[i])
	pitch_max = maxf(pitch_max,route.pitch[i])
	var clearance: float = INF
	for point: Vector3 in soles[i]:
		var p: Vector3 = foot*point
		clearance = minf(clearance,p.y-w.lounge.floor_height(p))
	below = maxf(below,-clearance)
	if flat:
		above = maxf(above,clearance)
	var h: Gestures.Hand = w.gestures.hands[i]
	if h.amount>.55 and w.gestures.hands[1-i].amount<.20 and w.gestures.blend>.95:
		solo[i] += 1
	var hand: Transform3D = rig.global_transform*rig.get_bone_global_pose(w.actor.motion.bones[12+i*7])
	check(hand.is_finite() and foot.is_finite(),"Non-finite hand or foot")
	if previous_wrist.size()<=i:
		previous_wrist.append(hand)
	var travel: float = hand.origin.distance_to(previous_wrist[i].origin)
	var angle: float = hand.basis.get_rotation_quaternion().angle_to(previous_wrist[i].basis.get_rotation_quaternion())
	if travel>hand_step or angle>twist:
		if travel>.048 or angle>.24:
			print("Tick ",ticks," side ",i," wrist step ",travel," rotation ",angle," action ",h.action," blend ",w.gestures.blend)
		hand_step = maxf(hand_step,travel)
		twist = maxf(twist,angle)
	previous_wrist[i] = hand

func pose() -> void:
	super()
	ticks += 1
	if room.wardrobe.roam.active:
		measure(0)
		measure(1)

func return_to_mirror() -> void:
	room.command("wardrobe")
	for tick: int in 1800:
		if room.mode=="wardrobe":
			break
		await physics_frame
		room._physics_process(STEP)
	check(room.mode=="wardrobe" and room.wardrobe.position.distance_to(room.wardrobe.CENTER)<.01,"Missed the mirror")

func reverse_and_turn() -> void:
	room.command("liya_walk")
	var w: Room.Wardrobe = room.wardrobe
	last = w.position
	previous.clear()
	previous_wrist.clear()
	locked.fill(false)
	for speed: float in [.4,1.,1.8]:
		room.controls.sliders["roam_speed"].value = speed
		width = INF
		peak = 0.
		above = 0.
		below = 0.
		slip = 0.
		hand_step = 0.
		twist = 0.
		await walk(ceili(62/speed),Vector2.UP)
		await walk(ceili(68/speed),Vector2.DOWN)
		await walk(39,Vector2.LEFT,true)
		await walk(45,Vector2.RIGHT,true)
		await walk(33,Vector2.LEFT)
		await walk(45,Vector2.RIGHT)
		await walk(48,Vector2.ZERO)
		print("Speed ",speed," width ",width," peak ",peak," slip ",slip," floor error ",maxf(above,below))
		check(w.roam.moving<0,"Did not stop")
		check(width>.11 and peak<.11 and slip<.002,"Abrupt step or crossed ankles")
		check(maxf(above,below)<.002,"Missed the surface during reversal")
		check(hand_step<.065 and twist<.21,"Wrist snapped during reversal")

func forward_stride(speed: float) -> void:
	# A short reversal can miss a foot gradually falling behind the body.
	# Keep walking from the mirror over the sill onto the bedroom floor.
	await return_to_mirror()
	room.pocket_open = true
	room.advance_pocket(2.)
	room.command("liya_walk")
	room.controls.sliders["roam_speed"].value = speed
	var w: Room.Wardrobe = room.wardrobe
	var route: Room.Wardrobe.Lounge.Route = w.tee.route
	last = w.position
	previous.clear()
	previous_wrist.clear()
	locked.fill(false)
	slip = 0.
	below = 0.
	above = 0.
	var last_y: float = room.lens.joint(w.actor,0).y
	var start_y: float = last_y
	var sink: float = 0.
	var rise: float = 0.
	var arrivals: Vector2i = Vector2i.ZERO
	var contact_flex: float = 0.
	var previous_foot: int = -1
	var duration: int = roundi(211./speed)
	camera(Lens.View.FEET)
	var crossed: bool = false
	for tick: int in duration+68:
		await walk(1,Vector2.UP if tick<duration else Vector2.ZERO)
		if absf(w.position.x-2.39)<.23:
			crossed = true
			check(room.lens.gap>.55,"Feet camera crowded the legs at the door")
		var y: float = room.lens.joint(w.actor,0).y
		sink = maxf(sink,start_y-y)
		rise = maxf(rise,y-last_y)
		last_y = y
		if tick>=duration or route.touchdown<0:
			continue
		var i: int = route.touchdown
		check(i!=previous_foot,"Same foot landed twice")
		previous_foot = i
		arrivals[i] += 1
		var hip: Vector3 = room.lens.joint(w.actor,6+7*i)
		var knee: Vector3 = room.lens.joint(w.actor,7+7*i)
		var foot: Vector3 = room.lens.joint(w.actor,8+7*i)
		contact_flex = maxf(contact_flex,rad_to_deg((knee-hip).angle_to(foot-knee)))
	print("Stride ",speed," contacts ",arrivals," knee at landing ",contact_flex," hip drop mm ",sink*1000.," upward step mm ",rise*1000.)
	check(crossed and arrivals.x>=3 and arrivals.y>=3 and w.position.x<1.3,"Incomplete straight walk")
	check(sink<.075 and rise<.007,"Pelvis buckled or popped up")
	check(contact_flex<(23. if speed<=1. else 31.),"Bent landing leg")
	check(w.roam.moving<0 and not route.active,"Did not settle after walking")
	check(slip<.002 and below<.001 and above<.002,"Sandal moved on contact or missed the floor")

func stop_and_resume() -> void:
	var w: Room.Wardrobe = room.wardrobe
	await return_to_mirror()
	room.command("liya_walk")
	room.controls.sliders["roam_speed"].value = 1.
	last = w.position
	previous.clear()
	previous_wrist.clear()
	locked.fill(false)
	slip = 0.
	for length: int in [16,34,44,28]:
		await walk(length,Vector2.UP)
		var before: int = w.roam.steps
		await walk(66,Vector2.ZERO)
		check(w.roam.moving<0 and w.roam.steps-before<=2,"Repeated foot correction at rest")
		var steps: int = w.roam.steps
		for i: int in 2:
			var planted: Vector3 = room.lens.joint(w.actor,8+7*i)
			planted.y = 0.
			check(planted.distance_to(w.roam.plants[i])<.002,"Returned to a preset stance")
		await walk(18,Vector2.ZERO)
		check(w.roam.steps==steps,"Idle feet kept stepping")
	check(slip<.002,"Planted foot slipped during a short walk")

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.set_clock_hour(15.5)
	await physics_frame
	room.command("wardrobe")
	var w: Room.Wardrobe = room.wardrobe
	w.wear("Sundress")
	room.command("liya_walk")
	last = w.position
	for i: int in 2:
		var inv: Transform3D = w.actor.rig.get_bone_global_rest(w.actor.motion.bones[8+7*i]).affine_inverse()
		for point: Vector3 in w.actor.legs.soles[i]:
			if point.y<-.008:
				soles[i].append(inv*point)
		check(not soles[i].is_empty(),"Indoor sandals missing")
	print("Sole samples ",soles[0].size()," ",soles[1].size())
	room.controls.hide()
	camera(Lens.View.HANDS)
	room.lens.pan.x = .87
	room.lens.zoom = 1.17
	room.command("guide_sofa")
	await walk(83,Vector2.ZERO)
	camera(Lens.View.FRONT)
	await walk(109,Vector2.ZERO)
	camera(Lens.View.HANDS)
	room.lens.zoom = 1.17
	await walk(66,Vector2.ZERO)
	camera(Lens.View.FEET)
	room.lens.zoom = 1.27
	await walk(78,Vector2.ZERO)
	camera(Lens.View.AUTO)
	for t: int in 410:
		if not w.roam.active:
			break
		await walk(1,Vector2.ZERO)
	check(w.lounge.active,"Guided walk failed")
	await walk(160,Vector2.ZERO)
	var n: int = w.footsteps.count
	await walk(24,Vector2.ZERO)
	check(w.footsteps.count==n and n>6,"Unexpected footfalls")
	check(w.gestures.pressure.size()==24,"Missing contact capsules")
	check(solo.x>10 and solo.y>10,"Both hands follow the same gesture")
	check(pitch_min<-.16 and pitch_max>.10,"Foot roll missing")
	check(samples>160 and slip<.002,"Planted foot moved")
	check(rug_contacts.x>0 and rug_contacts.y>0,"Guided route missed bedroom rug")
	print("Rug planted samples ",rug_contacts)
	check(below<.001 and above<.002,"Sole missed the floor")
	check(hand_step<.055 and twist<.21,"Abrupt wrist motion")
	print("Contacts ",n," samples ",samples," slip mm ",slip*1000.," below mm ",below*1000.," above mm ",above*1000.)
	print("Independent frames ",solo," wrist peak ",hand_step," angular peak ",twist," pitch ",pitch_min," ",pitch_max)
	await return_to_mirror()
	var panel: ShaderMaterial = w.garment.mesh.surface_get_material(0)
	check(panel.get_shader_parameter("lap_pose")==Vector4.ZERO,"Leftover hand contact")
	if not film:
		await reverse_and_turn()
		await forward_stride(1.)
		await forward_stride(1.8)
		await stop_and_resume()
	print("WALK MOTION passed ",not failed)
	quit(int(failed))
