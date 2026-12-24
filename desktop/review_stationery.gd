extends SceneTree
## Review the real drawer motion, then the diary cover and the matching clip.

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
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = elapsed
	if t==0.:
		room.set_physics_process(false)
		room.controls.hide()
		room.preview_drawer()
		room.corner.targets[0] = false
	elapsed += dt
	if t<.75 and elapsed>=.75 or t<8.45 and elapsed>=8.45:
		room.corner.interact(room.corner.drawers[0])
	room.corner.advance(dt,room.viewer.global_position,room.RADIUS)
	var close: float = smoothstep(1.55,3.35,t)*(1.-smoothstep(6.3,7.9,t))
	var shift: float = smoothstep(4.05,5.9,t)
	var move_in: float = smoothstep(0.,1.76,t)*(1.-smoothstep(7.85,9.5,t))
	var start: Vector3 = Vector3(.563,1.22,-1.328)
	var wide: Vector3 = start.lerp(Vector3(.554,1.51,-.884),move_in)
	var focus: Vector3 = Vector3(.532,.64,-.323).lerp(Vector3(.531,.588,-.426),move_in)
	var near: Vector3 = Vector3(.600,1.096,-.55).lerp(Vector3(.410,1.060,-.594),shift)
	var subject: Vector3 = Vector3(.555,.59,-.420).lerp(Vector3(.500,.591,-.420),shift)
	room.eye.position = room.DESK_CENTER+wide.lerp(near,close)
	room.eye.look_at(room.DESK_CENTER+focus.lerp(subject,close))
	room.eye.fov = lerpf(32.,17.,move_in)+close*12.5
	if elapsed>=9.8:
		quit()
