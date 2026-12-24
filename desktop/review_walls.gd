extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var elapsed: float = 0.
var start: Transform3D
var doors: bool = "--doors" in OS.get_cmdline_user_args()

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func shot(source: Vector3, focus: Vector3, fov: float) -> void:
	room.eye.position = source
	room.eye.look_at(focus)
	room.eye.fov = fov

func show_doors(t: float, dt: float) -> void:
	var wide: Vector3 = Vector3(-.47,1.34,.48)
	var focus: Vector3 = Vector3(1.97,1.04,-1.86)
	if t<3.6:
		var a: float = smoothstep(.32,3.6,t)
		shot(wide.lerp(Vector3(1.38,1.225,-1.48),a),focus.lerp(Vector3(2.37,1.23,-1.285),a),lerpf(47.,45.,a))
	else:
		var a: float = smoothstep(3.8,5.6,t)
		shot(Vector3(1.38,1.225,-1.48).lerp(wide,a),Vector3(2.37,1.23,-1.285).lerp(focus,a),lerpf(45.,47.,a))
	for trigger: float in [4.1,6.4]:
		if t<trigger and elapsed>=trigger:
			room.click_object(room.eye.unproject_position(room.pocket_closed))
			print("Sliding door opening ",room.pocket_open)
	room.advance_door(dt)
	if elapsed>=8.4:
		quit()

func advance() -> void:
	if not room.is_node_ready():
		return
	if elapsed==0.:
		room.set_physics_process(false)
		room.controls.hide()
		start = Transform3D(Basis.from_euler(Vector3(-.123,1.90,0.)),room.WINDOW_VIEW+Vector3.UP*1.51)
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = elapsed
	elapsed += dt
	if doors:
		show_doors(t,dt)
		return
	if t<4.8:
		var a: float = smoothstep(.65,4.8,t)
		shot(start.origin.lerp(Vector3(-.225,1.537,.18),a),
			(start.origin-start.basis.z*4.05).lerp(Vector3(-2.30,1.526,.12),a),lerpf(50.,46.,a))
	elif t<9.9:
		var a: float = smoothstep(5.,9.9,t)
		shot(Vector3(-.225,1.537,.18).lerp(Vector3(1.32,1.445,.12),a),
			Vector3(-2.3,1.526,.12).lerp(Vector3(-2.3,1.02,.12),a),lerpf(46.,47.,a))
	elif t<13.8:
		var a: float = smoothstep(9.9,13.8,t)
		shot(Vector3(.72,1.566,1.075).lerp(Vector3(-.856,1.415,.03),a),
			Vector3(-1.04,1.174,-1.9).lerp(Vector3(-.915,1.615,-2.59),a),lerpf(53.,46.,a))
	elif t<17.4:
		var a: float = smoothstep(13.8,17.4,t)
		shot(Vector3(-1.47,1.24,-.32).lerp(Vector3(.27,1.472,-.446),a),
			Vector3(-1.49,1.246,2.59).lerp(Vector3(-1.79,1.08,1.88),a),lerpf(45.,51.,a))
	else:
		var a: float = smoothstep(17.4,20.5,t)
		shot(Vector3(-1.33,1.551,1.65).lerp(Vector3(.534,1.565,-.115),a),
			Vector3(2.30,1.396,.04).lerp(Vector3(2.30,1.58,.04),a),lerpf(42.,39.,a))
	for trigger: float in [4.45,6.25,8.20]:
		if t<trigger and elapsed>=trigger:
			var point: Vector3 = Vector3(-2.30,1.55,.42) if trigger<5. else Vector3(-2.16,1.55,1.25)
			room.click_object(room.eye.unproject_position(point))
			print("Window open ",room.window_open," curtains drawn ",room.curtains_closed)
	room.advance_window(dt)
	if elapsed>=20.5:
		quit()
