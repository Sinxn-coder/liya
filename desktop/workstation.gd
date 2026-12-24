extends Node3D

# Local, non-executable coding example. Screen updates follow actual key contacts.
const SOURCE := "from math import sin\n\ndef wave(t):\n    return sin(t)\n\nfor i in range(10):\n    print(wave(i))\n"
const ROWS := ["~1234567890-=<","~qwertyuiop[]/","~asdfghjkl;'\n","~zxcvbnm,.?","~~~ "]
const FILES := ["","res://synthesis.ogv","res://moonfilm.ogv"]
# Projected Free3 distal joint to fingertip distances with a curled hand.
const PAD_HEIGHT := {"Index":.02556,"Middle":.02670,"Ring":.02208,"Little":.02014,"Thumb":.02155}
var mode := 0
var monitor: Label
var code: RichTextLabel
var status: Label
var blink_time := 0.0
var caret := true
var glow := OmniLight3D.new()
var viewport := SubViewport.new()
var video := VideoStreamPlayer.new()
var keys: Dictionary = {}
var cursor := 0
var finger := "Index"
var hand := "L"
var key: Node3D
var key_home := Vector3.ZERO
var beat := 0.0
var duration := .24
var pressed := false
var strikes := 0
var manual_task: bool = false
var accepted: int = 0
var mouse_requested: bool = false
var focus_point: Vector3 = Vector3(2,1.17,10.05)

func accept_character(c: String) -> void:
	if accepted<9 and c.to_lower()==SOURCE[accepted]:
		accepted += 1

var mouse_grip := preload("res://mouse_grip.gd").new()
var explorer_selection := ColorRect.new()
var selection_pulse: float = 0.
var rests: Array[Vector3] = [Vector3(2.085,.895,9.50),Vector3(1.915,.895,9.50)]
var landing: Array[Vector3] = rests.duplicate()
var muted := false
var diagnostic := "--equipment" in OS.get_cmdline_user_args() or "--hardware" in OS.get_cmdline_user_args()
var min_gap := INF
var layer := 1.0
var shift: Node3D
var shifted := false
var shift_ok := false
var click := AudioStreamPlayer3D.new()
var stereo := AudioEffectPanner.new()
var speaker_bus := -1
var keystroke_rng := RandomNumberGenerator.new()

func sound_setup() -> void:
	# Short, non-looping mechanical switch impulse. No recorded audio input.
	var pcm := PackedByteArray()
	pcm.resize(4096)
	keystroke_rng.seed = 314
	for i: int in 2048:
		var t := i/44100.0
		var high := sin(t*16300)+keystroke_rng.randf_range(-1,1)
		var impulse := high*exp(-t*770)+.58*sin(t*2820)*exp(-t*147)
		if t>.017:
			impulse += .39*sin((t-.017)*8110)*exp(-(t-.017)*401)
		pcm.encode_s16(i*2,int(10400*impulse))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 44100
	sample.data = pcm
	add_child(click)
	click.stream = sample
	click.unit_size = .48
	click.volume_db = -19
	click.max_distance = 5
	speaker_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(speaker_bus,"DeskAudio")
	AudioServer.add_bus_effect(speaker_bus,stereo)
	video.bus = AudioServer.get_bus_name(speaker_bus)

func _exit_tree() -> void:
	if speaker_bus>0 and speaker_bus<AudioServer.bus_count and AudioServer.get_bus_name(speaker_bus)=="DeskAudio":
		AudioServer.remove_bus(speaker_bus)

func update_audio() -> void:
	var listener := get_viewport().get_camera_3d()
	if listener==null:
		return
	var delta := Vector3(2,1.0,9.95)-listener.global_position
	stereo.pan = clampf(delta.normalized().dot(listener.global_basis.x),-.8,.8)
	video.volume_db = -80 if muted else -5+linear_to_db(minf(1,1.6/maxf(.1,delta.length())))


func label(s: String, x: int, y: int, size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = s
	node.position = Vector2(x,y)
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",color)
	viewport.add_child(node)
	return node

func band(x: int, y: int, w: int, h: int, tint: String) -> void:
	var box := ColorRect.new()
	box.position = Vector2(x,y)
	box.size = Vector2(w,h)
	box.color = Color(tint)
	viewport.add_child(box)

const KEY_LAYER: int = 1 << 18

func add_switches(studio: Node3D) -> void:
	for cap: MeshInstance3D in studio.find_children("Key_*","MeshInstance3D",true,false):
		var switch: StaticBody3D = StaticBody3D.new()
		switch.collision_layer = KEY_LAYER
		switch.collision_mask = 0
		var hit: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		var bounds: AABB = cap.get_aabb()
		box.size = bounds.size
		hit.shape = box
		hit.position = bounds.get_center()
		switch.add_child(hit)
		cap.add_child(switch)

func touches_cap(tip: Vector3, digit: String, cap: Node3D) -> bool:
	var pad: Vector3 = tip+Vector3(0,-float(PAD_HEIGHT[digit]),.009 if digit=="Thumb" else .006)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pad+Vector3.UP*.007,pad-Vector3.UP*.004,KEY_LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider.get_parent()==cap

func setup(studio: Node3D) -> void:
	add_switches(studio)
	shift = studio.find_child("Key_3_0",true,false)
	for j: int in ROWS.size():
		for i: int in ROWS[j].length():
			if ROWS[j][i]!="~":
				keys[ROWS[j][i]] = studio.find_child("Key_%d_%d"%[j,i],true,false)
	viewport.size = Vector2i(960,540)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var fill := ColorRect.new()
	fill.size = Vector2(960,540)
	fill.color = Color("121929")
	viewport.add_child(fill)
	band(0,0,960,54,"1e2a41")
	band(0,54,190,441,"101627")
	band(190,0,222,54,"121929")
	band(190,0,222,4,"61d1c0")
	band(0,495,960,45,"214d59")
	band(0,172,190,36,"24304b")
	for j: int in 3:
		label("●",20+j*27,11,21,Color(["f47d83","f8c365","63d6b7"][j]))
	label("LIYA",114,13,20,Color("b2c4d6"))
	label("  main.py     ×",213,10,24,Color("a2eddb"))
	label("EXPLORER",22,79,18,Color("7288a4"))
	label("  src",23,131,22,Color("d7e3f6"))
	label("main.py",47,174,22,Color("95ede0"))
	label("input.py",47,214,22,Color("8fa8c6"))
	label("tests",38,267,22,Color("9ab0cf"))
	label("README",38,309,22,Color("9ab0cf"))
	label(" 1\n 2\n 3\n 4\n 5\n 6\n 7\n 8\n 9\n10",209,79,24,Color("657693"))
	label("Python   3.12",768,12,20,Color("91aacb"))
	code = RichTextLabel.new()
	code.position = Vector2(270,79)
	code.size = Vector2(679,405)
	code.bbcode_enabled = true
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas","Cascadia Mono","DejaVu Sans Mono"])
	code.add_theme_font_override("normal_font",mono)
	code.add_theme_font_size_override("normal_font_size",27)
	code.add_theme_constant_override("line_separation",5)
	code.add_theme_color_override("default_color",Color("dfebff"))
	viewport.add_child(code)
	monitor = label("main    /    Local editor",24,503,21,Color("cef7ee"))
	status = label("",704,503,20,Color("cef7ee"))
	refresh()
	explorer_selection.position = Vector2(0,172)
	explorer_selection.size = Vector2(190,36)
	explorer_selection.color = Color(.34,.73,.94,.24)
	explorer_selection.visible = false
	viewport.add_child(explorer_selection)
	mouse_grip.setup(studio,viewport)
	viewport.add_child(video)
	video.expand = true
	video.size = Vector2(960,540)
	sound_setup()
	update_audio()
	video.finished.connect(replay)
	var panel := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(.708,.39825)
	panel.mesh = plane
	panel.position = Vector3(2,1.161,10.076)
	panel.rotation.y = PI
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture = viewport.get_texture()
	panel.material_override = surface
	add_child(panel)
	var laptop: MeshInstance3D = MeshInstance3D.new()
	var display: QuadMesh = QuadMesh.new()
	display.size = Vector2(.343,.193)
	laptop.mesh = display
	laptop.position = Vector3(2,.929,9.689)
	laptop.rotation.y = PI
	laptop.material_override = surface
	laptop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(laptop)
	add_child(glow)
	glow.position = Vector3(2,1.164,9.89)
	glow.omni_range = 1.18
	glow.light_energy = .19
	glow.light_color = Color("8fb5eb")
	var bounce: SpotLight3D = SpotLight3D.new()
	add_child(bounce)
	bounce.position = Vector3(2,.968,9.68)
	bounce.rotation.x = .21
	bounce.spot_angle = 66.
	bounce.spot_range = .72
	bounce.spot_attenuation = .43
	bounce.light_energy = .115
	bounce.light_color = Color("a6d3f7")
	bounce.light_specular = .36
	select_key()

func _process(dt: float) -> void:
	if selection_pulse>0.:
		selection_pulse = maxf(0.,selection_pulse-dt*2.8)
		explorer_selection.color.a = .24+.33*selection_pulse*selection_pulse
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if mode!=0:
		update_audio()
		return
	blink_time += dt
	if blink_time>.55:
		caret = not caret
		blink_time = 0
		refresh()

func refresh() -> void:
	var fragment := SOURCE.left(cursor)
	var painted := fragment
	for keyword: String in ["from","import","def","return","for","in "]:
		painted = painted.replace(keyword,"[color=#e59cda]"+keyword+"[/color]")
	for keyword: String in ["sin","wave","print","range"]:
		painted = painted.replace(keyword,"[color=#76dbd4]"+keyword+"[/color]")
	code.text = painted+("[color=#f7c779]▏[/color]" if caret else "")
	status.text = "Ln %d    Col %d    UTF-8"%[fragment.count("\n")+1,fragment.length()-fragment.rfind("\n")]
	if mode==0:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func replay() -> void:
	if mode>0:
		video.play()

func change(next: int) -> void:
	video.stop()
	video.stream = null
	video.visible = false
	mode = 0
	reset()
	if next>0 and ResourceLoader.exists(FILES[next]):
		video.stream = load(FILES[next]) as VideoStream
		if video.stream:
			mode = next
			update_audio()
			video.visible = true
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			video.play()
			return
	if next>0:
		monitor.text = "Media unavailable   /   "+FILES[next].get_file()
	refresh()

func reset() -> void:
	if mouse_grip.elapsed>=0:
		mouse_grip.release()
	if key:
		key.position = key_home
	shift.position.y = .83
	beat = 0
	if pressed:
		cursor %= SOURCE.length()
		select_key()

func select_key() -> void:
	pressed = false
	min_gap = INF
	beat = 0
	var c := SOURCE[cursor]
	shifted = c in "():"
	shift_ok = not shifted
	var physical: String = {"(":"9",")":"0",":":";"}.get(c,c)
	key = keys[physical]
	key_home = key.position
	hand = "L" if physical in "12345qwertasdfgzxcvb " else "R"
	finger = "Index"
	if physical==" ":
		finger = "Thumb"
		hand = "L" if SOURCE.left(cursor).count(" ")%2==0 else "R"
	elif physical in "3edc8ik,":
		finger = "Middle"
	elif physical in "2wsx9ol.":
		finger = "Ring"
	elif physical in "1qaz0p;\n":
		finger = "Little"
	duration = .304+.031*sin(cursor*1.74)+(.19 if c=="\n" else .052 if shifted else 0.0)

func point(rig: Skeleton3D, idx: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(idx).origin)

# Distance from knuckle to the last joint at the bottom of a stroke.
func finger_reach(rig: Skeleton3D, base: int, pad: float, height: float) -> float:
	var scale := rig.global_basis.x.length()
	var name_id := String(rig.get_bone_name(base)).trim_suffix("1")
	var a := rig.get_bone_rest(rig.find_bone(name_id+"2")).origin.length()*scale
	var b := rig.get_bone_rest(rig.find_bone(name_id+"3")).origin.length()*scale
	var drop := height-(.833+pad)
	return sqrt(maxf(.0001,a*a+b*b+2*a*b*cos(.62)-drop*drop))

func type_at(dt: float, rig: Skeleton3D, motion: RefCounted, roll: float) -> float:
	layer = move_toward(layer,1.0 if mode==0 else 0.0,dt*2.4)
	roll *= smoothstep(0,1,layer)
	if roll<.01 or not key:
		return 0
	var using_mouse := roll>.998 and not pressed and (not manual_task or mouse_requested) and mouse_grip.advance(dt,strikes,viewport)
	if using_mouse or (manual_task and not pressed and strikes>=accepted):
		beat = 0
	elif roll>.998:
		beat += dt
	else:
		reset()
	var t := clampf(beat/duration,0,1)
	var tap := smoothstep(.42,.60,t)*smoothstep(.99,.77,t)
	var reach := smoothstep(0,.41,t)
	var press := smoothstep(.59,.66,t)*smoothstep(.79,.70,t)
	if pressed:
		key.position.y = key_home.y-.002*press
	var contact := key_home+Vector3.UP*(.0046-.002*press)
	var attention: Vector3 = Vector3(2,1.17,10.05)
	if manual_task:
		attention = Vector3(2,.951,9.689)
		if using_mouse:
			attention.x += .119*smoothstep(.48,1.85,mouse_grip.elapsed)
		elif beat>0 and cursor in [0,4,7]:
			attention = attention.lerp(contact,.62)
	focus_point = focus_point.lerp(attention,1.-exp(-dt*7.))
	var max_gap := 0.0
	for side: String in ["L","R"]:
		var sign_x := 1.0 if side=="L" else -1.0
		var prefix := "J_Bip_"+side+"_"
		var modifier := shifted and side=="L" and not using_mouse
		var active := (side==hand or modifier) and not using_mouse
		var digit := "Little" if modifier else (finger if active else "Index")
		var weight_reach := smoothstep(0,.29,t) if modifier else reach
		var stroke := smoothstep(.3,.48,t)*smoothstep(.99,.81,t) if modifier else tap
		var tip := rig.find_bone(prefix+digit+"3")
		var palm := rig.find_bone(prefix+"Hand")
		var upper := rig.find_bone(prefix+"UpperArm")
		var lower := rig.find_bone(prefix+"LowerArm")
		var idx := 0 if side=="L" else 1
		var dest := Vector3(shift.position.x,.833,shift.position.z) if modifier else contact
		if digit=="Thumb":
			dest.x += sign_x*.032
		var weight := smoothstep(.1,1,roll)
		var basis := rig.global_basis.orthonormalized()
		var aligned := Basis(Vector3.RIGHT,.21)*Basis(Vector3.FORWARD*sign_x,Vector3.UP,Vector3.RIGHT*sign_x)
		var joint := rig.find_bone(prefix+digit+"1")
		var knuckle := rig.get_bone_global_rest(joint).origin-rig.get_bone_global_rest(palm).origin
		var offset := aligned*knuckle*rig.global_basis.get_scale().abs()
		var reach_z := finger_reach(rig,joint,float(PAD_HEIGHT[digit]),.895+offset.y)
		var goal := Vector3(dest.x-offset.x,.895,dest.z-offset.z-.006-reach_z)
		if digit=="Thumb":
			goal = Vector3(dest.x+sign_x*.056,.895,dest.z-.054)
		if active:
			landing[idx] = goal
		var wrist := rests[idx].lerp(landing[idx],weight_reach) if active else rests[idx]
		if active:
			# Clear the caps on a long reach, settling before finger contact.
			var excursion: float = rests[idx].distance_to(landing[idx])
			wrist.y += minf(.013,.12*excursion)*sin(PI*weight_reach)
		# Park the opposite hand clear of a reach into the centre column.
		if not active and not shifted:
			var safe := 2.0+sign_x*.116
			if (wrist.x-safe)*sign_x<0:
				wrist.x = lerpf(wrist.x,safe,weight_reach)
				if t>=1:
					rests[idx] = wrist
		motion.solve(upper,lower,palm,rig.to_local(wrist),Vector3(-sign_x*.5,-1,0),weight)
		# Carry pronation through the forearm instead of wringing the wrist seam.
		var current := rig.get_bone_global_pose(palm)
		motion.align_forearm(lower,palm,basis.inverse()*aligned,weight)
		current.basis = current.basis.orthonormalized().slerp(basis.inverse()*aligned,weight)
		preload("res://joint_rotation.gd").apply(rig,palm,current)
		# Reset additive clip rotations before solving. The key stroke has no wrist component.
		for d: String in ["Index","Middle","Ring","Little","Thumb"]:
			for j: int in range(1,4):
				var bone := rig.find_bone(prefix+d+str(j))
				var neutral := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
				rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(neutral,weight))
		var target := dest+Vector3(0,float(PAD_HEIGHT[digit]),-.009 if digit=="Thumb" else -.006)
		for d: String in ["Index","Middle","Ring","Little","Thumb"]:
			var base := rig.find_bone(prefix+d+"1")
			var mid := rig.find_bone(prefix+d+"2")
			var end := rig.find_bone(prefix+d+"3")
			var origin := point(rig,base)
			var active_tap := stroke if active and d==digit else 0.0
			var a := rig.get_bone_rest(mid).origin.length()*rig.global_basis.x.length()
			var b := rig.get_bone_rest(end).origin.length()*rig.global_basis.x.length()
			var arc: float = {"Index":.215,"Middle":.186,"Ring":.235,"Little":.295,"Thumb":0.0}[d]
			var spare := origin+Vector3(0,-a*sin(arc)-b*sin(arc+.54),a*cos(arc)+b*cos(arc+.54))
			var axis := (rig.get_bone_global_pose(end).origin-rig.get_bone_global_pose(mid).origin).normalized()
			var last_angle := arc+.82+active_tap*(1.34-arc-.82)
			var aim := Vector3(0,-sin(last_angle),cos(last_angle))
			if d=="Thumb":
				spare = point(rig,palm)+Vector3(-sign_x*.056,-.024,.045)
				aim = Vector3(-.004*sign_x,-.014,.009)
			var destination := spare.lerp(target,active_tap)
			motion.solve(base,mid,end,rig.to_local(destination),Vector3.UP,weight)
			motion.orient(end,axis,basis.inverse()*aim,weight)
		if t>=1 and active:
			rests[idx] = landing[idx]
		var gap := point(rig,tip).distance_to(target)
		if modifier:
			shift_ok = gap<.005 and stroke>.97 and touches_cap(point(rig,tip),digit,shift)
			shift.position.y = .828 if shift_ok else .83
		elif active and tap>.98:
			max_gap = gap
			min_gap = minf(min_gap,gap)
			if gap<.005 and shift_ok and touches_cap(point(rig,tip),digit,key):
				key.position.y = key_home.y-.002*press
				if not pressed:
					pressed = true
					strikes += 1
					if not muted and DisplayServer.get_name()!="headless":
						click.position = key_home
						click.pitch_scale = keystroke_rng.randf_range(.88,1.12)
						click.play()
					cursor += 1
					caret = true
					blink_time = 0
					refresh()
					if diagnostic:
						print("PRESS ",strikes," ",key.name," ",side,digit," error ",gap)
	if using_mouse and mouse_grip.grip(rig,motion):
		explorer_selection.visible = mouse_grip.clicks%2==1
		selection_pulse = 1.
		monitor.text = "Explorer   /   main.py" if explorer_selection.visible else "main    /    Local editor"
		if not muted and DisplayServer.get_name()!="headless":
			click.position = mouse_grip.mouse.position
			click.pitch_scale = 1.43
			click.play()
	if t>=1:
		if cursor>=SOURCE.length():
			cursor = 0
		shift.position.y = .83
		key.position = key_home
		if diagnostic and not pressed:
			print("MISS ",key.name," ",min_gap)
		select_key()
	return max_gap
