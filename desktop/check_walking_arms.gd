extends "res://check_room_walk.gd"
## Measure the final skeleton in body space. A steady camera or moving root
## can otherwise hide a frozen hand, a straight elbow or a sliding plant.
var ticks: int
var trace: bool = "--trace" in OS.get_cmdline_user_args()
var prev: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var last_yaw: float
var min_elbow: float = INF
var max_elbow: float
var max_twist: float
var min_gap: float = INF
var pad_gap: float = INF
var peak_step: float
var peak_yaw: float
var max_hand: float
var opposition: int
var strides: int
var still_yaw: float
var still_start: int
var pivot_travel: float
var previous_heading: float
var pivot_turn: bool
var turning_start: Vector3
var stillness: float
var plant_count: int
var min_reach: Vector2 = Vector2(INF,INF)
var max_reach: Vector2 = Vector2(-INF,-INF)

func joint(slot: int) -> Vector3:
	var w: Room.Wardrobe = room.wardrobe
	return w.actor.rig.get_bone_global_pose(w.actor.motion.bones[slot]).origin

func pose() -> void:
	super()
	var w: Room.Wardrobe = room.wardrobe
	var walk_state: Room.Wardrobe.RoomWalk = w.roam
	for side: int in 2:
		var first: int = 10+side*7
		var shoulder: Vector3 = joint(first)
		var elbow: Vector3 = joint(first+1)
		var hand: Vector3 = joint(first+2)
		var bend: float = rad_to_deg((elbow-shoulder).angle_to(hand-elbow))
		var thigh: Vector3 = Geometry3D.get_closest_point_to_segment(hand,joint(first-4),joint(first-3))
		if ticks==0:
			print("Arm length ",shoulder.distance_to(elbow)," + ",elbow.distance_to(hand)," shoulder ",shoulder)
		else:
			peak_step = maxf(peak_step,prev[side].distance_to(hand))
		prev[side] = hand
		min_elbow = minf(min_elbow,bend)
		max_elbow = maxf(max_elbow,bend)
		max_hand = maxf(max_hand,hand.y)
		min_gap = minf(min_gap,hand.distance_to(thigh))
		for digit: int in 5:
			var tip: int = w.actor.fingers.bones[side*15+3*digit+2]
			var pad: Vector3 = w.actor.rig.get_bone_global_pose(tip)*Vector3(.011 if side==1 else -.011,-.002,0.)
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(pad,joint(first-4),joint(first-3))
			pad_gap = minf(pad_gap,pad.distance_to(near))
		if ticks>=32 and ticks<192:
			min_reach[side] = minf(min_reach[side],hand.z)
			max_reach[side] = maxf(max_reach[side],hand.z)
			if w.tee.route.touchdown==side:
				strides += 1
				opposition += int(hand.z-joint(19-7*side).z>.10)
		max_twist = maxf(max_twist,absf(angle_difference(w.yaw,walk_state.angles[side])))
		if trace and (walk_state.phase<.076 or walk_state.moving<0):
			var plant: Vector3 = (walk_state.plants[side]-w.position).rotated(Vector3.UP,-w.yaw)
			print("Tick ",ticks," foot ",side," plant ",plant," easy ",walk_state.easy_stance(w.position,side)," step ",walk_state.moving," wrist ",hand)
	if ticks>0:
		peak_yaw = maxf(peak_yaw,absf(angle_difference(last_yaw,w.yaw)))
	if pivot_turn:
		pivot_travel += absf(angle_difference(last_yaw,w.yaw))
		plant_count += int(w.tee.route.touchdown>=0)
		check(turning_start.distance_to(w.position)<.001,"Pivot wandered")
		if plant_count>0 and walk_state.resting>.13:
			stillness += absf(angle_difference(last_yaw,w.yaw))
	last_yaw = w.yaw
	ticks += 1

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	room.set_clock_hour(14.5)
	room.command("wardrobe")
	var w: Room.Wardrobe = room.wardrobe
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--outfit="):
			w.wear(arg.trim_prefix("--outfit="))
	room.pocket_open = true
	room.advance_pocket(2.)
	room.command("liya_walk")
	room.controls.hide()
	last = w.position
	if film and w.choice=="Original":
		camera(Lens.View.FRONT)
		room.lens.zoom = .83
	else:
		camera(Lens.View.HANDS)
		room.lens.pan.x = .26
		room.lens.zoom = 1.24
	await walk(198,Vector2.UP)
	camera(Lens.View.AUTO)
	room.lens.pan.x = .13
	await walk(36,Vector2(-.77,-.68))
	await walk(64,Vector2.UP)
	await walk(54,Vector2.ZERO)
	check(w.roam.moving<0 and w.roam.velocity.is_zero_approx(),"Did not settle after a forward stop")
	camera(Lens.View.ORBIT)
	room.lens.orbit_yaw = -1.16
	room.lens.zoom = .82
	turning_start = w.position
	previous_heading = w.yaw
	still_start = w.roam.steps
	pivot_turn = true
	await walk(58,Vector2.RIGHT)
	await walk(65,Vector2.ZERO)
	pivot_turn = false
	still_yaw = absf(angle_difference(previous_heading,w.yaw))
	print("Pivot degrees ",rad_to_deg(still_yaw)," steps ",w.roam.steps-still_start," landings ",plant_count," drift ",stillness)
	check(still_yaw>1.8 and pivot_travel-still_yaw<.012,"Turn reversed or stalled")
	check(w.roam.steps-still_start<=4 and stillness<.006 and w.roam.moving<0,"Kept correcting after a pivot")
	check(peak_yaw<.049 and max_twist<.8,"Twisted over a planted shoe")
	camera(Lens.View.SIDE)
	room.lens.zoom = .79
	await walk(74,Vector2.UP)
	await walk(68,Vector2.ZERO)
	check(w.roam.moving<0 and w.roam.velocity.is_zero_approx(),"Trailing foot never settled")
	check(strides>=5 and opposition==strides,"Hands out of phase with heel strike")
	check(min_elbow>8. and max_elbow<51. and max_hand<.964,"Locked elbow or hand raised during ordinary walking")
	check(min_gap>.10 and peak_step<.038,"Hand hit the thigh or moved abruptly")
	check(pad_gap>.077,"Fingertips passed through the thigh")
	for i: int in 2:
		check(max_reach[i]-min_reach[i]>.22,"Hand froze for a stride")
	print("Arm bend ",min_elbow," .. ",max_elbow," wrist step ",peak_step," high ",max_hand," thigh gap ",min_gap," pad gap ",pad_gap)
	print("Swing ",min_reach," .. ",max_reach," foot yaw ",rad_to_deg(max_twist)," body yaw step ",rad_to_deg(peak_yaw))
	if not film:
		var steps: int = w.roam.steps
		await walk(2,Vector2.LEFT)
		await walk(48,Vector2.ZERO)
		check(w.roam.steps==steps,"Brief turn tap triggered a shuffle")
	print("Walking arms passed ",not failed)
	quit(int(failed))
