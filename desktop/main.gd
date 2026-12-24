extends Node3D

const House = preload("res://house.gd")
const Companion = preload("res://liya.gd")
var home: House = House.new()
var liya: Companion = Companion.new()
var laptop: bool = "--laptop" in OS.get_cmdline_user_args()
var replay_laptop: bool = "--laptop-test" in OS.get_cmdline_user_args()
var task_started: bool = false
var task_done: bool = false
var next_input: float = 1.
var eye: Camera3D = Camera3D.new()
var player: CharacterBody3D = CharacterBody3D.new()
var socket: WebSocketPeer = WebSocketPeer.new()
var status: Label = Label.new()
var expression_name: Label = Label.new()
var answer: Label = Label.new()
var entry: LineEdit = LineEdit.new()
var help: Label = Label.new()
var pending_verify: bool = false
var idle_time: float = 0
var autonomous := true
var life := preload("res://life.gd").new()
var life_test := "--life-test" in OS.get_cmdline_user_args()
var normal := false
var suspended_render := false
var desk_view := 0.0
var desk_side := 1.0
var cut_view := false
var close_desk := false
var queued_media := 0
var hardware_test := "--hardware" in OS.get_cmdline_user_args()
var desk_test := "--desk-film" in OS.get_cmdline_user_args()
var first: bool = false
var kitchen_view := false
var kitchen_lens := 55.0
var portrait: bool = false
var bedroom: bool = "--bed-review" in OS.get_cmdline_user_args()
var changing_view: float = 0
var bed_lens: float = 54
var saved_lens: float = 60
var face_review: bool = "--expressions" in OS.get_cmdline_user_args()
var online: bool = false
var connected: bool = false
var clock: float = 0
var reconnect: float = 0
var cap: int = 60
var port: String = OS.get_environment("LIYA_PORT")
var secret: String = OS.get_environment("LIYA_TOKEN")
var film: bool = "--film" in OS.get_cmdline_user_args()
var orbit: bool = false
var azimuth: float = 0
var sensitivity: float = 0.002
var quality: int = 1
var stairs: bool = "--stairs" in OS.get_cmdline_user_args()
var trial: bool = "--profile" in OS.get_cmdline_user_args()
var soak: bool = "--soak" in OS.get_cmdline_user_args()
var probe: FileAccess
var action_capture: FileAccess
var frames: Array[float] = []
var tick: int = 0
var demo: bool = "--benchmark" in OS.get_cmdline_user_args()
var stage: int = 0
var sun: DirectionalLight3D = DirectionalLight3D.new()

func _ready() -> void:
	OS.unset_environment("LIYA_TOKEN")
	Engine.max_fps = cap
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	pano.panorama = load("res://nature/garden_nook_2k.hdr")
	pano.energy_multiplier = 0.36
	env.sky = Sky.new()
	env.sky.sky_material = pano
	env.background_color = Color("bce3ec")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffefe3")
	env.ambient_light_energy = 0.68
	get_viewport().msaa_3d = Viewport.MSAA_4X
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.77
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.86
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 0.62
		env.ssao_intensity = 2.5
		env.ssil_enabled = true
		env.ssil_radius = 1.7
		env.glow_enabled = true
		env.glow_intensity = 0.34
	eye.environment = env
	add_child(sun)
	sun.rotation_degrees = Vector3(-36,147,0)
	sun.light_color = Color("ffdfaa")
	sun.light_energy = 1.05
	sun.light_angular_distance = 1.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30
	add_child(home)
	home.build()
	add_child(player)
	player.collision_mask = 3
	var body: CollisionShape3D = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.height = 1.72
	shape.radius = 0.24
	body.position.y = 0.88
	body.shape = shape
	player.add_child(body)
	player.position = Vector3(1.6,0.06,3.2)
	add_child(eye)
	eye.fov = 54
	if "--casting" in OS.get_cmdline_user_args():
		for unused: Node in [liya.agent,liya,status,answer,entry,help]:
			unused.free()
		set_process_input(false)
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)
		var casting := preload("res://casting.gd").new()
		add_child(casting)
		casting.start(eye)
		return
	add_child(liya)
	liya.position = Vector3(0,0.01,0.65)
	liya.setup(eye,home.door)
	liya.actions = home.actions
	liya.intent.anchors = home.anchors
	liya.swivel = home.swivel
	liya.computer = home.computer
	liya.kitchen_work = home.kitchen.worker
	if desk_test:
		normal = false
		visit(5)
	normal = not (desk_test or film or trial or stairs or demo or soak)
	for flag: String in ["--routes","--kinematics","--portraits","--task-test","--live-test"]:
		if flag in OS.get_cmdline_user_args():
			normal = false
	if "--cup" in OS.get_cmdline_user_args():
		normal = false
		liya.travel("Cup",home.actions.Cup.point)
	liya.automatic_gestures = normal
	if normal or life_test:
		life.start(life_test)
		if life_test and "--closed" in OS.get_cmdline_user_args():
			home.door.position.x = 0
			life.unfinished = "Garden"
		liya.obstacle = player
	eye.position = Vector3(0.95,1.42,4.18)
	eye.look_at(Vector3(-0.47,1.04,0.45))
	build_ui()
	if laptop:
		autonomous = false
		entry.hide()
		home.computer.manual_task = true
		home.computer.mouse_grip.next_use = 9
		status.text = "LIYA    /    Laptop practice"
		answer.position = Vector2(32,643)
	profile(1)
	if stairs:
		first = true
		player.position = Vector3(8.56,0.1,4.69)
		eye.rotation.y = PI
	if trial:
		profile(1)
	if film:
		set_process_input(false)
		entry.visible = false
		status.visible = false
		for item: Node in get_children():
			if item is Label:
				item.visible = false
	if "--routes" in OS.get_cmdline_user_args():
		run_routes()
	if "--portraits" in OS.get_cmdline_user_args():
		portraits()
	if "--bake-legs" in OS.get_cmdline_user_args():
		action_capture = FileAccess.open("res://../.local/world/leg-capture.jsonl",FileAccess.WRITE)
	if "--kinematics" in OS.get_cmdline_user_args():
		probe = FileAccess.open("res://../.local/kinematics.csv",FileAccess.WRITE)

func portraits() -> void:
	first = false
	set_process(false)
	for item: Node in get_children():
		if item is Control:
			item.hide()
	var center: Vector3 = liya.position + Vector3.UP * 1.34
	if liya.free3:
		center.y += 0.095
	eye.position = center + Vector3(0.18,0.12,1.06)
	eye.look_at(center)
	eye.fov = 43
	for index: int in range(3):
		liya.look(index)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var path: String = ("res://../docs/overhaul/iris%d.png" if liya.iris else "res://../docs/overhaul/look%d.png") % index
		if liya.free3:
			path = "res://../.local/free3-%d.png" % index
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	get_tree().quit()

func run_routes() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var failures: int = 0
	for index: int in [1,0,2,4,5,3,0]:
		visit(index)
		var distance: float = liya.distance_walked
		var max_step: float = 0
		for frame: int in 1900:
			var before: Vector3 = liya.position
			await get_tree().physics_frame
			max_step = maxf(max_step,liya.position.distance_to(before))
			if liya.position.distance_to(liya.goal)<0.15:
				break
		var error: float = liya.position.distance_to(liya.goal)
		print("ROUTE ",liya.target_name," error ",error," travelled ",liya.distance_walked-distance," max step ",max_step," at ",liya.position)
		if error>0.16 or max_step>0.025:
			failures += 1
		if index == 3:
			# Allow for braking, the two-step reversal and the seated transition.
			for i: int in 216:
				await get_tree().physics_frame
				if liya.activity.phase=="complete":
					break
			print("SOFA ",liya.activity.phase," seated ",liya.sit," gap ",liya.position.distance_to(liya.goal))
			if liya.sit<0.95 or liya.activity.phase!="complete" or liya.position.distance_to(liya.goal)>0.18:
				failures += 1
	for repeat: int in 2:
		liya.travel("Screen",Vector3.ZERO)
		for frame: int in 760:
			await get_tree().physics_frame
			if liya.activity.phase in ["complete","blocked"]:
				break
		print("SCREEN ",home.door.position.x," phase ",liya.activity.phase," hand gap ",liya.motion.contact_error," ft ",liya.motion.drift," at ",liya.position)
		if liya.motion.drift>0.025 or liya.motion.contact_error>0.015:
			failures += 1
		if liya.activity.phase!="complete" or absf(home.door.position.x-repeat*2.4)>0.05:
			failures += 1
	liya.travel("Screen",Vector3.ZERO)
	for frame: int in 300:
		await get_tree().physics_frame
		if not liya.activity.interruptible:
			break
	visit(0)
	for frame: int in 600:
		await get_tree().physics_frame
		if liya.target_name=="Tea" and liya.position.distance_to(home.anchors.Tea)<0.16:
			break
	print("INTERRUPT ",liya.target_name," screen ",home.door.position.x)
	if liya.position.distance_to(home.anchors.Tea)>0.16 or absf(home.door.position.x)>0.04:
		failures += 1
	visit(6)
	for frame: int in 2300:
		await get_tree().physics_frame
		if liya.position.y>3.17 and liya.stair_dir==0:
			break
	print("ASCEND ",liya.position)
	if liya.position.y<3.17:
		failures += 1
	visit(0)
	for frame: int in 2300:
		await get_tree().physics_frame
		if liya.position.distance_to(home.anchors.Tea)<0.16:
			break
	print("RETURN ",liya.position)
	if liya.position.distance_to(home.anchors.Tea)>0.18:
		failures += 1
	print("ROUTE FAILURES ",failures)
	get_tree().quit(failures)

func label(node: Label, p: Vector2, size: int) -> void:
	add_child(node)
	node.position = p
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",Color("fff6de"))
	node.add_theme_constant_override("outline_size",5)
	node.add_theme_color_override("font_outline_color",Color("231927aa"))

func build_ui() -> void:
	label(status,Vector2(32,25),18)
	label(expression_name,Vector2(32,440),18)
	status.text = "L I Y A     /     Local world"
	label(help,Vector2(32,68),17)
	help.text = "WASD   Walk     •     Mouse   Look     •     C   Camera\nF8   Character   •   V   Palette   •   F6   Verify assets   •   L   Autonomy   •   H   Lift cup   •   X   Desk angle   •   B   Monitor   •   R   Door     •     G   Greet   •   J   Hands   •   K   Legs    •    T/Y/U   Kicks    •    I   Karate     •     E   Slide door     •     1–7   Tea / Garden / Kitchen / Sofa / Reading / Desk / Balcony\nM   Expression   •   Z   Face camera   •   F7   Upper body   •   F9   Bedroom\nN   Desk nap   •   P   Seated poses   •   F2   Code   •   F3   Music   •   F4   Film   •   F5   Mute\nO   Orbit (right drag)   •   [ ]   Lens   •   - =   Mouse   •   Q   Quality     •     Esc   Cancel / release mouse"
	help.visible = false
	label(answer,Vector2(32,480),21)
	answer.size = Vector2(1030,140)
	answer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer.clip_text = true
	add_child(entry)
	entry.position = Vector2(30,650)
	entry.size = Vector2(720,42)
	entry.max_length = 2048
	entry.placeholder_text = "Enter   •   Talk to Liya"
	entry.editable = false
	entry.text_submitted.connect(submit)
	var keys: Label = Label.new()
	label(keys,Vector2(790,661),16)
	keys.visible = not laptop
	keys.text = "C   Explore      G   Wave      F1   Controls"

func submit(value: String) -> void:
	if online and value.strip_edges() != "":
		if value.to_lower().strip_edges() in ["thank you","thanks","thanks liya","thank you liya"]:
			life.appreciate()
		idle_time = 0
		answer.text = ""
		rpc_send("chat.send",{"text":value})
		entry.clear()
	entry.release_focus()

func rpc_send(method: String, params: Dictionary) -> void:
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify({"jsonrpc":"2.0","method":method,"id":method,"params":params}))

func network(dt: float) -> void:
	if port.is_empty():
		return
	reconnect -= dt
	socket.poll()
	if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		online = false
		connected = false
		entry.editable = false
		status.text = "L I Y A     /     Local world"
		if reconnect < 0:
			reconnect = 3
			socket = WebSocketPeer.new()
			socket.handshake_headers = PackedStringArray(["Authorization: Bearer "+secret])
			socket.connect_to_url("ws://127.0.0.1:"+port+"/v1")
	elif socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		if not connected:
			connected = true
			rpc_send("health",{})
		while socket.get_available_packet_count()>0:
			var packet: Dictionary = JSON.parse_string(socket.get_packet().get_string_from_utf8())
			if packet.has("error"):
				answer.text = packet.error.message
			elif packet.get("id","") == "health":
				online = packet.result.get("agy_found",false)
				print("IPC health ",packet.result)
				if "--task-test" in OS.get_cmdline_user_args():
					request_check()
				if online and "--live-test" in OS.get_cmdline_user_args():
					submit("Hello Liya! Please greet me with one short sentence about spring.")
				entry.editable = online
				status.text = "L I Y A     /     Runtime online     ·     "+("CLI found" if online else "AI offline")
			elif packet.get("method","") == "asset.event":
				answer.text = "Local integrity check   ·   "+packet.params.state+"   ·   "+packet.params.detail
				home.computer.monitor.text = "Integrity check   /   "+str(packet.params.state)+"   "+str(packet.params.detail).left(35)
				home.computer.refresh()
				print("TASK ",packet.params.state," ",packet.params.detail)
			elif packet.get("method","") == "chat.event":
				liya.listening = packet.params.state=="Connecting"
				if packet.params.state=="Streaming":
					liya.speaking = 3.1
				answer.text = (answer.text+packet.params.get("text","")).right(380)
				if packet.params.state.ends_with("reply received"):
					life.conversation(answer.text)
				if demo:
					print("CHAT ",packet.params.state," characters ",answer.text.length())
				status.text = "L I Y A     /     "+packet.params.get("state","Streaming")

func _input(event: InputEvent) -> void:
	if laptop:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE:
				get_tree().quit()
			elif event.keycode==KEY_6 and not task_started:
				task_started = true
				visit(5)
			elif event.keycode==KEY_R and task_done:
				get_tree().reload_current_scene()
			elif liya.desk_weight>.998:
				home.computer.accept_character(String.chr(event.unicode))
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			if home.computer.strikes==9:
				home.computer.mouse_requested = true
		return
	if kitchen_view and not entry.has_focus():
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and (liya.position.distance_to(home.anchors.Kitchen)<.45 or liya.target_name=="KitchenWork"):
			home.kitchen.request(liya,home.kitchen.pick(eye,event.position))
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_C,KEY_O,KEY_F9]:
			if event.keycode==KEY_ESCAPE and home.kitchen.view!="":
				home.kitchen.request(liya,"")
				return
			leave_kitchen()
			if event.keycode==KEY_ESCAPE:
				return
	if bedroom and event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				home.bedding.pick(eye,event.position)
			else:
				home.bedding.release()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			home.bedding.lift = clampf(home.bedding.lift+(.075 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.075),.025,.65)
		return
	if bedroom and event is InputEventMouseMotion and home.bedding.held>=0:
		home.bedding.target = home.bedding.project(eye,event.position,home.bedding.hit.y)
		return
	if event is InputEventMouseMotion and first and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		eye.rotation.y -= event.relative.x*sensitivity
		eye.rotation.x = clampf(eye.rotation.x-event.relative.y*sensitivity,-1.4,1.4)
	if orbit and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		azimuth -= event.relative.x*sensitivity
	if event is InputEventMouseButton and event.pressed and event.position.y < 630:
		if eye.unproject_position(liya.position+Vector3.UP).distance_to(event.position)<110:
			liya.greeting = 2.8
		elif first:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if bedroom and not entry.has_focus():
		if event.keycode in [KEY_F9,KEY_ESCAPE]:
			home.bedding.release()
			bedroom = false
			eye.fov = bed_lens
			cut_view = true
			expression_name.text = ""
		elif event.keycode==KEY_F10:
			home.bedding.reset()
		return
	if event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		entry.release_focus()
		if pending_verify:
			pending_verify = false
			answer.text = "Verification cancelled"
			visit(0)
		rpc_send("chat.cancel",{})
		return
	if entry.has_focus():
		return
	match event.keycode:
		KEY_V: liya.look((liya.shade+1)%3)
		KEY_F9:
			if home.bedding.pieces.size()==3:
				bed_lens = saved_lens if portrait else eye.fov
				portrait = false
				first = false
				orbit = false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				bedroom = true
				expression_name.text = "Drag bedding     •     Scroll to lift     •     F10 reset     •     F9 back"
		KEY_F8:
			if not liya.switch_model():
				answer.text = "Local Ara model unavailable"
		KEY_L:
			autonomous = not autonomous
			if not autonomous:
				manual()
			answer.text = "Local routines on" if autonomous else "Local routines off"
		KEY_H:
			queued_media = 0
			manual()
			liya.travel("Cup",home.actions.Cup.point)
		KEY_B:
			close_desk = not close_desk
		KEY_X:
			desk_side = -desk_side
			cut_view = desk_view>.85
		KEY_F6:
			queued_media = 0
			home.computer.change(0)
			request_check()
		KEY_M:
			var mood: String = liya.expressions.cycle(0 if event.ctrl_pressed else (-1 if event.shift_pressed else 1))
			expression_name.text = mood+"    ·    Ctrl+M   Auto" if liya.expressions.selected else ""
		KEY_Z:
			portrait = not portrait
			if portrait:
				saved_lens = eye.fov
				first = false
			else:
				eye.fov = saved_lens
				cut_view = true
		KEY_N, KEY_P:
			manual()
			first = false
			orbit = false
			close_desk = false
			queued_media = 0
			if liya.target_name!="Desk":
				visit(5)
			var poses: RefCounted = liya.desk_pose
			if event.keycode==KEY_N:
				poses.requested = 0 if poses.requested==1 else 1
			else:
				poses.requested = maxi(2,poses.requested+1)%poses.LABELS.size()
			answer.text = poses.LABELS[poses.requested]
		KEY_F2, KEY_F3, KEY_F4:
			liya.desk_pose.requested = 0
			manual()
			first = false
			orbit = false
			queued_media = event.keycode-KEY_F2
			close_desk = queued_media>0
			if queued_media==0:
				home.computer.change(0)
			if liya.target_name!="Desk":
				visit(5)
		KEY_F5:
			home.computer.muted = not home.computer.muted
			home.computer.update_audio()
			answer.text = "Desk muted" if home.computer.muted else "Desk audio on"
		KEY_O:
			orbit = not orbit
			first = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		KEY_BRACKETLEFT: eye.fov = maxf(35,eye.fov-4)
		KEY_BRACKETRIGHT: eye.fov = minf(84,eye.fov+4)
		KEY_MINUS: sensitivity = maxf(0.0005,sensitivity-0.0005)
		KEY_EQUAL: sensitivity = minf(0.006,sensitivity+0.0005)
		KEY_F1: help.visible = not help.visible
		KEY_R:
			queued_media = 0
			manual()
			liya.travel("Screen",Vector3(0.54,0,-3.14))
		KEY_G: liya.greeting = 2.8
		KEY_F7:
			if liya.fingers and liya.motion.state in ["rest","wait"] and liya.karate.elapsed<0 and not liya.upper_motion.active:
				manual()
				liya.legs.exercise = -1
				liya.fingers.hold = 0
				answer.text = liya.upper_motion.play(maxi(0,liya.upper_motion.index)-1 if event.shift_pressed else liya.upper_motion.index+1)
		KEY_T, KEY_Y, KEY_U, KEY_I:
			if liya.legs and liya.motion.state in ["rest","wait"] and liya.karate.elapsed<0:
				manual()
				liya.legs.exercise = -1
				liya.fingers.hold = 0
				var action: int = [KEY_T,KEY_Y,KEY_U,KEY_I].find(event.keycode)
				liya.karate.start(action)
				answer.text = "Karate sequence" if action==3 else liya.karate.NAMES[action]
		KEY_K:
			if liya.legs and liya.motion.state in ["rest","wait"] and liya.karate.elapsed<0:
				manual()
				liya.legs.start()
		KEY_J:
			if liya.fingers and liya.desk_weight<.01 and not liya.shoes.changing:
				if event.ctrl_pressed:
					manual()
					liya.fingers.clasp()
					answer.text = "Hands   /   Interlace fingers"
				elif event.shift_pressed:
					manual()
					liya.fingers.exercise()
					answer.text = "Hands   /   Clench and release"
				else:
					answer.text = "Hands   /   "+liya.fingers.next_pose()
		KEY_ENTER:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if online:
				entry.grab_focus()
			else:
				answer.text = "AI unavailable. Local exploration is active."
		KEY_C:
			if portrait:
				eye.fov = saved_lens
				portrait = false
			first = not first
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if first else Input.MOUSE_MODE_VISIBLE
			eye.rotation = Vector3.ZERO
		KEY_E:
			if absf(player.position.z+4)>0.5 and absf(liya.position.z+4)>0.5:
				var target: float = 0 if home.door.position.x>1 else 2.4
				create_tween().tween_property(home.door,"position:x",target,0.62)
		KEY_Q:
			profile((quality+1)%3)
			answer.text = ["Low power","Balanced","Cinematic"][quality]
		_:
			var index: int = event.keycode-KEY_1
			if index>=0 and index<home.anchors.size():
				visit(index)
				if event.shift_pressed:
					liya.cruise = 2.77

func request_check() -> void:
	if connected:
		visit(5)
		pending_verify = true
		answer.text = "Asset verification queued   ·   Walking to desk"
	else:
		answer.text = "Local runtime unavailable"

func manual() -> void:
	idle_time = 0
	life.pause()
	liya.cruise = 1.19

func _exit_tree() -> void:
	life.save()

func leave_kitchen() -> void:
	if kitchen_view:
		eye.fov = kitchen_lens
		cut_view = true
		expression_name.text = ""
		kitchen_view = false

func visit(index: int) -> void:
	leave_kitchen()
	if index==2 and normal:
		first = false
		orbit = false
		kitchen_lens = eye.fov
		kitchen_view = true
		home.kitchen.request(liya,"")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if index!=5:
		queued_media = 0
	if index!=5 and home.computer.mode!=0:
		home.computer.change(0)
	manual()
	if pending_verify and index!=5:
		pending_verify = false
		answer.text = "Verification cancelled"
	var key: String = home.anchors.keys()[index]
	liya.travel(key,home.anchors[key])
	if index == 1 or liya.position.z < -3:
		create_tween().tween_property(home.door,"position:x",2.4,0.55)

func _physics_process(dt: float) -> void:
	home.bedding.update(dt)
	if action_capture and not liya.motion.state.is_empty():
		var sample: Array[float] = []
		for idx: int in liya.motion.bones:
			var q: Quaternion = liya.rig.get_bone_pose_rotation(idx)
			sample.append_array([q.x,q.y,q.z,q.w])
		var hip: Vector3 = liya.to_local(liya.rig.to_global(liya.rig.get_bone_global_pose(liya.motion.bones[0]).origin))/1.115
		action_capture.store_line(JSON.stringify([clock,hip.x,hip.y,hip.z,sample]))
	if "--legs" in OS.get_cmdline_user_args() and not liya.motion.state.is_empty() and (not film or DisplayServer.get_name()=="headless"):
		leg_sample()
	if probe and not liya.motion.state.is_empty():
		var fields: PackedStringArray = PackedStringArray([str(clock),liya.motion.state,liya.target_name,str(liya.rotation.y)])
		for id: int in [0,5,8,15,12,19,9,16,22,38]:
			var p: Vector3 = liya.rig.to_global(liya.rig.get_bone_global_pose(liya.motion.bones[id]).origin)
			fields.append_array(PackedStringArray([str(p.x),str(p.y),str(p.z)]))
		probe.store_csv_line(fields)
	var dir: Vector3 = Vector3.ZERO
	if first and not entry.has_focus():
		dir = Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).rotated(Vector3.UP,eye.rotation.y).normalized()
	if stairs:
		dir = Vector3.BACK if clock<2.98 else Vector3.ZERO
		if int(clock*10)>stage:
			stage += 1
			print("STAIR ",clock," ",player.position)
		if clock>3.4:
			get_tree().quit(0 if player.position.y>3.2 and player.position.z>10.6 else 2)
	var fall: float = player.velocity.y
	player.velocity = player.velocity.move_toward(dir*3,dt*15)
	player.velocity.y = minf(0,fall)-dt*12
	player.floor_snap_length = 0.28
	player.position.x = clampf(player.position.x,-15,15)
	player.position.z = clampf(player.position.z,-13.5,16)
	player.move_and_slide()

func update_laptop() -> void:
	var desk: Node3D = home.computer
	if not task_started:
		answer.text = "Press 6 to walk to the laptop"
	elif liya.desk_weight<.998:
		answer.text = "Heading to the desk"
	elif desk.accepted<9:
		answer.text = "Type   from math      •      "+desk.SOURCE.left(desk.accepted)+"_"
	elif desk.strikes<9:
		answer.text = "Typing…"
	elif desk.mouse_grip.clicks>0:
		if not task_done:
			print("LAPTOP COMPLETE ",desk.strikes," keys, ",desk.mouse_grip.clicks," click")
			task_done = true
		answer.text = "File selected      •      R to replay      •      Esc to exit"
	elif not desk.mouse_requested:
		answer.text = "Left-click to select main.py"
	else:
		answer.text = "Selecting main.py…"
	if replay_laptop and clock>=next_input and not task_done:
		next_input = clock+.4
		if not task_started or (liya.desk_weight>.998 and desk.accepted<9):
			var key_event: InputEventKey = InputEventKey.new()
			key_event.pressed = true
			key_event.keycode = KEY_6 if not task_started else KEY_NONE
			key_event.unicode = desk.SOURCE.unicode_at(desk.accepted)
			_input(key_event)
		elif desk.strikes==9 and not desk.mouse_requested:
			var click_event: InputEventMouseButton = InputEventMouseButton.new()
			click_event.pressed = true
			click_event.button_index = MOUSE_BUTTON_LEFT
			_input(click_event)

func _process(dt: float) -> void:
	if film and "--legs" in OS.get_cmdline_user_args() and not liya.motion.state.is_empty() and DisplayServer.get_name()!="headless":
		leg_sample()
	if normal or "--profile" in OS.get_cmdline_user_args():
		var minimized := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_MINIMIZED
		if minimized!=suspended_render:
			suspended_render = minimized
			home.computer.video.paused = minimized
			RenderingServer.render_loop_enabled = not minimized
			Engine.max_fps = 8 if minimized else cap
			if "--profile" in OS.get_cmdline_user_args():
				print("RENDER ",RenderingServer.render_loop_enabled)
	if laptop:
		update_laptop()
	else:
		network(dt)
	idle_time += dt
	if normal and liya.target_name!="Desk":
		if home.computer.mode!=0:
			home.computer.change(0)
	elif queued_media>0 and liya.desk_weight>=.99 and not suspended_render:
		home.computer.change(queued_media)
		queued_media = 0
	if pending_verify and liya.desk_weight>=0.99 and liya.target_name=="Desk":
		pending_verify = false
		if connected:
			rpc_send("asset.verify",{})
		else:
			answer.text = "Runtime disconnected   ·   Verification not started"
	if autonomous and not kitchen_view and home.computer.mode==0 and (normal or life_test) and (life.goal!="" or liya.activity==null or liya.activity.phase in ["complete","blocked"]) and idle_time>(.65 if life_test else 18.0) and not pending_verify and not liya.listening and liya.speaking<=0 and not entry.has_focus():
		life.tick(dt,liya,home,player.position)
	clock += dt
	if desk_test:
		if stage==0 and liya.desk_weight>=1:
			stage = 1
			print("DESK ",clock," wrist gap ",liya.wrist_gap," camera ",eye.position)
		if "--postures" in OS.get_cmdline_user_args() and stage>0:
			liya.desk_pose.requested = clampi(1+int((clock-12)/4),1,7) if clock<40 else 0
			for k: int in [1,2,3,4,5,10,11,12,17,18,19]:
				var joint: Transform3D = liya.rig.get_bone_global_pose(liya.motion.bones[k])
				if not joint.is_finite() or joint.basis.get_scale().distance_to(Vector3.ONE)>.002:
					push_error("Unstable seated joint %d at %.2f" % [k,clock])
					get_tree().quit(1)
					return
			if clock>42 and stage==1:
				stage = 2
				print("POSTURES complete, typing gap ",liya.wrist_gap)
				visit(0)
		elif hardware_test:
			if (Engine.get_process_frames()%3==0 or home.computer.pressed) and clock>6 and clock<52:
				seat_sample()
			if stage==1 and clock>22:
				stage = 2
				print("KEYSTROKES ",home.computer.strikes)
				home.computer.change(1)
			if stage==2 and clock>37:
				stage = 3
				print("MUSIC ",home.computer.video.stream_position)
				home.computer.change(2)
			if stage==3 and clock>47:
				print("MOVIE ",home.computer.video.stream_position)
				stage = 4
				visit(0)
		elif "--equipment" in OS.get_cmdline_user_args():
			if stage==0 and Engine.get_process_frames()%120==0:
				print("APPROACH ",liya.position," ",liya.activity.phase)
			if stage==1 and clock>43:
				stage = 2
				print("KEYSTROKES ",home.computer.strikes)
				home.computer.change(1)
			if stage==2 and clock>48:
				stage = 3
				print("MUSIC ",home.computer.video.stream_position)
				home.computer.change(2)
			if stage==3 and clock>53:
				print("MOVIE ",home.computer.video.stream_position)
				get_tree().quit()
		elif stage==1 and clock>13:
			desk_side = -1
			cut_view = true
			stage = 2
		if stage==2 and clock>18 and not hardware_test and "--equipment" not in OS.get_cmdline_user_args() and "--postures" not in OS.get_cmdline_user_args():
			print("WORK ",clock," wrist gap ",liya.wrist_gap," camera ",eye.position)
			visit(0)
			stage = 3
	elif film and life_test:
		azimuth = -.6+minf(clock,14)*.19-.88*smoothstep(15,24,clock)
	elif film and "--cup" in OS.get_cmdline_user_args():
		azimuth = 1.16
		if liya.activity and liya.activity.phase=="perform" and (liya.activity.elapsed<.85 or liya.activity.elapsed>3.38 or Engine.get_process_frames()%6==0):
			cup_sample()
	elif film:
		direct()
	if trial:
		sample_frame()
	elif soak:
		var now: int = Time.get_ticks_usec()
		if tick>0:
			frames.append((now-tick)/1000.0)
		tick = now
		if clock>stage*12:
			if stage>0:
				frames.sort()
				print("SOAK ",stage," frames ",frames.size()," p95 ",frames[int(frames.size()*0.95)]," position ",liya.position)
				frames.clear()
			if stage>=15:
				get_tree().quit()
				return
			visit([3,0,1,2,4][stage%5])
			stage += 1
	if first:
		eye.position = player.position+Vector3.UP*1.56
	else:
		var focus: Vector3 = liya.position+Vector3.UP*(1.04-0.32*liya.sit)
		var offset: Vector3 = Vector3(0.94+0.55*sin(clock*0.16),0.34,2.74)
		if orbit or (film and not desk_test):
			offset = Vector3(sin(azimuth)*3.13,0.23,cos(azimuth)*3.13)
		if film and "--cup" in OS.get_cmdline_user_args():
			offset *= 1-.59*smoothstep(4,6,clock)
			focus += Vector3(.1,.04,-.22)*smoothstep(4,6,clock)
		var near_desk := smoothstep(3.6,1.0,liya.position.distance_to(home.anchors.Desk))
		var desk_intent := near_desk if not orbit and (liya.target_name=="Desk" or liya.desk_weight>0 or liya.standing>0) else 0.0
		desk_view = lerpf(desk_view,desk_intent,1-exp(-dt*3.6))
		var seated := smoothstep(0,1,liya.sit)
		var desk_focus := liya.position+Vector3(0,1.23-.20*seated,.20*seated)
		var close_work: float = smoothstep(.22,.98,liya.desk_weight) if laptop else 0.
		desk_focus = desk_focus.lerp(Vector3(1.946,.928,9.622),close_work)
		focus = focus.lerp(desk_focus,desk_view)
		var desk_offset := Vector3(desk_side*(2.27-.78*seated),.43,.16+.52*seated)
		if laptop:
			desk_offset.x = -absf(desk_offset.x)
			desk_offset = desk_offset.lerp(Vector3(-.413,.345,-.41),close_work)
		offset = offset.lerp(desk_offset,desk_view)
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(focus,focus+offset,1,[liya.get_rid(),player.get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		var dest: Vector3 = hit.position-offset.normalized()*0.23 if hit else focus+offset
		eye.position = dest if cut_view else eye.position.lerp(dest,1-exp(-dt*4))
		cut_view = false
		eye.look_at(focus if "--cup" in OS.get_cmdline_user_args() else focus-Vector3.RIGHT*.32*(1-desk_view))
		if (close_desk or hardware_test and clock>11.7) and (hardware_test or desk_view>.93) and liya.desk_weight>.98:
			eye.position = Vector3(1.63,1.30,9.364)
			eye.look_at(Vector3(1.97,1.106,10.003))
			if hardware_test and clock<15:
				eye.position = Vector3(1.862,1.118,9.729)
				eye.look_at(Vector3(2,.844,9.591))
			elif hardware_test and clock>18 and clock<21:
				eye.position = Vector3(2.86,1.439,9.52)
				eye.look_at(Vector3(2,1.046,9.49))
		if film and "--karate" in OS.get_cmdline_user_args():
			var angle: float = 1.34-.82*smoothstep(2,7,clock)-1.87*smoothstep(8,13,clock)
			eye.position = liya.position+Vector3(sin(angle)*2.31,1.08,.23+cos(angle)*2.31)
			eye.look_at(liya.position+Vector3(0,.87,.26))
			eye.fov = 48
		if film and "--leg-demo" in OS.get_cmdline_user_args():
			var direction: float = .4+1.03*smoothstep(.8,4.4,clock)-2.1*smoothstep(5.1,11.4,clock)
			eye.position = liya.position+Vector3(sin(direction)*2.63,1.03,cos(direction)*2.63)
			eye.look_at(liya.position+Vector3.UP*.82)
			eye.fov = 42
		if film and "--hands" in OS.get_cmdline_user_args():
			eye.position = liya.position+Vector3(.14*sin(clock*.86),1.53,1.12)
			eye.look_at(liya.position+Vector3(0,1.42,.29))
			eye.fov = 35
		if film and "--cup" in OS.get_cmdline_user_args() and liya.activity and liya.activity.phase=="perform":
			var subject: Vector3 = home.cup.global_position+Vector3(.048,.055,0)
			eye.position = subject+Vector3(.24+.08*sin(liya.activity.elapsed),.132,-.205)
			eye.look_at(subject)
			eye.fov = 36
		if film and "--greeting" in OS.get_cmdline_user_args():
			var pull: float = smoothstep(0.4,2.3,clock)-smoothstep(4.7,7.9,clock)
			var center: Vector3 = liya.position+Vector3.UP*(1.528-0.12*pull)
			center.x -= pull*0.16
			eye.fov = 38
			eye.position = center+Vector3(0.19*sin(clock*0.68),0.025,0.58+pull*0.83)
			eye.look_at(center)
		elif film and "--landing" in OS.get_cmdline_user_args():
			var trailing: Vector3 = Vector3(0.38,0.48,-2.38)
			trailing.y -= .79*smoothstep(6.6,7.5,liya.position.z)*smoothstep(8.65,8.08,liya.position.z)
			eye.position = focus+trailing
			eye.look_at(focus-Vector3.UP*0.27)
		elif film and "--turns" in OS.get_cmdline_user_args():
			var theta: float = .25+.66*smoothstep(1,6,clock)-1.45*smoothstep(8,14,clock)
			var r: float = 2.43
			eye.position = focus+Vector3(sin(theta)*r,.02,cos(theta)*r)
			eye.look_at(focus-Vector3.UP*.18)
		elif film and "--stride-close" in OS.get_cmdline_user_args():
			var theta: float = 0.32+1.07*smoothstep(3,9,clock)
			var r: float = 1.83 if clock<12 else lerpf(1.83,0.97,smoothstep(12,15,clock))
			eye.position = focus+Vector3(sin(theta)*r,0.02,cos(theta)*r)
			eye.look_at(focus-Vector3.UP*0.18)
	if film and "--upper" in OS.get_cmdline_user_args():
		var angle: float = .42*sin(clock*.73)+PI*(smoothstep(14,16,clock)-smoothstep(18,20,clock))
		var chest: Vector3 = liya.position+Vector3.UP*1.25
		eye.position = chest+Vector3(sin(angle)*1.83,.09,cos(angle)*1.83)
		eye.look_at(chest)
		eye.fov = 48
	if film and "--hair-review" in OS.get_cmdline_user_args():
		var hair_focus: Vector3 = liya.position+Vector3.UP*1.37
		eye.position = hair_focus+Vector3(.46,.08,1.27)
		if "--steady" in OS.get_cmdline_user_args():
			eye.position = hair_focus+Vector3(1.36,.03,.14)
		eye.look_at(hair_focus)
		eye.fov = 45
	var show_change: bool = liya.shoes.changing and not orbit and not first and not portrait and not bedroom
	changing_view = move_toward(changing_view,1.0 if show_change else 0.0,dt*2.4)
	if changing_view>0:
		var strength: float = smoothstep(0,1,changing_view)
		var view: Transform3D = Transform3D(Basis.IDENTITY,Vector3(.04,1.05,-3.74)).looking_at(Vector3(-1.61,.79,-3.31))
		eye.global_transform = eye.global_transform.interpolate_with(view,strength)
	if film and "--key-close" in OS.get_cmdline_user_args() and liya.desk_weight>.99:
		eye.position = Vector3(1.94+.19*sin(clock*.6),1.12,9.803)
		eye.look_at(Vector3(2,.858,9.579))
		eye.fov = 37
		if home.computer.pressed:
			seat_sample()
	if film and "--desk-review" in OS.get_cmdline_user_args() and liya.desk_weight>.98:
		eye.fov = 39
		if clock<13.6:
			eye.position = Vector3(2.248,1.112,9.627)
			eye.look_at(Vector3(2,.854,9.566))
		elif clock<18:
			eye.position = Vector3(1.59,1.227,9.24)
			eye.look_at(Vector3(1.94,.94,9.65))
		else:
			eye.position = Vector3(2.63,1.33,9.88)
			eye.look_at(Vector3(2,1.154,9.22))
	if film and "--mouse-close" in OS.get_cmdline_user_args() and home.computer.mouse_grip.elapsed>=0:
		var mouse_center: Vector3 = home.computer.mouse_grip.mouse.global_position
		eye.position = Vector3(1.43,1.022,9.837)
		eye.look_at(mouse_center+Vector3(0,.05,-.032))
		eye.fov = 36
	if film and "--check-clasp" in OS.get_cmdline_user_args() and (not desk_test or liya.desk_weight>.99):
		capture_clasp()
	if film and "--clasp" in OS.get_cmdline_user_args():
		var reach_hands := smoothstep(2.65,3.85,clock)*smoothstep(5.7,4.7,clock)
		var focus_hands := liya.position+Vector3(0,1.31+.12*reach_hands,.34+.19*reach_hands)
		var sweep: float = smoothstep(2.3,5.8,clock)
		var zoom: float = smoothstep(.75,2.1,clock)*smoothstep(7.7,6.1,clock)*(1-.43*reach_hands)
		eye.position = focus_hands+Vector3(zoom*lerpf(-.24,.24,sweep),.10+.16*zoom*sin(PI*sweep),.91-.53*zoom)
		eye.look_at(focus_hands)
		eye.fov = 35
	if film and "--tray-arms" in OS.get_cmdline_user_args() and liya.shoes.changing:
		var sign_x: float = -1 if liya.shoes.outside else 1
		eye.position = Vector3(-1.61+sign_x*1.32,1.19,-3.65)
		eye.look_at(Vector3(-1.61,.95,-3.30))
		eye.fov = 48
	elif film and "--footwear" in OS.get_cmdline_user_args() and "--tray-arms" not in OS.get_cmdline_user_args():
		var foot_focus: Vector3 = liya.position+Vector3.UP*.13
		eye.position = foot_focus+Vector3(.79,.32,.65)
		eye.look_at(foot_focus)
		eye.fov = 43
		if liya.shoes.changing:
			var view_side: float = -1 if liya.shoes.outside else 1
			eye.position = Vector3(-1.61+view_side*.77,.68,-3.77)
			eye.look_at(Vector3(-1.61,.265,-3.36))
			eye.fov = 56
		elif clock<1.5:
			eye.position = Vector3(-1.27,.48,-3.03)
			eye.look_at(Vector3(-1.61,.07,-3.55))
	if film and "--shoes" in OS.get_cmdline_user_args():
		var shoe_focus: Vector3 = liya.position+Vector3(0,.105,.085)
		var theta: float = .4+1.08*smoothstep(.75,3.2,clock)
		eye.position = shoe_focus+Vector3(.97*sin(theta),.39,.97*cos(theta))
		eye.look_at(shoe_focus)
		eye.fov = 38
	if bedroom:
		eye.position = Vector3(-2.54,2.73,5.52)
		eye.look_at(Vector3(-3,.9,9))
		eye.fov = 52
	if portrait or face_review:
		var center_face: Vector3 = liya.rig.to_global(liya.rig.get_bone_global_pose(liya.motion.bones[5]).origin)+Vector3.UP*.061
		eye.position = center_face+liya.global_basis*Vector3(.052*sin(clock*.61),.018,-.59)
		if "--face-shape" in OS.get_cmdline_user_args():
			var angle: float = 1.48*sin(PI*smoothstep(1,7,clock))
			eye.position = center_face+liya.global_basis*Vector3(.59*sin(angle),.018,-.59*cos(angle))
		eye.look_at(center_face)
		eye.fov = 35
	if film and "--tour" in OS.get_cmdline_user_args():
		tour()
	if kitchen_view:
		if liya.target_name=="KitchenWork":
			if home.kitchen.worker.in_place or not home.kitchen.worker.busy:
				home.kitchen.camera(eye)
			expression_name.text = home.kitchen.message+"   •   Esc   Back"
		elif liya.target_name!="Kitchen" and liya.deferred_label!="Kitchen" and liya.shoes.pending!="Kitchen":
			leave_kitchen()
		elif liya.target_name=="Kitchen" and liya.position.distance_to(home.anchors.Kitchen)<.45:
			home.kitchen.camera(eye)
			expression_name.text = home.kitchen.message+"   •   Esc   Back"
	if film and "--kitchen" in OS.get_cmdline_user_args() and (home.kitchen.worker.in_place or not home.kitchen.worker.busy):
		home.kitchen.camera(eye)
	if film and "--dining" in OS.get_cmdline_user_args():
		var phase := smoothstep(.2,4.8,clock)
		var detail := smoothstep(5.1,8.1,clock)
		eye.position = Vector3(7.32,2.25,1.21).lerp(Vector3(8.09,1.19,2.09),phase).lerp(Vector3(8.19,1.13,2.83),detail)
		eye.look_at(Vector3(8.58,.86,2.9).lerp(Vector3(8.59,.92,2.73),phase).lerp(Vector3(8.58,.92,3.085),detail))
		eye.fov = 40
	if demo:
		benchmark()

var clasp_file: FileAccess
var clasp_indices := PackedInt32Array()

func capture_clasp() -> void:
	var body := liya.avatar.find_child("Body",true,false) as MeshInstance3D
	if not clasp_file:
		clasp_file = FileAccess.open("res://../.local/clasp.bin",FileAccess.WRITE)
		var rest: Array = body.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = rest[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = rest[Mesh.ARRAY_INDEX]
		for side: int in [-1,1,0]:
			var lookup := {}
			var triangles := PackedInt32Array()
			for i: int in vertices.size():
				var v := vertices[i]
				if (side==0 and absf(v.x)<.49) or (v.x*side>.536 and v.y>1.17 and v.y<1.32):
					lookup[i] = lookup.size()
					clasp_indices.append(i)
			for i: int in range(0,faces.size(),3):
				if faces[i] in lookup and faces[i+1] in lookup and faces[i+2] in lookup:
					for j: int in 3:
						triangles.append(lookup[faces[i+j]])
			clasp_file.store_32(lookup.size())
			clasp_file.store_32(triangles.size())
			clasp_file.store_buffer(triangles.to_byte_array())
		var bind := PackedVector3Array()
		for idx: int in clasp_indices:
			bind.append(vertices[idx])
		clasp_file.store_buffer(bind.to_byte_array())
	var posed: PackedVector3Array = body.bake_mesh_from_current_skeleton_pose().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var hands := PackedVector3Array()
	var space := Transform3D.IDENTITY
	if "--mouse-close" in OS.get_cmdline_user_args():
		space = home.computer.mouse_grip.mouse.global_transform.affine_inverse()*body.global_transform
	for idx: int in clasp_indices:
		hands.append(space*posed[idx])
	clasp_file.store_buffer(hands.to_byte_array())
	clasp_file.flush()

func benchmark() -> void:
	if clock < 2+stage*(5 if "--record-chat" in OS.get_cmdline_user_args() else 3):
		return
	stage += 1
	print("SAMPLE ",stage," fps ",Engine.get_frames_per_second()," pos ",liya.position," distance ",liya.distance_walked," draw ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if stage in [1,2,3,4,5]:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../.local/view%d.png"%stage))
	if stage == 1:
		liya.greeting = 2.8
		await get_tree().create_timer(1.1).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../.local/wave.png"))
	if stage == 2 and "--record-chat" not in OS.get_cmdline_user_args():
		visit(1)
	if stage == 5 or (stage>2 and "--record-chat" in OS.get_cmdline_user_args() and status.text.ends_with("reply received")):
		get_tree().quit()

func _notification(what: int) -> void:
	if trial or soak:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not demo and not film:
		Engine.max_fps = 8
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Engine.max_fps = cap

func profile(level: int) -> void:
	quality = level
	liya.quality = level
	cap = 30 if level==0 else 60
	Engine.max_fps = cap
	sun.shadow_enabled = level>0
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][level]
	get_viewport().scaling_3d_scale = [0.74,1.0,1.0][level]
	sun.directional_shadow_max_distance = [12,19,30][level]

func leg_sample() -> void:
	if liya.shorts_material and Engine.get_process_frames()%12==0:
		print("DRAPE ",clock," ",liya.hem.offset[9]," ",liya.hem.offset[21]," ",liya.hem.peak)
	if film and Engine.get_process_frames()%5==0 and DisplayServer.get_name()!="headless":
		for item: MeshInstance3D in liya.avatar.find_children("*","MeshInstance3D",true,false):
			if item.name!="Body":
				continue
			var mesh: ArrayMesh = item.bake_mesh_from_current_skeleton_pose()
			if mesh==null:
				continue
			var posed: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var rest: PackedVector3Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var gap: Vector2 = Vector2(10,10)
			for j: int in posed.size():
				if rest[j].y>.13:
					continue
				var p: Vector3 = item.to_global(posed[j])
				var side: int = 0 if rest[j].x<0 else 1
				var floor_y: float = liya.legs.floor_at(p,0)-.002
				if liya.stair_dir!=0:
					floor_y = clampf((floorf((p.z-5.237)/.29)+1)*.18,0,3.24)
				gap[side] = minf(gap[side],p.y-floor_y)
			print("SOLE ",clock," ",gap.x," ",gap.y)
	var rig: Skeleton3D = liya.rig
	for side: int in [8,15]:
		var foot: Transform3D = rig.global_transform*rig.get_bone_global_pose(liya.motion.bones[side])
		var toe: Transform3D = rig.global_transform*rig.get_bone_global_pose(liya.motion.bones[side+1])
		var knee: Vector3 = rig.to_global(rig.get_bone_global_pose(liya.motion.bones[side-1]).origin)
		var hip: Vector3 = rig.to_global(rig.get_bone_global_pose(liya.motion.bones[side-2]).origin)
		var angle: float = rad_to_deg((knee-hip).angle_to(foot.origin-knee))
		var heel: Vector3 = foot*Vector3(0,-.083,.008)
		var ball: Vector3 = foot*Vector3(0,-.086,-.084)
		var tip: Vector3 = toe*Vector3(0,-.017,-.032)
		var support: float = minf(heel.y,minf(ball.y,tip.y))
		print("LEG ",clock," ",liya.motion.state," ",side," ",angle," ",support," ",heel.y," ",ball.y," ",tip.y," ",foot.origin.x," ",foot.origin.z," ",liya.motion.phase," ",liya.position.y)

func cup_sample() -> void:
	var center: Vector3 = liya.activity.prop.global_position
	var depth: float = 1
	var near: int = 0
	var closest: Vector3 = Vector3.ZERO
	for item: MeshInstance3D in liya.avatar.find_children("*","MeshInstance3D",true,false):
		if item.name!="Body":
			continue
		var skin: ArrayMesh = item.bake_mesh_from_current_skeleton_pose()
		if skin==null:
			return
		var vertices: PackedVector3Array = skin.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var rest: PackedVector3Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var grip: PackedFloat32Array = PackedFloat32Array([1,1,1,1,1])
		var nearest: int = 0
		for idx: int in vertices.size():
			var v: Vector3 = vertices[idx]
			var p: Vector3 = item.to_global(v)-center
			if rest[idx].x>.54 and p.y>.005 and p.y<.115 and p.x>.045:
				var segment: Vector2 = Vector2(maxf(p.x-.076,0),maxf(absf(p.y-.058)-.018,0))
				var clearance: float = Vector2(segment.length()-.018,p.z/1.18).length()-.007
				var digit: int = int(rest[idx].z>=0)+int(rest[idx].z>=.015)+int(rest[idx].z>=.031)+int(rest[idx].z>=.047)
				grip[digit] = minf(grip[digit],clearance)
			if p.y<.015 or p.y>.101:
				continue
			var radius: float = .048+.002*clampf((p.y-.044)/.05,0,1)-.004*clampf((.044-p.y)/.026,0,1)
			var distance: float = Vector2(p.x,p.z).length()-radius
			if distance<depth:
				depth = distance
				closest = p
				nearest = idx
			if absf(distance)<.002:
				near += 1
		print("CUPFIT ",liya.activity.elapsed," ",depth," ",near," ",closest," ",rest[nearest]," ",grip)

func seat_sample() -> void:
	for item: MeshInstance3D in liya.avatar.find_children("*","MeshInstance3D",true,false):
		if item.name!="Body":
			continue
		var mesh := item.bake_mesh_from_current_skeleton_pose()
		var seat_y := 2.0
		var gap := 2.0
		var hits := 0
		var key_low := 2.0
		var cap_low := 2.0
		var nearest := Vector3.ZERO
		for surface: int in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in vertices:
				var p := item.to_global(v)
				if p.y>.76 and absf(p.x-2)<.16 and p.z>9.55 and p.z<9.67:
					var cap := home.computer.key.position
					if p.y<key_low:
						key_low = p.y
						nearest = p-cap
					var half_width: float = .054 if home.computer.finger=="Thumb" else .009
					if absf(p.x-cap.x)<half_width and absf(p.z-cap.z)<.009:
						cap_low = minf(cap_low,p.y-cap.y-.0046)
				p -= home.swivel.position
				if absf(p.x-2)<.25 and p.z>8.32 and p.z<8.775 and p.y>.31:
					seat_y = minf(seat_y,p.y)
				if absf(p.x-2)<.235 and p.y>.47 and p.y<1.2 and p.z>8.05:
					var t := (p.y-.454)/.746
					var back := 8.235-.124*t+.039*sin(PI*t*1.85)+pow((p.x-2)/.237,2)*.055
					if absf(p.x-2)<.21 and absf(p.y-.631)<.075:
						back = maxf(back,8.313)
					gap = minf(gap,p.z-back)
					if p.z<back:
						hits += 1
		if home.computer.pressed and key_low<.84:
			print("PAD ",home.computer.finger," ",nearest," ",cap_low)
		print("FIT ",snappedf(clock,.01)," ",seat_y," ",gap," ",hits," ",key_low," ",cap_low)

func tour() -> void:
	# Production review cameras only. These never issue character commands.
	var shots := [
		[Vector3(3.8,1.49,3.66),Vector3(2.9,1.26,2.58),Vector3(-1.75,1.04,-.48)],
		[Vector3(5.19,1.42,6.1),Vector3(3.63,1.29,7.69),Vector3(2,1,9.55)],
		[Vector3(-.46,1.44,5.96),Vector3(-1.59,1.27,6.37),Vector3(-3,.83,9.5)],
		[Vector3(6.56,1.6,4.46),Vector3(7.35,1.48,3.95),Vector3(8.62,.99,2.07)],
		[Vector3(10.14,1.5,1.17),Vector3(8.75,1.31,.39),Vector3(8.22,1.2,-3.22)],
		[Vector3(10.42,1.48,4.16),Vector3(9.87,1.59,4.58),Vector3(8.57,1.74,7.45)],
		[Vector3(3.64,1.53,-6.41),Vector3(2.23,1.33,-6.65),Vector3(-.5,1.28,-3.87)],
		[Vector3(-.68,1.27,-6.19),Vector3(-.44,1.09,-6.57),Vector3(3.89,.76,-8.11)]
	]
	var shot: Array = shots[mini(int(clock/3),shots.size()-1)]
	eye.position = shot[0].lerp(shot[1],smoothstep(0,1,fmod(clock,3)/3))
	eye.look_at(shot[2])

func direct() -> void:
	if "--kitchen" in OS.get_cmdline_user_args():
		var actions := ["Espresso","Tumbler","Hob","Plates","ColdDoor","ColdDoor"]
		if stage==0 and clock>.4:
			liya.position = Vector3(7.5,.01,-1.22)
			stage = 1
		if stage>0 and stage<=actions.size() and clock>1 and not home.kitchen.worker.busy:
			home.kitchen.request(liya,actions[stage-1])
			stage += 1
		if Engine.get_process_frames()%100==0 and liya.activity:
			print("Kitchen ",clock," ",stage," ",liya.position," ",liya.activity.phase)
		return
	if "--clasp" in OS.get_cmdline_user_args():
		if stage==0 and clock>.35:
			liya.fingers.clasp()
			stage = 1
		return
	if "--clench" in OS.get_cmdline_user_args():
		if stage==0 and clock>.35:
			liya.fingers.exercise()
			stage = 1
		return
	if "--footwear" in OS.get_cmdline_user_args():
		if stage==0 and clock>2.3:
			visit(1)
			stage = 1
		elif stage==1 and clock>20.1 and liya.target_name=="Garden":
			visit(0)
			stage = 2
		return
	if "--steady" in OS.get_cmdline_user_args():
		if stage==0:
			liya.position = Vector3(.66,.01,-2.2)
			stage = 1
		elif stage==1 and clock>.8:
			liya.cruise = 1.19
			liya.travel("Walk",Vector3(.66,0,3.86))
			stage = 2
		return
	if bedroom:
		var bed: RefCounted = home.bedding
		if stage<3 and clock>1+stage*3:
			bed.start(stage,Vector3(-3,.73,9.62) if stage==0 else bed.anchor[stage])
			stage += 1
		if bed.held>=0:
			var t: float = (clock-1-(stage-1)*3)/1.7
			bed.lift = .32*sin(clampf(t,0,1)*PI)+.08
			bed.target = bed.hit+Vector3(.08,0,-.85)*smoothstep(0,1,t)
			if t>=1:
				bed.release()
		if stage==3 and clock>10:
			bed.reset()
			stage += 1
		return
	if "--upper" in OS.get_cmdline_user_args():
		if stage<10 and clock>.35+3.1*stage:
			print("UPPER ",liya.upper_motion.play(stage))
			stage += 1
		return
	if face_review:
		liya.expressions.selected = int(clock/1.5)%liya.expressions.POSES.size()
		for key: String in liya.expressions.indices:
			var id: int = liya.expressions.indices[key]
			if id<0 or not is_finite(liya.face.get_blend_shape_value(id)):
				push_error("Invalid face control "+key)
				get_tree().quit(1)
				return
		return
	if "--karate" in OS.get_cmdline_user_args():
		if stage==0:
			liya.position = Vector3(1.36,.01,.65)
			stage = 1
		elif clock>.76 and stage==1:
			liya.karate.start(3)
			stage = 2
		return
	if "--leg-demo" in OS.get_cmdline_user_args():
		if stage==0 and clock>.7:
			liya.legs.start()
			stage = 1
		return
	if "--hands" in OS.get_cmdline_user_args():
		if stage<7 and clock>.45+1.65*stage:
			print("HAND ",liya.fingers.next_pose())
			stage += 1
		return
	if "--tour" in OS.get_cmdline_user_args():
		return
	if "--jog" in OS.get_cmdline_user_args():
		azimuth = .09+1.25*smoothstep(3.3,4.8,liya.position.z+4)
		if stage==0 and clock>1:
			visit(1)
			liya.cruise = 2.77
			stage = 1
		if stage==1 and clock>7:
			visit(0)
			liya.cruise = 2.77
			stage = 2
		return
	if "--greeting" in OS.get_cmdline_user_args():
		if stage==0 and clock>2.25:
			liya.greeting = 2.8
			stage = 1
		return
	if "--turns" in OS.get_cmdline_user_args() or "--stride-close" in OS.get_cmdline_user_args():
		var marks: Array[float] = [1.5,5.0,9.0,12.6]
		if stage<marks.size() and clock>=marks[stage]:
			liya.travel("Walk", [Vector3(-1.45,0,0.65),Vector3(0.84,0,0.65),Vector3(0.84,0,-1.7),Vector3(0.84,0,0.55)][stage])
			stage += 1
		return
	if "--landing" in OS.get_cmdline_user_args():
		azimuth = 2.67 if stage<2 else 0.39
		if stage==0:
			liya.position = Vector3(8.56,0.02,4.78)
			liya.rotation.y = PI
			liya.stair_dir = 1
			stage = 1
		elif stage==1 and liya.stair_dir==0:
			print("TOP ",clock," ",liya.position)
			visit(0)
			stage = 2
		elif stage==2 and liya.stair_dir==0:
			print("BOTTOM ",clock," ",liya.position)
			stage = 3
		return
	var cues: Array = [0.35,3.3,11.8,18.8,29.0,34.6,42.0,51.0]
	azimuth = 0.76+0.39*sin(clock*0.58)
	if clock<2.5:
		azimuth = 0.28
	if clock>14:
		azimuth = 0.45*sin(clock*0.48)
	if clock>19:
		azimuth = 0.68*sin(clock*0.61)
	if stage>=cues.size() or clock<float(cues[stage]):
		return
	print("SHOT ",clock," ",liya.position," ",liya.motion.state," seated ",liya.sit," contacts ",liya.motion.contacts," drift ",liya.motion.drift," hand ",liya.motion.contact_error," door ",home.door.position.x)
	match stage:
		0: liya.greeting = 2.8
		1: visit(3)
		2: visit(0)
		3,4: liya.travel("Screen",Vector3(0.54,0,-3.14))
		5: visit(1)
		6: visit(0)
		7: get_tree().quit()
	stage += 1

func sample_frame() -> void:
	var now: int = Time.get_ticks_usec()
	if tick==0:
		print("FIRST ",now/1000.0)
		profile(1)
	elif fmod(clock,18)>2:
		frames.append((now-tick)/1000.0)
	tick = now
	if clock>=18*(stage+1):
		frames.sort()
		var n: int = frames.size()
		if n>0:
			print("PROFILE ",quality," n ",n," p50 ",frames[int(n*0.50)]," p95 ",frames[int(n*0.95)]," p99 ",frames[int(n*0.99)])
		frames.clear()
		stage += 1
		if stage==3:
			trial = false
			print("MINIMIZE ",Time.get_ticks_msec())
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
			Engine.max_fps = 8
			await get_tree().create_timer(16).timeout
			get_tree().quit()
		else:
			profile([1,2,0][stage])

