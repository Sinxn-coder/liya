extends SceneTree
## Exercise the real wardrobe selection and both sofa entry paths.
const Room = preload("res://bedroom.gd")
const Wardrobe = Room.Wardrobe
var room: Room
var failed: bool = false
var capture: bool = "--review-dresses" in OS.get_cmdline_user_args()

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func step(count: int) -> void:
	for i: int in count:
		room.advance_pocket(1./60.)
		room.wardrobe.advance(1./60.)
		room.sofa.advance(1./60.)

func shot(key: String, pose: String, angle: float) -> void:
	if not capture:
		return
	room.angle_view = Vector2(angle,.207)
	room.update_view()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/sofa_%s_%s.png"%[key,pose])

func check_fit(key: String) -> void:
	var w: Wardrobe = room.wardrobe
	var expected: String = "RoseSet" if key in Wardrobe.Room.SET_IDS else key
	verify(w.choice==expected and not w.changing(),"Selection lost for "+key)
	if key in Wardrobe.Room.SET_IDS:
		verify(Wardrobe.Room.SET_IDS[w.satin_index]==key,"Lost colour for "+key)
	verify(w.garment.visible==(expected!="Original"),"Garment visibility for "+key)
	if w.garment.visible:
		verify(w.garment.mesh==w.tailor(expected),"Wrong pattern for "+key)
	var shorts: bool = w.shorts_mesh.get_surface_override_material(w.shorts_surface)==w.shorts_original
	verify(shorts==Wardrobe.with_shorts(expected),"Wrong shorts for "+key)
	verify(w.actor.body_skin.get_shader_parameter("under_shorts")==shorts,"Wrong seam mask for "+key)

func return_to_mirror() -> void:
	room.command("wardrobe")
	for i: int in 1800:
		if room.mode=="wardrobe":
			break
		await physics_frame
		room._physics_process(1./60.)
	verify(room.mode=="wardrobe" and room.wardrobe.position.distance_to(Wardrobe.CENTER)<.01,
		"Missed the mirror in %s at %s goal %s next %s door %.2f status %s"%[room.mode,room.wardrobe.position,
		room.wardrobe.roam.destination,room.next_visit,room.pocket_progress,room.controls.status_text.text])

func check_walk(speed: float, change_speed: bool) -> int:
	var w: Wardrobe = room.wardrobe
	await return_to_mirror()
	room.pocket_open = false
	room.advance_pocket(2.)
	var slider: HSlider = room.controls.sliders["walk_speed"]
	slider.value = speed
	room.command("sofa_liya")
	var route: Wardrobe.Lounge.Route = w.tee.route
	var reached: bool = false
	var last_yaw: float = w.yaw
	var last: Vector3 = w.position
	var ticks: int = 0
	var slowest: float = INF
	var fastest: float = 0.
	var has_turn: bool = false
	var crossed: bool = false
	while route.active and ticks<1500:
		if change_speed and ticks==100:
			slider.value = 1.65
		if change_speed and ticks==265:
			slider.value = .65
		step(1)
		ticks += 1
		var speed_now: float = w.position.distance_to(last)*60.
		if route.drive>.96:
			slowest = minf(slowest,speed_now)
			fastest = maxf(fastest,speed_now)
		if w.position.x<0. and w.yaw<1. and route.active:
			has_turn = true
		if absf(w.position.x-2.39)<.14:
			verify(room.pocket_progress==1.,"Reached the door before it opened")
			crossed = true
		verify(speed_now<2.6 and absf(w.yaw-last_yaw)<.092,"Abrupt stride or turn")
		verify(w.lounge.joint(15).x-w.lounge.joint(8).x>.125,"Crossed the feet")
		verify(w.lounge.joint(14).x-w.lounge.joint(7).x>.11,"Crossed the knees")
		last = w.position
		last_yaw = w.yaw
	reached = w.position.distance_to(w.lounge.mark)<.001 and absf(w.yaw)<.001
	verify(reached and has_turn and crossed,"Did not turn into the final stance")
	verify(fastest>slowest*1.12,"No variation in stride")
	step(1)
	verify(w.swing<0 and w.lounge.time>0.,"Second pivot after arrival")
	step(150)
	verify(w.lounge.time==Wardrobe.Lounge.SETTLED,"Speed control interrupted the sit")
	print("Walk speed ",speed," changed ",change_speed," ticks ",ticks)
	return ticks

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.controls.hide()
	room.set_clock_hour(15.5)
	await physics_frame
	await physics_frame
	var w: Wardrobe = room.wardrobe
	var keys: Array[String] = ["WeddingDress","Sundress","KnitDress","StarryDress","StrawberryDress","SwimDress","LilacDress"]
	if not capture:
		keys.append_array(["SailorTop","CatTee","Hoodie","Swimsuit","Original"])
		keys.append_array(Wardrobe.Room.SET_IDS)
	for key: String in keys:
		await return_to_mirror()
		if not w.active:
			push_error("Missing LIYA rig")
			quit(1)
			return
		room.command("wear_"+key)
		if key=="KnitDress":
			w.end_change(true)
		if key=="Hoodie":
			w.end_change(true)
			room.command("hood")
		room.command("sofa")
		room.adjust("lean",.32)
		room.command("sofa_liya")
		if key=="WeddingDress" and not capture:
			verify(room.sofa_pending and not w.lounge.active,"Did not wait for dressing")
			verify(room.controls.buttons["sofa_liya"].text=="Queued","Missing queue feedback")
			for i: int in 2400:
				room._physics_process(1./60.)
				if not room.sofa_pending:
					break
			verify(not room.sofa_pending,"Did not leave after changing")
		elif room.sofa_pending:
			var finish: InputEventKey = InputEventKey.new()
			finish.keycode = KEY_ENTER
			room.shortcut(finish)
		check_fit(key)
		verify(w.lounge.active and (not w.tee.carried or not w.tee.carried.visible),"Sofa transfer failed for "+key)
		if key=="Hoodie":
			verify(not w.hood_up,"Hood position lost")
		verify(w.lounge.from_wardrobe and w.position.distance_to(Wardrobe.CENTER)<.01,"Did not start at the mirror")
		var crossed: bool = false
		var last: Vector3 = w.position
		# Include the stop to reach, slide and release a closed pocket door.
		for tick: int in 860:
			step(1)
			verify(w.position.distance_to(last)<.04,"Jumped along aisle")
			last = w.position
			if absf(last.x-2.39)<.14:
				verify(room.pocket_progress==1. and absf(last.z+1.30)<.024,"Closed or missed doorway")
				crossed = true
			if w.lounge.time>=.88:
				break
		verify(crossed,"Did not cross doorway")
		await shot(key,"bend",2.10)
		step(135)
		check_fit(key)
		verify(w.lounge.time==Wardrobe.Lounge.SETTLED,"Sit unfinished for "+key)
		await shot(key,"sit",2.58)
		await shot(key,"front",PI)
		await shot(key,"left",3.41)
		await shot(key,"profile",1.57)
		room.adjust("lean",1.)
		step(80)
		await shot(key,"lean",1.78)
		room.command("sit")
		step(152)
		check_fit(key)
		verify(w.lounge.time==0.,"Did not stand for "+key)
		print("Outfit ",key," completed")
	await return_to_mirror()
	room.command("wear_LilacDress")
	room.command("walk")
	room.eye.position = Room.SOFA_CENTER+Vector3(.29,1.35,-1.67)
	var target: Vector3 = Room.SOFA_CENTER+Vector3(.11,.445,-.17)
	room.eye.look_at(target)
	room.click_object(room.eye.unproject_position(target))
	verify(w.lounge.active and w.choice=="LilacDress","Walk click lost pending dress")
	await return_to_mirror()
	verify(w.choice=="LilacDress" and not w.lounge.active,"Return to mirror lost dress")
	room.command("wear_Sundress")
	room.command("sofa")
	room.command("sofa_liya")
	room.command("sit")
	verify(room.sofa_pending and not room.sofa.seated,"First-person input interrupted dressing")
	var cancel: InputEventKey = InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	room.shortcut(cancel)
	verify(not room.sofa_pending and not w.lounge.active and w.choice=="LilacDress","Cancel lost the previous outfit")
	verify(room.controls.buttons["sofa_liya"].text=="Liya sit","Queue label persisted")
	if not capture:
		var slow: int = await check_walk(.4,false)
		var brisk: int = await check_walk(1.8,false)
		var varied: int = await check_walk(1.,true)
		verify(slow>varied and varied>brisk,"Speed slider did not change duration")
	print("SOFA OUTFITS passed ",not failed)
	quit(int(failed))
