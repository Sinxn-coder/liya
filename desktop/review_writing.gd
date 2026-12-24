extends SceneTree
## Film the actual bedroom and pen rig without opening the personal diary.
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
		room.command("writing")
		if not room.writer:
			quit(1)
			return
		print("Entry duration ",room.writer.book.letter.duration)
	elapsed += dt
	var writer: Room.Writer = room.writer
	room.corner.advance(dt,room.START,room.RADIUS)
	room.advance_writing(dt)
	var stage: float = writer.routine.phase
	if stage<writer.Routine.READY:
		var detail_shot: bool = writer.routine.returning or "--close" in OS.get_cmdline_user_args()
		if detail_shot!=room.close_up:
			room.writing_view(detail_shot)
		room.update_view()
		if not detail_shot:
			var push: float = smoothstep(.21,1.5,stage)*(1.-smoothstep(4.1,5.51,stage))
			var aim_at: Vector3 = Vector3(-.423,.855,.285).lerp(writer.routine.camera_focus,.72)
			room.eye.look_at(room.eye.global_position+(-room.eye.basis.z).lerp((writer.to_global(aim_at)-room.eye.global_position).normalized(),push))
			room.eye.fov = 54.-push*17.
		return
	t = writer.elapsed
	var close: float = smoothstep(1.,3.4,t)
	var high: float = smoothstep(12.,15.,t)*(1.-smoothstep(27.9,29.82,t))
	var start: Vector3 = Vector3(.826,1.283,-.266)
	var pos: Vector3 = start.lerp(Vector3(-.145,1.043,.116),close).lerp(Vector3(.018,1.103,.079),high)
	pos.z += .068*sin(close*PI)
	pos.y += .16*sin(close*PI)
	var aim: Vector3 = Vector3(0.,1.005,.209).lerp(Vector3(.043,.787,.001),close).lerp(Vector3(.018,.773,.0),high)
	var follow: Vector3 = (writer.gaze-Vector3(.043,.787,.001))*.37*close*(1.-high)
	aim += follow
	pos += follow
	var detail: float = smoothstep(6.,8.,t)*(1.-smoothstep(11.,12.95,t))
	room.eye.position = writer.to_global(pos)
	room.eye.look_at(writer.to_global(aim))
	room.eye.fov = lerpf(54.,39.,close)-detail*10.
	if floori(t)!=floori(t+dt):
		print("Writing ",roundi(t)," s, maximum nib gap in mm ",writer.contact_error*1000.)
