extends "res://check_bed_walk.gd"
## Run the real route, chair and input handlers with the reviewed local rig.
var arm_peak: Vector3 = Vector3.ZERO

func check_arm_pose(writing: Room.Writer) -> void:
	for slot: int in [12,19]:
		var s: float = -1. if slot==12 else 1.
		var elbow: Vector3 = writing.joint(slot-1)
		var upper: Vector3 = writing.joint(slot-2).direction_to(elbow)
		var along: Vector3 = elbow.direction_to(writing.joint(slot))
		var hinge: Vector3 = s*upper.cross(along).normalized()
		var hand: Basis = writing.rig.get_bone_global_pose(writing.motion.bones[slot]).basis.orthonormalized()
		var lower: Basis = writing.rig.get_bone_global_pose(writing.motion.bones[slot-1]).basis.orthonormalized()
		var deviation: float = absf(asin(clampf(hand.x.dot(lower.z),-1.,1.)))
		arm_peak = arm_peak.max(Vector3(along.angle_to(s*hand.x),hinge.angle_to(lower.y),deviation)*180./PI)

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.computer.set_process(false)
	await physics_frame
	await physics_frame
	w = room.wardrobe
	w.wear("Original")
	room.command("bed")
	room.command("rest_right")
	room.command("sleep")
	action = w.lounge
	nap = action.sleep
	rest_until_ready()
	var previous_chair: Vector3 = room.corner.chair.position
	room.command("desk")
	verify(room.next_visit=="desk" and room.resume_walk,"Desk skipped the wake-up")
	for i: int in 1760:
		await physics_frame
		room._physics_process(STEP)
		if (room.pc_user and not room.transfer.busy()) or w.roam.blocked:
			break
	if not room.pc_user:
		push_error("Did not reach the chair: %s mode %s yaw %s blocked %s"%[room.viewer.position,room.mode,w.yaw,w.roam.blocked])
		quit(1)
		return
	var user: Room.ComputerUser = room.pc_user
	var pc: Room.Computer = room.computer
	verify(user.demo,"The connected PC activity did not start")
	user.end_demo()
	verify(room.writer.using_pc and not w.active and not w.roam.active and not nap.bed,"Seat transfer")
	verify(not room.writer.book.visible and pc.shift==0.,"Diary in keyboard space")
	pc.screen.note = "keep this"
	pc.screen.writing = true
	var original_wallpaper: bool = pc.screen.spring
	room.command("pc_demo")
	var types: Array[int] = []
	var travel: float = 0.
	var buttons: int = 0
	var clicking: bool = false
	var message: String = ""
	for i: int in 900:
		pc._process(STEP)
		user.advance(STEP)
		check_arm_pose(room.writer)
		if user.down>.97 and user.active>=0:
			var finger: int = user.side*5+user.digit
			if not types.has(finger):
				types.append(finger)
		var click: bool = pc.buttons[0].rotation.x>.012
		if click and not clicking:
			buttons += 1
			verify(pc.gripping,"Click without mouse contact")
		clicking = click
		travel = maxf(travel,pc.mouse.position.distance_to(pc.MOUSE))
		if user.demo:
			message = pc.screen.sample_text
	verify(user.strikes==user.SAMPLE.length() and message==user.SAMPLE and not user.demo,"Demo did not finish")
	verify(types.size()>=7 and buttons==3 and travel>.035,"Missing individual keystrokes, travel or clicks")
	verify(pc.screen.note=="keep this" and pc.screen.writing and pc.screen.spring==original_wallpaper,"Demo changed the note or wallpaper")
	room.command("pc_demo")
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_K
	event.unicode = 107
	room.desk_input(event)
	verify(not user.demo and pc.screen.note=="keep thisk","Taking over the demo lost input")
	for i: int in 55:
		pc._process(STEP)
		user.advance(STEP)
	verify(user.strikes==user.SAMPLE.length()+1,"Manual keystroke")
	for n: int in 3:
		room.command("pc_view")
		room.update_view()
		var uv: Vector2 = Vector2(.25+.25*n,.4)
		var theta: float = (.5-uv.x)*.84/.9
		var screen: Vector3 = pc.CURVE+Vector3(.8988*sin(theta),(.5-uv.y)*.36,.8988*cos(theta))
		pc.move_pointer(room.eye,room.eye.unproject_position(pc.to_global(screen)))
		verify(pc.screen.pointer.distance_to(uv*pc.screen.SIZE)<.5,"Curved cursor mapping")
	pc.press_button(1)
	var right: bool = false
	for i: int in 75:
		pc._process(STEP)
		user.advance(STEP)
		right = right or pc.buttons[1].rotation.x>.012
	verify(right and pc.gripping,"Secondary mouse click")
	var wheel: float = pc.wheel.rotation.x
	user.scroll(1.)
	for i: int in 36:
		pc._process(STEP)
		user.advance(STEP)
	verify(absf(angle_difference(wheel,pc.wheel.rotation.x)-.41)<.001 and user.scroll_contact==0.,"Wheel travel")
	for i: int in pc.keys.size():
		var count: int = user.strikes
		user.queue_key(i)
		for t: int in 54:
			pc._process(STEP)
			user.advance(STEP)
			check_arm_pose(room.writer)
			if user.active<0 and user.keys.is_empty():
				break
		verify(user.strikes==count+1,"Missed key "+pc.LEGENDS[i])
		verify(user.error<.002,"Unreachable key "+pc.LEGENDS[i])
		if user.error>.002:
			break
	print("PC demo fingers ",types," clicks ",buttons," max errors ",user.error," ",user.mouse_error," arm ",room.writer.reach_error)
	print("Wrist bend, forearm roll and deviation in degrees ",arm_peak)
	verify(arm_peak.x<40. and arm_peak.y<86. and arm_peak.z<26.,"Wrist or forearm exceeded seated rig limits")
	verify(user.error<.002 and user.mouse_error<.002 and room.writer.reach_error<.006,"Missed contact")
	room.command("liya_walk")
	for i: int in 420:
		await physics_frame
		room._physics_process(STEP)
		if w.roam.active and not room.transfer.busy():
			break
	var stance: Vector3 = room.chair_stance()
	verify(w.roam.active and w.position.distance_to(stance)<.001,"Did not resume walking by chair")
	verify(not pc.operated and room.corner.chair.position.distance_to(previous_chair)<.001,"Desk did not release chair")
	for i: int in 36:
		await steer(Vector2.ZERO)
	verify(w.position.distance_to(stance)<.002,"Drift by desk")
	room.command("bed")
	room.command("sleep")
	rest_until_ready()
	print("COMPUTER USER passed ",not failed)
	quit(int(failed))
