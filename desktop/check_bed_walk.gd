extends "res://check_bed_rest.gd"
## Bed to player control and back, with actual room collisions.
const STEP: float = 1./60.
var w: Room.Wardrobe
var previous: Dictionary[int,Vector3] = {}
var max_jump: float = 0.
var worst_joint: String = ""
var standing: Vector3

func continuity(label: String) -> void:
	for slot: int in SLOTS:
		var p: Vector3 = room.lens.joint(w.actor,slot)
		if previous.has(slot):
			var change: float = p.distance_to(previous[slot])
			if change>max_jump:
				max_jump = change
				worst_joint = "%s joint %d at %.3f, approach %.3f"%[label,slot,nap.clock,action.approach]
		previous[slot] = p

func rest_until_ready() -> void:
	for i: int in 1650:
		tick()
		continuity("bed return")
		if nap.clock==Rest.END and not nap.pull.active and nap.closure>.995 and absf(nap.rolling)<.002:
			break
	verify(nap.clock==Rest.END and nap.closure>.995 and not nap.pull.active,"Bed sequence failed to settle")
	verify(nap.layer.warmth>.88 and action.reading.worn.size()==2,"Cover or slippers missing on return")

func get_up(direct: bool) -> void:
	room.command("liya_walk" if direct else "get_up")
	var rising: bool = false
	var original: float = nap.pull.current
	var lowest: float = INF
	var highest: float = 0.
	for i: int in 940:
		tick()
		continuity("rising")
		verify(not nap.pull.active and is_equal_approx(nap.pull.current,original),"Unrequested blanket pull on exit")
		if nap.clock<=2.8:
			rising = true
		if rising:
			var head: Vector3 = nap.point(5)
			lowest = minf(lowest,head.y)
			highest = maxf(highest,head.y)
			verify(head.y>.85,"Head dropped back to the pillow while leaving bed")
		if action.time==0. and nap.clock==0.:
			break
	verify(rising and lowest>.85 and highest>1.4,"Did not sit up continuously")
	verify(action.time==0. and nap.clock==0. and action.reading.worn.is_empty(),"Did not finish standing")
	standing = w.position
	print("Rise min head y ",lowest," final ",nap.point(5)," standing ",standing)
	if direct:
		# The room processes the queued request at the end of the rise.
		verify(room.resume_walk,"Missing queued walk")
		room._physics_process(STEP)
	else:
		room.command("walk")
		verify(w.active and w.position.distance_to(standing)<.001,"Free camera moved the avatar")
		room.command("liya_walk")
	continuity("takeover")
	verify(w.roam.active and not action.active and not room.resume_walk,"Did not hand over to walk mode")
	verify(not nap.bed and not room.bed.surfaces["Duvet"][0].get_shader_parameter("in_use"),"Duvet remained occupied on leaving bed")

func steer(input: Vector2) -> void:
	await physics_frame
	room.walk_input(input,false,STEP)
	room.advance_pocket(STEP)
	w.advance(STEP)
	room.bed.settle(STEP,false)
	room.update_view()
	continuity("steering")

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	w = room.wardrobe
	w.wear("Original")
	room.command("bed")
	room.command("rest_left")
	room.command("sleep")
	action = w.lounge
	nap = action.sleep
	rest_until_ready()
	for moving: bool in [false,true]:
		get_up(moving)
		for i: int in 72:
			await steer(Vector2.ZERO)
		print("Standing drift mm ",standing.distance_to(w.position)*1000.)
		verify(standing.distance_to(w.position)<.001 and w.roam.velocity.is_zero_approx(),"Capsule launched the avatar")
		if moving:
			for i: int in 72:
				await steer(Vector2.UP)
			verify(w.position.distance_to(standing)>.75,"Failed to leave bedside")
		var before_bed: Vector3 = w.position
		room.command("bed")
		verify(w.position.distance_to(before_bed)<.001,"Bed selection jumped the root")
		for i: int in 100:
			if not w.roam.active:
				break
			await steer(Vector2.ZERO)
		verify(not w.roam.active and action.active and not nap.pull.active,"Bed transfer failed or moved the blanket")
		if w.roam.active:
			break
		if not moving:
			verify(not w.tee.route.active and action.facing_goal<0.,"Unnecessary turn at the bedside")
		room.command("rest_right")
		room.command("sleep")
		rest_until_ready()
	# Interrupt a partial entry before the legs finish turning.
	get_up(false)
	room.command("bed")
	for i: int in 720:
		tick()
		if nap.clock>=1.83:
			break
	verify(nap.clock>=1.83 and not nap.pull.active,"Missing intermediate leg turn")
	var previous_cover: float = nap.pull.current
	room.command("get_up")
	for i: int in 680:
		tick()
		verify(is_equal_approx(nap.pull.current,previous_cover) and not nap.pull.active,"Moved blanket on interrupted exit")
		if action.time==0. and nap.clock==0.:
			break
	verify(nap.clock==0. and action.time==0. and nap.pull.current==previous_cover,"Interrupted rise failed")
	print("Bed walk largest joint step cm ",max_jump*100.," ",worst_joint)
	verify(max_jump<.094,"Joint discontinuity "+worst_joint)
	print("BED WALK passed ",not failed)
	quit(int(failed))
