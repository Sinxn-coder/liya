extends SceneTree
const Room = preload("res://bedroom.gd")
const Cord = Room.Comfort.Cord
var room: Room
var failed: bool = false

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func exercise(target: float) -> void:
	var action: Room.Wardrobe.Draw = room.wardrobe.draw
	var previous: float = room.comfort.cord.coverage
	var samples: int = 0
	var minimum: Vector4 = Vector4.ONE
	var maximum: Vector4 = Vector4.ZERO
	var thumb: Vector2 = Vector2(INF,0.)
	var peak: float = 0.
	var last: Array[Quaternion] = []
	var missed: bool = false
	for i: int in 580:
		room.wardrobe.advance(1./60.)
		room.advance_window(1./60.)
		var now: float = room.comfort.cord.coverage
		for k: int in 3:
			var pose: Quaternion = action.rig.get_bone_pose_rotation(action.motion.bones[10+k])
			if i==0:
				last.append(pose)
			peak = maxf(peak,last[k].angle_to(pose))
			last[k] = pose
		if absf(now-previous)>.0001:
			samples += 1
			if action.contact<.999:
				missed = true
			for d: int in 4:
				var gap: float = action.finger_distance(room.wardrobe.actor,d)
				minimum[d] = minf(minimum[d],gap)
				maximum[d] = maxf(maximum[d],gap)
			var pad: float = action.finger_distance(room.wardrobe.actor,4)
			thumb.x = minf(thumb.x,pad)
			thumb.y = maxf(thumb.y,pad)
		previous = now
		if not action.moving:
			break
	print("Pulled to ",action.drawn," moving samples ",samples," grip error mm ",action.grip_error*1000.)
	print("Finger mm ",minimum*1000.," to ",maximum*1000.," thumb ",thumb*1000.," arm degrees/frame ",rad_to_deg(peak))
	for d: int in 4:
		verify(minimum[d]>.0138 and maximum[d]<.017,"Finger missed the bead or penetrated it")
	verify(thumb.x>.014 and thumb.y<.0175,"Thumb lost opposition")
	verify(peak<.25,"Sudden wrist or elbow rotation")
	verify(not missed and samples>30,"Moved without hand contact")
	verify(action.grip_error<.003,"Wrist missed chain")
	verify(is_equal_approx(action.drawn,target) and not action.moving,"Missed curtain stop")
	verify(is_equal_approx(float(room.materials["Floor"].get_shader_parameter("drawn")),target),"Light moved separately from the cloth")
	verify(room.comfort.cord.extension==0.,"Cord did not relax on release")

func wait_for_arrival(page: String) -> void:
	for i: int in 1900:
		await physics_frame
		room._physics_process(1./60.)
		var w: Room.Wardrobe = room.wardrobe
		if page=="cord" and w.draw.moving:
			return
		if room.mode==page and not w.reach.active() and not w.roam.guided() and not room.transfer.busy():
			return
	verify(false,"LIYA did not arrive for "+page)

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	room.set_clock_hour(23.9999)
	var lunar: Vector2 = room.materials["View"].get_shader_parameter("lunar")
	room.set_clock_hour(.0001)
	var after: Vector2 = room.materials["View"].get_shader_parameter("lunar")
	verify(lunar.distance_to(after)<.0001,"Moon jumped at midnight")
	for key: Node3D in [room.comfort.lamp_key,room.comfort.air_key]:
		room.eye.position = Vector3(.46,1.41,-.91)
		room.eye.look_at(Room.Comfort.PANEL)
		var before: bool = room.comfort.powered if key==room.comfort.lamp_key else room.comfort.running
		room.click_object(room.eye.unproject_position(key.global_position))
		verify(before==(room.comfort.powered if key==room.comfort.lamp_key else room.comfort.running),"Rocker moved before contact")
		await wait_for_arrival("liya_walk")
	verify(not room.comfort.powered and room.comfort.running,"Bedside switches missed")
	for i: int in 150:
		room.comfort.advance(1./60.)
	verify(room.comfort.display.visible and room.comfort.breeze>.94 and room.comfort.vane.rotation.x>.68,"AC failed to open")
	room.eye.position = Vector3(.46,1.41,-.91)
	room.eye.look_at(Room.Comfort.UNIT)
	room.click_object(room.eye.unproject_position(Room.Comfort.UNIT))
	for i: int in 240:
		room.comfort.advance(1./60.)
	verify(not room.comfort.running and room.comfort.breeze==0. and room.comfort.vane.rotation.x==0.,"AC failed to stop")
	room.wardrobe.wear("Original")
	room.eye.position = Vector3(.40,1.51,1.45)
	room.eye.look_at(Cord.CENTER)
	room.click_object(room.eye.unproject_position(Cord.CENTER))
	await wait_for_arrival("cord")
	if not room.wardrobe.draw.moving:
		push_error("Could not pick fixed chain")
		quit(1)
		return
	exercise(1.)
	room.ask_for_curtains(0.)
	exercise(0.)
	var top: Vector3 = Cord.CENTER+Vector3.BACK*Cord.R
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = room.eye.unproject_position(top)
	down.pressed = true
	room.mouse_button(down)
	down.position = room.eye.unproject_position(top+Vector3.DOWN*.47*Cord.TRAVEL)
	down.pressed = false
	room.mouse_button(down)
	var goal: float = room.curtain_goal
	verify(absf(goal-.47)<.035,"Cord drag missed the target")
	exercise(goal)
	room.show_furniture("wardrobe")
	await wait_for_arrival("wardrobe")
	verify(not room.wardrobe.draw.at_window and room.wardrobe.position==Room.Wardrobe.CENTER,"Rig did not return to wardrobe")
	room.ask_for_curtains(1.)
	await wait_for_arrival("cord")
	for i: int in 55:
		await physics_frame
		room._physics_process(1./60.)
	room.show_furniture("desk")
	await wait_for_arrival("desk")
	verify(not room.wardrobe.active and room.comfort.cord.extension==0.,"Interruption left the cord stretched")
	print("COMFORT passed ",not failed)
	quit(int(failed))
