extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var elapsed: float = 0.

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func shot(source: Vector3, focus: Vector3, fov: float) -> void:
	room.eye.position = source
	room.eye.look_at(focus)
	room.eye.fov = fov

func advance() -> void:
	if not room.is_node_ready():
		return
	if elapsed==0.:
		room.set_physics_process(false)
		room.controls.hide()
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = elapsed
	elapsed += dt
	if t<4.6:
		var a: float = smoothstep(.25,4.6,t)
		shot(Vector3(1.55,1.52,-.62).lerp(Vector3(.94,1.30,.12),a),
			Vector3(-2.3,1.07,.65).lerp(Vector3(-2.30,1.276,.12),a),49.)
	elif t<8.1:
		var a: float = smoothstep(4.6,8.1,t)
		shot(Vector3(-1.47,2.216,1.556).lerp(Vector3(-1.57,2.344,.956),a),
			Vector3(-2.156,2.346,1.264),36.)
	elif t<12.8:
		var a: float = smoothstep(8.1,12.8,t)
		shot(Vector3(-1.398,.479,.83).lerp(Vector3(-1.634,.338,1.483),a),
			Vector3(-2.108,.264,1.125).lerp(Vector3(-2.10,.245,1.285),a),37.)
	elif t<17.3:
		var a: float = smoothstep(12.8,17.3,t)
		shot(Vector3(1.26,1.27,.09).lerp(Vector3(-.012,1.422,.16),a),
			Vector3(-2.16,1.305,.12),48.)
	else:
		var a: float = smoothstep(17.3,20.5,t)
		shot(Vector3(-.012,1.422,.16).lerp(Vector3(1.418,1.495,.69),a),
			Vector3(-2.16,1.305,.12).lerp(Vector3(-2.16,1.072,-.47),a),48.)
	for trigger: float in [2.1,13.15,17.65]:
		if t<trigger and elapsed>=trigger:
			var point: Vector3 = Vector3(-2.30,1.55,.42) if trigger<4. else Vector3(-2.16,1.55,1.25)
			room.click_object(room.eye.unproject_position(point))
			print("Window open ",room.window_open," curtains drawn ",room.curtains_closed)
	room.advance_window(dt)
	if elapsed>=20.5:
		quit()
