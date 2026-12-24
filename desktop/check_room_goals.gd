extends "res://check_room_actions.gd"
## End-to-end requests from the bedroom overlay and optional synthetic speech.
var film: bool = "--movie" in OS.get_cmdline_user_args()

func submit(phrase: String) -> void:
	current = phrase
	var entry: LineEdit = room.controls.request
	entry.grab_focus()
	entry.text = phrase
	entry.text_submitted.emit(entry.text)
	verify(not entry.has_focus() and entry.text.is_empty(),"Input stayed active")

func finish_walk(place: String, block: StaticBody3D = null) -> void:
	var started: bool = false
	var clearance: float = INF
	var slowest: int = 0
	for i: int in 1800:
		var before: int = Time.get_ticks_usec()
		await step_room()
		slowest = maxi(slowest,Time.get_ticks_usec()-before)
		if block and absf(w.position.x-block.position.x)<.17:
			clearance = minf(clearance,absf(w.position.z-block.position.z)-.24)
		started = started or w.roam.guided()
		if w.roam.blocked or (started and done("liya_walk")):
			break
	print(place," arrived ",w.position," attempts ",room.nav.retries," slowest tick ms ",slowest*.001)
	if block:
		print("Body clearance past obstruction mm ",(clearance-room.RADIUS)*1000.)
		verify(clearance<INF and clearance>=room.RADIUS-.001,"Failed to pass around the new obstacle")
	verify(started and done("liya_walk") and not w.roam.blocked,"Failed to reach "+place)
	verify(w.roam.settled(w.position) and w.position.distance_to(room.nav.target)<.006,"Did not plant at "+place)
	verify(not room.goals.recent.is_empty() and room.goals.recent.front()==place,"Wrong destination for "+place)
	verify(identity==w.actor.get_instance_id() and w.choice==wearing,"Changed rig or outfit")

func obstacle(position: Vector3, size: Vector3) -> StaticBody3D:
	var block: StaticBody3D = StaticBody3D.new()
	room.add_child(block)
	block.position = position
	room.box(block,Vector3.UP*.5,size)
	return block

func speech_sample() -> void:
	var voice: Room.Controls.Speech = room.controls.speech
	voice.start(true)
	while voice.pid!=-1:
		await process_frame
	print("Speech test ",room.controls.status_text.text," destination ",w.roam.destination)
	verify(w.roam.destination=="near_bed","Windows sample did not start a bed walk")

func press_enter() -> void:
	for down: bool in [true,false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = down
		root.push_input(event,true)

func run() -> void:
	await setup()
	w.wear("Original")
	wearing = w.choice
	room.refresh_controls()
	for phrase: String in room.controls.speech.COMMANDS:
		verify(not room.goals.parse(phrase).is_empty(),"Missing voice phrase "+phrase)
	verify(room.goals.parse("Don't go to the bed").is_empty(),"Ignored negation")
	verify(room.goals.parse("open window and go to bed").is_empty(),"Accepted ambiguous request")
	verify(room.goals.parse("delete files").is_empty(),"Unknown operation accepted")
	if "--speech-check" not in OS.get_cmdline_user_args():
		press_enter()
		verify(room.controls.request.has_focus(),"Enter did not focus the room request")
		room.controls.request.text = "Walk to the bed"
	if film:
		room.controls.request.tooltip_text = ""
		for i: int in 64:
			await step_room()
	if "--speech-check" in OS.get_cmdline_user_args():
		await speech_sample()
		if failed:
			quit(1)
			return
	else:
		if not film:
			room.controls.request.text = "Liya, could you walk to the bed please?"
		press_enter()
		verify(not room.controls.request.has_focus(),"Enter did not return control")
	verify(w.roam.destination=="near_bed" and room.nav.opening,"Missing door plan")
	await finish_walk("bed")
	var first: Vector3 = w.position
	verify(first.x>room.bed.position.x and room.pocket_progress==1.,"Did not approach bed through the door")
	verify(absf(angle_difference(w.yaw,PI*.5))<.02,"Did not face the bed")
	if film:
		for i: int in 90:
			await step_room()
		quit(int(failed))
		return
	submit("walk to the sofa")
	await finish_walk("sofa")
	submit("walk to bed")
	await finish_walk("bed")
	verify(first.distance_to(w.position)>1.,"Did not choose a closer side of the bed")
	submit("walk to the wardrobe")
	for i: int in 36:
		await step_room()
	submit("stop")
	for i: int in 64:
		await step_room()
	verify(not w.roam.guided() and w.roam.velocity.is_zero_approx(),"Stop did not interrupt")
	# A door that was open on the outbound trip is now closed.
	room.pocket_open = false
	for i: int in 80:
		await step_room()
	verify(room.pocket_progress==0.,"Door did not close for the return trip")
	submit("walk to the wardrobe")
	verify(room.nav.opening,"Missed closed door on return")
	await finish_walk("wardrobe")
	verify(room.pocket_progress==1.,"Walked through closed door")
	submit("walk to bed")
	for i: int in 18:
		await step_room()
	# Block the planned segment *after* planning, with enough space on
	# either side for a new route. The original destination remains valid.
	var block: StaticBody3D = obstacle(Vector3(1.30,0.,-1.30),Vector3(.34,1.,.48))
	await finish_walk("bed",block)
	verify(room.nav.retries>0 and absf(w.position.x-first.x)<.015 and absf(w.position.z-room.bed.position.z)<.64,"Lost the bed during replanning")
	block.queue_free()
	await physics_frame
	var barrier: StaticBody3D = obstacle(Vector3(2.12,0.,-1.30),Vector3(.14,1.,1.5))
	await physics_frame
	submit("walk to the wardrobe")
	verify(w.roam.blocked and not w.roam.guided(),"Unreachable room accepted")
	barrier.queue_free()
	await physics_frame
	submit("go to the desk")
	await finish_walk("desk")
	verify(w.position.distance_to(room.corner.position)<1.2,"Not near the desk")
	submit("walk to the gaming chair")
	await finish_walk("desk")
	verify(absf(w.position.distance_to(room.corner.chair.global_position)-.81)<.01,"Not near the chair")
	var blocked_seat: StaticBody3D = obstacle(room.chair_stance(),Vector3(.24,1.,.21))
	await physics_frame
	submit("use the computer")
	verify(w.roam.blocked and not w.roam.guided(),"Explicit goal was silently replaced")
	room.goals.recent.clear()
	room.set_clock_hour(14.)
	submit("you decide")
	verify(w.roam.destination=="near_window","Did not choose an accessible alternative")
	blocked_seat.queue_free()
	await physics_frame
	submit("walk to the sofa")
	for i: int in 26:
		await step_room()
	submit("walk to the window")
	await finish_walk("window")
	submit("sit on the sofa")
	for i: int in 1200:
		await step_room()
		if done("sofa"):
			break
	verify(done("sofa"),"Sofa action did not run")
	room.set_clock_hour(23.)
	submit("you decide")
	verify(room.next_visit=="bed","Missing night choice")
	for i: int in 1800:
		await step_room()
		if done("bed"):
			break
	verify(done("bed"),"Could not execute the chosen goal")
	verify(worst<.09,"Discontinuous hip motion")
	print("ROOM GOALS passed ",not failed," peak hip step ",worst)
	quit(int(failed))
