extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var elapsed: float = 0.

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func advance() -> void:
	if not room.is_node_ready():
		return
	if elapsed==0.:
		room.set_physics_process(false)
		room.controls.hide()
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = elapsed
	elapsed += dt
	var walk_in: float = smoothstep(1.35,5.,t)
	var across: float = smoothstep(5.,8.4,t)
	var turn: float = smoothstep(8.4,12.8,t)
	var leave: float = smoothstep(14.6,17.9,t)
	var focus: Vector3 = Vector3(2.39,1.17,-1.245).lerp(Vector3(5.49,1.17,-.96),walk_in)
	var from: Vector3 = Vector3(.62,1.445,-1.245).lerp(Vector3(2.82,1.38,-1.245),walk_in)
	from = from.lerp(Vector3(3.53,1.267,-.43),across)
	focus = focus.lerp(Vector3(5.42,1.07,-1.27),across)
	from = from.lerp(Vector3(4.12,1.40,-1.245),turn)
	from = from.lerp(Vector3(1.16,1.47,-1.245),leave)
	room.eye.position = from
	room.eye.fov = lerpf(64.,74.,walk_in)
	var aim: Vector3 = (focus-from).normalized()
	if t>8.4:
		room.eye.rotation = Vector3(lerpf(-.096,-.158,turn),lerpf(-1.152,PI*.5,turn),0.)
	else:
		room.eye.look_at(from+aim)
	for trigger: float in [.71,11.85,13.55]:
		if t<trigger and elapsed>=trigger:
			room.click_object(room.eye.unproject_position(room.pocket_closed))
			print("Dressing room slider ",room.pocket_open)
	room.advance_door(dt)
	if elapsed>=18.:
		quit()
