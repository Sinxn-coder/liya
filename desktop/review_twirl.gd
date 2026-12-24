extends SceneTree
## Use the actual wardrobe buttons to compare skirt motion and settling.
const Room = preload("res://bedroom.gd")
const ORDER: Array[String] = ["KnitDress","Sundress","LilacDress","SwimDress","StrawberryDress","StarryDress"]
const DURATION: float = 5.
var room: Room
var time: float = 0.
var last: int = -1
var started: bool = false

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(record)

func record() -> void:
	if not room.is_node_ready():
		return
	if last<0:
		room.set_physics_process(false)
		room.show_furniture("wardrobe")
		if not room.wardrobe.active:
			quit(1)
			return
	var index: int = floori((time+.0001)/DURATION)
	if index>=ORDER.size():
		quit()
		return
	if index!=last:
		last = index
		started = false
		room.controls.buttons["wear_"+ORDER[index]].pressed.emit()
		room.wardrobe.end_change(true)
		room.refresh_controls()
		room.eye.fov = 66.
		room.update_view()
		print("Selected ",ORDER[index])
	if not started and time-index*DURATION>.38:
		room.controls.buttons["twirl"].pressed.emit()
		started = true
	var dt: float = 1./Engine.physics_ticks_per_second
	room.wardrobe.advance(dt)
	time += dt
