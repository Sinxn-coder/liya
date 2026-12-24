extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var time: float = 0.
var previous: float = 0.

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func mark(t: float) -> bool:
	return previous<t and time>=t

func touch(pressed: bool, button: MouseButton, world: Vector3) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = room.eye.unproject_position(world)
	room._unhandled_input(e)

func slide(motion: Vector2) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.relative = motion
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	room._unhandled_input(e)

func advance() -> void:
	if not room.is_node_ready():
		return
	var dt: float = 1./Engine.physics_ticks_per_second
	previous = time
	time += dt
	if mark(.7):
		room.command("blanket")
	if mark(1.5):
		room.command("fold_start")
	if time>=1.5 and time<3.1:
		room.adjust("fold",.81*smoothstep(1.5,2.95,time))
	if mark(3.5):
		room.command("pin")
		touch(true,MOUSE_BUTTON_RIGHT,room.BED_CENTER+Vector3(.21,.712,.57))
		print("Lifting ",room.bed.held)
	if time>=3.5 and time<4.6:
		slide(Vector2(.26,-1.)*137.*dt)
	if mark(4.72):
		touch(false,MOUSE_BUTTON_RIGHT,room.BED_CENTER)
	if mark(5.45):
		var p: Vector3 = room.bed.grip
		touch(true,MOUSE_BUTTON_LEFT,room.BED_CENTER+p+room.bed.blanket.offset_at(p))
		print("Grabbing raised fabric ",room.bed.held)
	if time>=5.45 and time<6.42:
		slide(Vector2(-77.,-23.)*dt)
	if mark(6.6):
		touch(false,MOUSE_BUTTON_LEFT,room.BED_CENTER)
	if mark(7.1):
		room.command("drop")
	if mark(8.1):
		room.command("reset")
	if mark(9.1):
		room.command("sofa")
	if mark(10.2):
		room.command("sit")
	if time>=11.25 and time<12.9:
		room.adjust("side",.5+.475*smoothstep(11.25,12.8,time))
		room.adjust("lean",.32+.58*smoothstep(11.25,12.8,time))
	if mark(13.5):
		room.command("inspect")
	if time>=14.5 and time<16.3:
		room.adjust("side",.975-.91*smoothstep(14.5,16.2,time))
		room.adjust("lean",.90-.86*smoothstep(14.5,16.2,time))
	if mark(16.65):
		room.command("inspect")
	if mark(18.05):
		room.command("sit")
	if mark(19.5):
		room.command("walk")
	if time>=20.5:
		quit()
