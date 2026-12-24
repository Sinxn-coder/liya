extends SceneTree
## Godot movie pass through the same room, materials and inputs as Desk mode.

const Room = preload("res://bedroom.gd")
var room: Room
var elapsed: float = 0.
var typed: int = 0

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func shot(eye: Vector3, focus: Vector3, fov: float) -> void:
	room.eye.position = room.DESK_CENTER+eye
	room.eye.look_at(room.DESK_CENTER+focus)
	room.eye.fov = fov

func advance() -> void:
	if not room.is_node_ready():
		return
	var pc: Room.Computer = room.computer
	var t: float = elapsed
	elapsed += 1./Engine.physics_ticks_per_second
	if t==0.:
		room.set_physics_process(false)
		room.controls.hide()
	if t<2.8:
		var s: float = smoothstep(0.,2.8,t)
		shot(Vector3(-1.45+.49*s,1.487,-1.84+.51*s),Vector3(.014,.89,-.18),41.)
	elif t<7.:
		if room.mode!="desk":
			room.command("desk")
		var s: float = smoothstep(2.8,7.,t)
		room.angle_view = Vector2(-2.54-.88*s,.363+.10*s)
		room.update_view()
	elif t<9.9:
		var s: float = smoothstep(7.,9.9,t)
		shot(Vector3(-.26+.19*s,1.94,-.351+.40*s),Vector3(-.134,1.11,.097),43.)
	elif t<12.7:
		var s: float = smoothstep(9.9,12.7,t)
		shot(Vector3(.024+.213*s,1.193,-.484),Vector3(.51,1.,-.036),37.)
	elif t<16.4:
		var s: float = smoothstep(12.7,16.4,t)
		shot(Vector3(-.14-.263*s,1.092,-.422),Vector3(-.095-.213*s,.773,-.155),32.)
		pc.target = pc.MOUSE+Vector3(.036*cos(t*3.),0.,.026*sin(t*4.))
		if t<15.55 and elapsed>=15.55:
			pc.clicks[0] = .12
	elif t<19.1:
		var s: float = smoothstep(16.4,19.1,t)
		shot(Vector3(-.19+.095*s,1.12,-.52),Vector3(-.134,1.039,.146),41.)
	else:
		room.controls.show()
		room.angle_view = Vector2(-2.937,.37)
		room.eye.fov = 49.
		room.update_view()
	var message: String = "Hello Liya"
	if typed<message.length() and t>=13.24+.429*typed:
		var key: InputEventKey = InputEventKey.new()
		key.pressed = true
		key.unicode = message.unicode_at(typed)
		key.keycode = message.to_upper().unicode_at(typed) as Key
		room.desk_input(key)
		typed += 1
	if t<18.57 and elapsed>=18.57:
		var uv: Vector2 = pc.screen.NOTES.get_center()/pc.screen.SIZE
		var a: float = (.5-uv.x)*.84/.9
		var pos: Vector3 = pc.CURVE+Vector3(.8988*sin(a),(.5-uv.y)*.36,.8988*cos(a))
		pc.click(room.eye,room.eye.unproject_position(room.DESK_CENTER+pos))
	if elapsed>=20.5:
		quit()
