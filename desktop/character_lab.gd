extends Node3D

const Agent = preload("res://liya.gd")
const Studio = preload("res://lab_stage.gd")
const CUSTOM: Array[String] = ["look around","slow","fast","diagonal","stairs","descent","uneven","fingers","stretch","grip","speech","turn","stop"]
const FILMS: Dictionary = {
	"studio":["studio",24.4],
	"directions":["rest",.83,"backward",4.51,"stop",1.31,"left step",3.66,"stop",1.32,"right step",3.66,"stop",1.24,"backward",3.49,"stop",1.38],
	"support":["floor",1.12,"crossed",4.56,"floor",4.5,"recline",3.43,"floor",2.76,"crossed",4.66,"floor",2.72],
	"wait":["rest",.84,"wait",8.85,"rest",1.95,"wait",3.45,"hello",2.65,"rest",.86],
	"detail":["rest",.65,"look around",10.3,"rest",.78,"hello",2.7,"fingers",5.55,"grip",3.5,"rest",.7],
	"actions":["rest",.8,"hello",2.76,"rest",.97,"retrieve",8.65,"rest",.8,"hello",2.75,"rest",1.],
	"travel":["rest",1.5,"slow",2.5,"walk",3.,"fast",2.,"run",3.,"walk",1.6,"stop",2.,"turn",2.,"walk",2.4,"stop",2.],
	"poses":["rest",1.2,"squat",2.2,"kneel",2.6,"crossed",3.1,"floor",2.3,"recline",2.3,"floor",2.,"kneel",2.,"squat",2.,"rest",1.5,"balance",2.3,"rest",1.5,"overhead",2.3,"behind",2.3,"rest",1.],
	"contacts":["rest",1.,"sit",1.36,"chair",2.3,"stand",1.3,"rest",1.,"retrieve",8.65,"rest",1.,"grip",3.,"fingers",5.7,"stretch",7.6],
	"steps":["stairs",9.,"descent",9.,"uneven",3.],
	"face":["speech",6.8,"talk",2.,"hello",2.6,"rest",3.5],
	"review":["rest",4.,"hello",2.7,"dance",3.,"crouch",2.,"low_walk",2.5,"carry",2.,"formal",1.8,"sprint",1.8,"rest",1.5]
}
var actor: Agent = Agent.new()
var stage: Studio = Studio.new()
var eye: Camera3D = Camera3D.new()
var rig: Skeleton3D
var m: RefCounted
var clock: float = 0.
var elapsed: float = 0.
var mode: String = "rest"
var film: String = ""
var sequence: Array = []
var segment: int = 0
var label: Label = Label.new()
var hud: Label = Label.new()
var panel: PanelContainer = PanelContainer.new()
var clips: OptionButton = OptionButton.new()
var head_targets: Array[HSlider] = []
var joints: OptionButton = OptionButton.new()
var expression: OptionButton = OptionButton.new()
var face_key: OptionButton = OptionButton.new()
var pose: OptionButton = OptionButton.new()
var axis: OptionButton = OptionButton.new()
var joint_value: HSlider = HSlider.new()
var face_value: HSlider = HSlider.new()
var blend: HSlider = HSlider.new()
var speed: HSlider = HSlider.new()
var target: Array[HSlider] = []
var overlay: bool = false
var secondary: bool = true
var paused: bool = false
var azimuth: float = -.34
var elevation: float = .061
var radius: float = 2.75
var center: float = .86
var focus: Vector3
var camera_mode: int = 0
var audio: AudioStreamPlayer = AudioStreamPlayer.new()
var events: Array = []
var studio_start: bool = false
var studio_orbit: bool = false
var demo: bool = false
var demo_step: int = 0
var demo_actions: Array = FILMS.actions
var times: Array[float] = []
var last_tick: int = 0
var contact := preload("res://ball_contact.gd").new()
var max_drift: float = 0.
var stage_root: Vector3 = Vector3.ZERO
var step_speed: float = 0.
var performance: Label = Label.new()
var response := preload("res://arm_dynamics.gd").new()
var frozen: Array[Quaternion] = []
var frozen_face: Array[float] = []
var failed: bool = false

func _ready() -> void:
	Engine.max_fps = 60
	get_viewport().msaa_3d = Viewport.MSAA_2X
	add_child(stage)
	add_child(eye)
	var door: StaticBody3D = StaticBody3D.new()
	var storage := Node3D.new()
	stage.add_child(storage)
	storage.hide()
	storage.add_child(door)
	add_child(actor)
	actor.set_physics_process(false)
	actor.setup(eye,door)
	if not actor.free3 or not actor.motion.tracks.has("kneel") or actor.deformation.drivers.size()!=8:
		push_error("Character Lab requires a reviewed Free3 build. Run tools/free3_motion.py in Blender.")
		set_physics_process(false)
		set_process(false)
		get_tree().quit(1)
		return
	actor.legs.house_mats = false
	actor.legs.sample_floor = false
	for mat: StandardMaterial3D in actor.fabric:
		if "SKIN" in mat.resource_name:
			mat.albedo_color *= Color(.89,.86,.84)
	rig = actor.rig
	m = actor.motion
	add_child(audio)
	var voice_path: String = ProjectSettings.globalize_path("res://../.local/world/lab-voice")
	if FileAccess.file_exists(voice_path+".wav") and FileAccess.file_exists(voice_path+".json"):
		audio.stream = AudioStreamWAV.load_from_file(voice_path+".wav")
		events = JSON.parse_string(FileAccess.get_file_as_string(voice_path+".json"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--take="):
			film = arg.trim_prefix("--take=")
		if arg=="--bench":
			film = "travel"
		if arg=="--studio":
			studio_start = true
		if arg=="--demo":
			demo = true
		if arg=="--seated-demo":
			demo = true
			demo_actions = ["floor",1.35,"crossed",5.2,"floor",4.2,"recline",2.85,"floor",2.5]
			azimuth = -.38
			elevation = .31
			radius = 2.16
	build_ui()
	if film=="probe":
		panel.hide()
		hud.hide()
		sequence = ["retrieve",8.65,"grip",2.]
		select("retrieve")
		return
	if FILMS.has(film):
		sequence = FILMS[film]
		panel.hide()
		hud.hide()
		select(sequence[0])
	else:
		select("studio" if studio_start and m.tracks.has("studio") else demo_actions[0] if demo else "rest")
	eye.current = true
	DisplayServer.window_set_title("LIYA   /   Character Lab")
	print("LAB ready ",film," • ",rig.get_bone_count()," bones / ",m.tracks.size()," clips")

func field(parent: VBoxContainer, caption: String, control: Control) -> void:
	var title: Label = Label.new()
	title.text = caption
	title.add_theme_font_size_override("font_size",12)
	title.modulate = Color("8adacf")
	parent.add_child(title)
	parent.add_child(control)

func slider(parent: VBoxContainer, title: String, control: HSlider, a: float, b: float, value: float) -> void:
	control.min_value = a
	control.max_value = b
	control.step = .001
	control.value = value
	field(parent,title,control)

func toggle(parent: VBoxContainer, title: String, on: bool, action: Callable) -> void:
	var item: CheckButton = CheckButton.new()
	item.text = title
	item.button_pressed = on
	item.toggled.connect(action)
	parent.add_child(item)

func build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -302
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color("101b2bf5")
	bg.set_content_margin_all(15)
	panel.add_theme_stylebox_override("panel",bg)
	var scroll: ScrollContainer = ScrollContainer.new()
	panel.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	scroll.add_child(box)
	box.custom_minimum_size.x = 250
	box.add_theme_constant_override("separation",6)
	box.add_child(performance)
	performance.add_theme_font_size_override("font_size",14)
	for clip: String in m.tracks.keys()+CUSTOM:
		if m.tracks.get(clip,{}).get("transition",false):
			continue
		var display: String = {"studio":"Studio greeting","floor":"Floor sit","retrieve":"Pick up ball with both hands","hello":"Wave","grip":"Hold ball","stretch":"Interlaced stretch","fingers":"Open and close hands","crossed":"Sit cross-legged","rest":"Relaxed stance"}.get(clip,clip.capitalize())
		clips.add_item(display)
		clips.set_item_metadata(clips.item_count-1,clip)
	field(box,"MOTION    /    SPACE TO PAUSE",clips)
	clips.item_selected.connect(func(i: int) -> void:
		demo = false
		select(clips.get_item_metadata(i)))
	var loop_button := Button.new()
	loop_button.text = "Loop wave and ball pickup"
	loop_button.pressed.connect(func() -> void:
		demo = true
		demo_step = 0
		demo_actions = FILMS.actions
		select("rest"))
	box.add_child(loop_button)
	var palette := OptionButton.new()
	for swatch: String in ["Sakura","Peach","Lilac"]:
		palette.add_item(swatch)
	palette.item_selected.connect(func(i: int) -> void: actor.look(i))
	field(box,"KNIT COLOR",palette)
	slider(box,"PLAYBACK SPEED",speed,.1,1.75,1.)
	toggle(box,"Skeleton",false,func(v: bool) -> void: overlay = v)
	toggle(box,"Hair and cloth physics",true,func(v: bool) -> void: secondary = v)
	toggle(box,"Foot lock",true,func(v: bool) -> void: m.support_lock = v)
	var button := Button.new()
	button.text = "Arm impulse and recovery"
	button.pressed.connect(func() -> void:
		if not paused and mode in ["rest","walk","wait"]:
			response.impulse(rig,m,Vector3(.53,.7,-1.73)))
	box.add_child(button)
	for caption: String in ["HEAD   /   UP AND DOWN","HEAD   /   LEFT AND RIGHT","HEAD   /   TILT"]:
		var index: int = head_targets.size()
		var knob := HSlider.new()
		head_targets.append(knob)
		slider(box,caption,knob,[-45.,-91.,-29.][index],[37.,91.,29.][index],0.)
		knob.step = 1.
	for i: int in rig.get_bone_count():
		joints.add_item(rig.get_bone_name(i))
	field(box,"JOINT    /    LOCAL FK",joints)
	joints.select(m.bones[5])
	joints.fit_to_longest_item = false
	joints.item_selected.connect(func(_i: int) -> void: joint_value.value = 0.)
	for s: String in ["X","Y","Z"]:
		axis.add_item(s)
	box.add_child(axis)
	slider(box,"ROTATION OFFSET",joint_value,-.65,.65,0.)
	for s: String in ["Animation","L hand","R hand","L foot","R foot"]:
		pose.add_item(s)
	field(box,"IK EFFECTOR",pose)
	slider(box,"FK   →   IK",blend,0.,1.,1.)
	for s: String in ["SIDE","HEIGHT","DEPTH"]:
		var knob: HSlider = HSlider.new()
		target.append(knob)
		slider(box,"TARGET   /   "+s,knob,-.38,.38,0.)
	for s: String in actor.expressions.POSES:
		expression.add_item(s)
	field(box,"EXPRESSION",expression)
	expression.item_selected.connect(func(i: int) -> void: actor.expressions.selected = i)
	for i: int in actor.face.get_blend_shape_count():
		face_key.add_item(actor.face.mesh.get_blend_shape_name(i))
	field(box,"FACE CHANNEL",face_key)
	face_key.item_selected.connect(func(_i: int) -> void: face_value.value = 0.)
	slider(box,"SHAPE WEIGHT",face_value,0.,1.,0.)
	layer.add_child(label)
	label.position = Vector2(28,21)
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_color",Color("e6fff8"))
	layer.add_child(hud)
	hud.position = Vector2(28,662)
	hud.add_theme_font_size_override("font_size",14)
	hud.text = "Drag to orbit    •    Wheel to zoom    •    1 Body    2 Face    3 Hands    4 Joint    •    Tab panel    •    R reset"

func _unhandled_input(event: InputEvent) -> void:
	if not sequence.is_empty():
		return
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		studio_orbit = false
		azimuth -= event.relative.x*.007
		elevation = clampf(elevation+event.relative.y*.007,-1.28,1.28)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			studio_orbit = false
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			radius = maxf(.15,radius*.9)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			radius = minf(7.,radius*1.1)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB: panel.visible = not panel.visible
			KEY_SPACE:
				paused = not paused
				audio.stream_paused = paused
				if paused:
					freeze()
			KEY_1,KEY_2,KEY_3,KEY_4:
				studio_orbit = false
				camera_mode = event.keycode-KEY_1
				radius = [2.75,.49,.64,.58][camera_mode]
			KEY_R:
				joint_value.value = 0.
				for knob: HSlider in head_targets:
					knob.value = 0.
				for knob: HSlider in target:
					knob.value = 0.
				face_value.value = 0.
				pose.select(0)
				expression.select(0)
				actor.expressions.selected = 0
				select(mode)

func freeze() -> void:
	frozen.clear()
	frozen_face.clear()
	for id: int in rig.get_bone_count():
		frozen.append(rig.get_bone_pose_rotation(id))
	for id: int in actor.face.get_blend_shape_count():
		frozen_face.append(actor.face.get_blend_shape_value(id))

func select(choice: String) -> void:
	paused = false
	audio.stream_paused = false
	response.cancel()
	if mode in ["retrieve","grip"] and not sequence.is_empty() and elapsed>1.:
		if not contact.acquired or (mode=="retrieve" and (not contact.released or contact.release_gap>.012 or contact.highest<1.)):
			failed = true
			push_error("Contact sequence incomplete for "+mode)
	mode = choice
	elapsed = 0.
	var carry_steps: bool = choice in m.DIRECTIONAL or (choice=="stop" and m.state in m.DIRECTIONAL) or film=="directions"
	if not carry_steps:
		actor.position = stage_root
	if film!="travel" or segment==0:
		actor.rotation.y = 0.
	for i: int in clips.item_count:
		if clips.get_item_metadata(i)==choice:
			clips.select(i)
			break
	actor.legs.resting = false
	if not carry_steps:
		actor.legs.last_points.clear()
	m.last_foot = -1
	m.release_side = -1
	m.correction = Vector3.ZERO
	if choice==m.state and sequence.is_empty():
		m.prior.clear()
		m.timer = 0.
	stage.select(mode)
	if not actor.shoes.worn.is_empty():
		for i: int in 2:
			actor.shoes.worn[i].visible = mode!="studio"
	studio_orbit = mode=="studio"
	var text_color: Color = Color("354158") if studio_orbit else Color("e6fff8")
	label.add_theme_color_override("font_color",text_color)
	hud.add_theme_color_override("font_color",text_color)
	label.visible = film!="studio"
	get_viewport().msaa_3d = Viewport.MSAA_4X if studio_orbit else Viewport.MSAA_2X
	if studio_orbit:
		camera_mode = 0
		radius = 2.75
		elevation = .11
		azimuth = 0.
		step_speed = 0.
	audio.stop()
	contact = preload("res://ball_contact.gd").new()
	actor.fingers.hold = 0.
	actor.fingers.clasp_time = -1.
	actor.fingers.clench = -1.
	if mode=="fingers":
		actor.fingers.exercise()
	if mode=="stretch":
		actor.fingers.clasp()
	if mode=="speech" and audio.stream:
		audio.play()
	if mode=="turn":
		actor.start_pivot(2.71,0.)
	if film=="face":
		actor.expressions.selected = [0,7,5,3][segment/2]
	if choice=="retrieve":
		stage.prop.rotation = Vector3.ZERO
	label.text = "L I Y A    /    CHARACTER LAB      ·      "+mode.to_upper()
	print("LAB action ",choice)

func joint(slot: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(m.bones[slot]).origin)

func aim_head(dt: float) -> void:
	var request: Vector3 = Vector3(head_targets[0].value,head_targets[1].value,head_targets[2].value)*(PI/180.)
	var scanning: bool = mode=="look around"
	if scanning and request.is_zero_approx():
		var keys: Array[Vector3] = [Vector3.ZERO,Vector3(.11,1.46,-.10),Vector3(-.08,.56,.18),Vector3(-.15,-1.49,.15),Vector3(.04,-.29,0.),Vector3(.64,.04,.01),Vector3(-.72,.11,0.),Vector3(0.,0.,.47),Vector3(.02,0.,-.45),Vector3.ZERO]
		var stops: Array[float] = [0.,.92,2.05,3.18,4.53,5.48,6.56,7.72,8.72,9.9]
		var t: float = fmod(elapsed,10.3)
		for i: int in range(1,keys.size()):
			if t<=stops[i]:
				request = keys[i-1].lerp(keys[i],smoothstep(stops[i-1],stops[i]-.22,t))
				break
	var enabled: bool = scanning or not request.is_zero_approx()
	for side: String in ["L","R"]:
		if film!="face" and mode not in ["speech","studio"]:
			actor.pose("J_Adj_"+side+"_FaceEye",Vector3.ZERO)
	actor.head_aim.update(dt,rig,m,request,enabled,mode in ["look around","rest","wait","talk"])

func _physics_process(delta: float) -> void:
	if paused:
		for i: int in frozen.size():
			rig.set_bone_pose_rotation(i,frozen[i])
		for i: int in frozen_face.size():
			actor.face.set_blend_shape_value(i,frozen_face[i])
		aim_head(delta)
		if face_value.value>0.:
			actor.face.set_blend_shape_value(face_key.selected,face_value.value)
		manual()
		actor.deformation.apply()
		actor.hair_motion.sync_pose(rig,m)
		camera(delta)
		stage.overlay(rig,joints.selected,overlay)
		return
	var dt: float = delta*speed.value
	clock += dt
	elapsed += dt
	if demo and elapsed>=float(demo_actions[demo_step+1]):
		demo_step = (demo_step+2)%demo_actions.size()
		select(demo_actions[demo_step])
	if not sequence.is_empty() and elapsed>=float(sequence[segment+1]):
		segment += 2
		if segment>=sequence.size():
			finish()
			return
		stage_root = actor.position if film=="travel" else Vector3.ZERO
		select(sequence[segment])
	actor.elapsed += dt
	actor.fingers.reset_palms()
	var stair: bool = mode in ["stairs","descent"]
	var turning: bool = mode=="turn" and elapsed<actor.pivot_span
	var clip: String = mode if m.tracks.has(mode) else "rest"
	if mode in ["slow","fast","diagonal","stairs","descent"]:
		clip = "walk"
	if turning:
		clip = actor.pivot_clip
		actor.advance_pivot(dt,actor.rotation.y)
	elif mode=="turn":
		actor.rotation.y = 2.71
	if mode=="speech":
		clip = "talk"
	if mode=="sit" and elapsed>1.3:
		clip = "chair"
	if mode=="stand" and elapsed>1.02:
		clip = "rest"
	if mode in ["left","right"]:
		actor.rotation.y = (1. if mode=="left" else -1.)*smoothstep(0.,1.45,elapsed)*1.57
	var goal_speed: float = {"walk":1.16,"slow":.59,"fast":1.67,"run":2.71,"sprint":3.84,"low_walk":.7,"formal":1.06,"carry":.83,"backward":.69,"diagonal":.9,"left step":.46,"right step":.46}.get(mode,0.)
	step_speed = move_toward(step_speed,goal_speed,dt*3.7)
	if mode=="stop" and step_speed>.035:
		clip = m.state if m.state in m.DIRECTIONAL else "walk"
	m.direction = {"left step":Vector3.LEFT,"right step":Vector3.RIGHT,"backward":Vector3.BACK,"diagonal":Vector3(1,0,-1).normalized()}.get(clip if clip in m.DIRECTIONAL else mode,Vector3.FORWARD)
	var distance: float = step_speed*dt if clip in m.GAITS else 0.
	var velocity: Vector3 = actor.basis*m.direction*step_speed
	actor.position += actor.basis*m.direction*distance
	var sign_step: int = 1 if mode=="stairs" else -1
	if stair:
		var progress: float = clampf(elapsed/8.7,0.,1.)
		var z: float = lerpf(4.9,11.02,progress if sign_step>0 else 1.-progress)
		actor.position = Vector3(8.56,clampf((z-5.11)/.29*.18,0.,3.24),z)
		actor.rotation.y = PI if sign_step>0 else 0.
		distance = dt*1.594 if progress<1. else 0.
	m.change(clip)
	var turn_time: float = actor.pivot_sample if turning else clampf(elapsed/1.45,0.,1.)
	m.update(dt,distance,0.,0.,stair,turn_time,step_speed*step_speed/7.4 if mode=="stop" else INF)
	var walking: bool = clip in m.GAITS and not stair
	actor.walking_gaze.align_torso(dt,rig,m,step_speed,walking)
	if stair:
		m.tread_pose(actor.position,sign_step)
		actor.legs.clear_floor(m,0.,true)
	elif turning:
		actor.plant_turn()
	elif clip in m.DIRECTIONAL or clip in ["walk","rest","run","hello","wait","talk","chair","stand","sit","dance","crouch","low_walk","formal","carry","sprint"]:
		actor.legs.sample_floor = mode=="uneven"
		actor.legs.apply(dt,m,0.,actor.global_transform,false)
	elif clip=="studio":
		pass # Baked sock contact is independent of the chappal sole.
	elif m.tracks[clip].get("pose",false):
		actor.legs.clear_floor(m,0.,false)
	actor.fingers.update(dt,clip,0.,0.,false,m)
	if mode in ["grip","retrieve"]:
		contact.update(actor,stage.prop,elapsed,dt,mode=="retrieve")
	if mode=="fingers" and elapsed>5.7 and sequence.is_empty():
		actor.fingers.exercise()
		elapsed = 0.
	if mode=="stretch" and elapsed>7.8:
		actor.fingers.clasp()
		elapsed = 0.
	actor.greeting = 2.8-elapsed if clip=="hello" else 0.
	actor.speaking = 1. if mode=="speech" and elapsed<6.6 else 0.
	actor.voice_mix = actor.speaking
	audio.pitch_scale = speed.value
	var voiced: float = elapsed if not film.is_empty() else audio.get_playback_position()
	actor.expressions.sync_voice(events,voiced if mode=="speech" and audio.playing else -1.)
	if mode=="studio" and actor.expressions.selected==0:
		studio_face(dt)
	else:
		actor.animate_face(dt)
	var head: int = m.bones[5]
	var reaction: Vector3 = Vector3(actor.expressions.nod,0,actor.expressions.tilt)
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*Quaternion.from_euler(reaction))
	if film=="face" or mode=="speech":
		var gaze: float = .054*sin(clock*1.8)
		for side: String in ["L","R"]:
			actor.pose("J_Adj_"+side+"_FaceEye",Vector3(0,gaze,0))
	if face_value.value>0.:
		actor.face.set_blend_shape_value(face_key.selected,face_value.value)
	actor.walking_gaze.apply(dt,rig,m,walking or turning,actor.pivot_angle*(1.-actor.pivot_sample)*.28 if turning else 0.,actor.expressions.nod,actor.expressions.tilt)
	aim_head(dt)
	if walking or turning:
		var look: Vector2 = actor.walking_gaze.eyes
		for side: String in ["L","R"]:
			actor.pose("J_Adj_"+side+"_FaceEye",Vector3(look.x,look.y,0.))
	response.update(dt,rig,m,actor.global_position.y)
	actor.hand_clearance.clasping = mode=="stretch"
	if mode not in ["retrieve","grip","studio"]:
		actor.hand_clearance.apply(dt,rig,m,false,0.,response.remaining<=0. and actor.fingers.blend==0.)
	manual()
	actor.deformation.apply()
	if secondary:
		m.secondary(dt,velocity,0.,1)
		actor.hem.update(dt,rig,m,actor.shorts_material)
		actor.update_hair(dt)
	else:
		actor.hem.chest.reset(rig)
		actor.hair_motion.sync_pose(rig,m)
	stage.overlay(rig,joints.selected,overlay)
	max_drift = maxf(max_drift,m.drift)
	camera(dt)

func studio_face(dt: float) -> void:
	var t: float = fmod(m.timer,m.duration())
	var shut: float = 0.
	for beat: float in [2.56,5.26,6.68,10.54,13.41]:
		shut = maxf(shut,smoothstep(beat-.117,beat,t)*smoothstep(beat+.21,beat+.045,t))
	var smile: float = smoothstep(2.39,3.4,t)*smoothstep(6.24,5.37,t)
	var joy: float = smoothstep(7.66,8.22,t)*smoothstep(9.68,8.8,t)
	actor.expressions.update(dt,actor.face,"Soft smile",shut,0.,0.)
	actor.face.set_blend_shape_value(actor.expressions.indices.MTH_Fun,.46+.38*smile-.24*joy)
	actor.face.set_blend_shape_value(actor.expressions.indices.MTH_Joy,.86*joy)
	actor.face.set_blend_shape_value(actor.expressions.indices.EYE_Fun,(.13+.16*smile)*(1.-shut))
	for side: String in ["L","R"]:
		actor.pose("J_Adj_"+side+"_FaceEye",Vector3(-.04*shut,.033*sin(1.6*t),0.))

func manual() -> void:
	if joint_value.value!=0.:
		var id: int = joints.selected
		var spin: Vector3 = [Vector3.RIGHT,Vector3.UP,Vector3.BACK][axis.selected]
		var q: Quaternion = rig.get_bone_pose_rotation(id) if id in m.bones else rig.get_bone_rest(id).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(id,q*Quaternion(spin,joint_value.value))
	if pose.selected>0:
		var slot: int = [0,12,19,8,15][pose.selected]
		var pole: Vector3 = Vector3.FORWARD if slot in [8,15] else Vector3(-.52 if slot==12 else .52,-1,.24)
		var dest: Vector3 = rig.to_local(joint(slot))+Vector3(target[0].value,target[1].value,target[2].value)
		m.solve(m.bones[slot-2],m.bones[slot-1],m.bones[slot],dest,pole,blend.value)

func camera(dt: float) -> void:
	var height: float = clampf(joint(0).y-actor.position.y,.22,.97)
	var point: Vector3 = actor.position+Vector3.UP*(.50+.38*height)
	var angle: float = azimuth
	var pitch: float = elevation
	var dist: float = radius
	if mode=="studio" and camera_mode==0:
		point = Vector3(0.,.885,0.)
		if studio_orbit:
			# Pause on the rear clasp and return to the front. Drag takes
			# over from the current orientation without snapping to zero.
			azimuth = -1.53*smoothstep(1.81,2.94,elapsed)
			azimuth -= 1.61*smoothstep(3.35,4.38,elapsed)
			azimuth += 3.65*smoothstep(4.68,6.54,elapsed)
			azimuth -= 1.85*smoothstep(7.14,8.26,elapsed)
			azimuth += (PI+1.34)*smoothstep(8.26,9.39,elapsed)
			azimuth += 1.32*smoothstep(11.71,12.21,elapsed)*smoothstep(12.86,12.24,elapsed)
			azimuth -= (PI+.41)*smoothstep(12.91,13.97,elapsed)
			azimuth -= 1.08*smoothstep(14.04,14.81,elapsed)
			azimuth += 1.38*smoothstep(15.01,15.59,elapsed)
			azimuth -= (PI-.11)*smoothstep(15.61,16.26,elapsed)
			azimuth += PI*smoothstep(16.35,17.31,elapsed)
			azimuth -= .24*sin(PI*smoothstep(17.62,19.27,elapsed))
			azimuth -= 1.27*smoothstep(19.87,20.93,elapsed)*smoothstep(22.32,20.94,elapsed)
			pitch = .11+.22*sin(PI*smoothstep(19.19,19.93,elapsed))
			elevation = pitch
			angle = azimuth
	if mode in ["kneel","floor","crossed","recline","retrieve"]:
		point.y = clampf(height*.95,.53,.88) if mode=="retrieve" else .54
		if mode=="retrieve" and camera_mode==0 and film.is_empty():
			point.z -= .15
			dist *= 1.07
	if film=="directions":
		var zoom: float = smoothstep(1.2,2.6,clock)*smoothstep(5.8,4.85,clock)+smoothstep(7.,8.,clock)*smoothstep(14.7,13.,clock)
		angle = 1.39-.55*smoothstep(1.,4.,clock)-1.15*smoothstep(5.,12.,clock)-.95*smoothstep(15.,19.,clock)
		pitch = .146+.066*zoom
		point.y = .87-.53*zoom
		dist = 2.73-1.42*zoom
	if film=="support":
		var closer: float = smoothstep(6.5,8.91,clock)*smoothstep(13.6,11.1,clock)
		angle = -.13-2.44*smoothstep(2.1,9.6,clock)+3.27*smoothstep(12.,20.,clock)
		pitch = .21+.15*closer+.718*smoothstep(15.3,17.6,clock)*smoothstep(22.6,20.,clock)
		dist = 2.14-1.07*closer
		point = Vector3(-.16*closer,.411-.251*closer,-.1+.322*closer)
	if film=="wait":
		var close: float = smoothstep(2.,4.,clock)*smoothstep(9.8,8.,clock)
		angle = -.49+1.27*smoothstep(2.,7.,clock)-1.86*smoothstep(8.,14.,clock)
		pitch = .113+.36*close
		point = joint(3)+Vector3(0.,-.046-.115*close,-.148)
		dist = 1.83-1.07*close
	if film=="actions":
		angle = -.33+1.13*smoothstep(3.5,7.,clock)-1.48*smoothstep(8.,13.,clock)
		pitch = .12+.166*smoothstep(4.,6.,clock)*smoothstep(13.,11.,clock)
		dist = 2.58
		if mode=="retrieve":
			point.z -= .18
			dist += .21
			point.y += .06
		if mode=="hello":
			point.y = 1.31
			dist = 1.56
			point.x = .109
	if mode=="overhead":
		point.y = 1.03
		dist *= 1.11
	if film=="poses":
		angle = -.68+1.25*sin(clock*.21)
		pitch = .19
		dist = 3.21 if mode=="overhead" else 2.94
	if film=="steps":
		angle = 1.09
		pitch = .14
	if film=="review":
		angle = clock*1.44
	if film=="travel":
		angle = -.38-.95*smoothstep(1.,9.,clock)+1.59*smoothstep(10.,19.,clock)
	if film=="detail":
		point = joint(5)-Vector3.UP*.106
		angle = -.24+.47*sin(clock*.395)
		pitch = .043
		dist = 1.19
		if mode in ["fingers","grip"]:
			point = (joint(12)+joint(19))*.5
			angle = -.52 if mode=="grip" else .21+sin(elapsed)*.34
			dist = .69 if mode=="grip" else .89
			pitch = .203
		elif mode=="hello":
			point.x += .127
			dist = 1.54
	if camera_mode==1 or film=="face":
		point = joint(5)+Vector3.UP*.051
		if film=="face":
			dist = .53
			angle = .48*sin(.67*clock)
	elif camera_mode==2 or (film=="contacts" and mode in ["fingers","stretch","grip"]):
		point = (joint(12)+joint(19))*.5
		if film=="contacts":
			dist = .83
			pitch = .31
	elif camera_mode==3:
		point = rig.to_global(rig.get_bone_global_pose(joints.selected).origin)
	if focus==Vector3.ZERO or point.distance_to(focus)>1.6:
		focus = point
	focus = focus.lerp(point,1.-exp(-dt*12.))
	eye.position = focus+dist*Vector3(sin(angle)*cos(pitch),sin(pitch),-cos(angle)*cos(pitch))
	eye.look_at(focus)
	var orthographic: bool = mode=="studio" and camera_mode==0
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL if orthographic else Camera3D.PROJECTION_PERSPECTIVE
	eye.size = .679*dist
	eye.fov = 45.
	eye.h_offset = (.143 if orthographic else .116)*dist if panel.visible else 0.

func _process(_dt: float) -> void:
	if film.is_empty():
		var minimized: bool = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_MINIMIZED
		Engine.max_fps = 8 if minimized else 60
		set_physics_process(not minimized)
		RenderingServer.render_loop_enabled = not minimized
	var now: int = Time.get_ticks_usec()
	if not film.is_empty() and last_tick>0 and clock>1.:
		times.append((now-last_tick)/1000.)
	last_tick = now
	if Engine.get_process_frames()%12==0:
		performance.text = "%d FPS     %d bones     ×%.2f"%[Engine.get_frames_per_second(),rig.get_bone_count(),speed.value]

func finish() -> void:
	set_physics_process(false)
	times.sort()
	if not times.is_empty():
		print("LAB frames ",times.size()," average FPS ",1000./(times.reduce(func(sum: float, t: float) -> float: return sum+t,0.)/times.size())," median ms ",times[times.size()/2]," p95 ms ",times[int(.95*times.size())]," support drift ",max_drift," recoveries ",actor.deformation.recoveries)
	get_tree().quit(1 if failed else 0)
