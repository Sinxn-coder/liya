extends SceneTree
## Time-lapse of the local day, followed by the switch and vent in real time.
const Room = preload("res://bedroom.gd")
var room: Room
var tick: int = 0

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(render)

func shot(at: Vector3, aim: Vector3, fov: float) -> void:
	room.eye.position = at
	room.eye.look_at(aim)
	room.eye.fov = fov

func render() -> void:
	if not room.is_node_ready():
		return
	if tick==0:
		room.controls.hide()
		room.set_physics_process(false)
	var t: float = tick/60.
	if t<7.:
		room.set_clock_hour(4.4+t*2.96)
		shot(Vector3(.52,1.57,.05),Vector3(-2.30,1.59,.12),37.)
	elif t<12.:
		room.set_clock_hour(14.5+1.62*(t-7.))
		shot(Vector3(1.75,1.23,1.19),Vector3(-.84,1.38,-1.03),73.)
	elif t<14.1:
		shot(Vector3(.51,1.12,1.15),Vector3(0.,2.63,.08),61.)
	elif t<16.75:
		shot(Vector3(.29,1.23,-2.10),Room.Comfort.PANEL,25.)
		if tick==895 or tick==935:
			room.click_object(room.eye.unproject_position(room.comfort.lamp_key.global_position))
		if tick==996:
			room.click_object(room.eye.unproject_position(room.comfort.air_key.global_position))
	else:
		shot(Vector3(.47,1.76,-1.11),Room.Comfort.UNIT,27.)
		if tick==1164:
			room.click_object(room.eye.unproject_position(Room.Comfort.UNIT))
	room.comfort.advance(1./60.)
	tick += 1
