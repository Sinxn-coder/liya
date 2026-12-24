extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var elapsed: float = 0.
var start: Transform3D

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
		start = room.eye.transform
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = elapsed
	elapsed += dt
	if t<5.:
		var a: float = smoothstep(.8,5.,t)
		shot(start.origin.lerp(Vector3(.59,1.161,.426),a),
			(start.origin-start.basis.z*2.61).lerp(Vector3(1.115,1.007,1.46),a),lerpf(room.START_FOV,37.,a))
	elif t<8.7:
		var a: float = smoothstep(5.,8.7,t)
		shot(Vector3(.574,.495,.286).lerp(Vector3(1.756,.414,.305),a),
			Vector3(1.115,.301,1.352),43.)
	elif t<13.3:
		var a: float = smoothstep(8.7,13.3,t)
		shot(Vector3(2.033,1.048,.587).lerp(Vector3(1.806,2.352,1.289),a),
			Vector3(1.867,.451,1.92).lerp(Vector3(1.36,.736,2.17),a),lerpf(43.,39.,a))
	elif t<17.7:
		var a: float = smoothstep(13.3,17.7,t)
		shot(Vector3(1.83,1.326,-.29).lerp(Vector3(.465,1.521,-.43),a),
			Vector3(1.253,.692,1.667),51.)
	else:
		var a: float = smoothstep(17.7,20.5,t)
		shot(Vector3(.465,1.521,-.43).lerp(Vector3(.355,1.595,-1.443),a),
			Vector3(1.253,.692,1.667).lerp(Vector3(.024,.935,1.923),a),lerpf(51.,53.,a))
	for trigger: float in [9.18,10.95]:
		if t<trigger and elapsed>=trigger:
			var at: Vector3 = room.DESK_CENTER+Vector3(.532,.618,-.317+room.corner.drawers[0].position.z)
			room.click_object(room.eye.unproject_position(at))
			print("Top drawer open ",room.corner.targets[0])
	for trigger: float in [13.7,17.78]:
		if t<trigger and elapsed>=trigger:
			room.click_object(room.eye.unproject_position(room.corner.chair.global_position+Vector3.UP*.459))
			print("Facing desk ",room.corner.chair.turned)
	room.corner.advance(dt,room.viewer.global_position,room.RADIUS)
	if elapsed>=20.5:
		quit()
