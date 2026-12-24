extends SceneTree
## Run the same Space input with a light skirt, shorts, swimsuit and floor-length gown.
const Room = preload("res://bedroom.gd")
const LOOKS: Array[String] = ["Sundress","Original","Swimsuit","WeddingDress"]
var room: Room
var time: float = 0.
var last: int = -1
var jumped: bool = false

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
	var w: Room.Wardrobe = room.wardrobe
	var i: int = floori((time+.0001)/2.)
	if i>=LOOKS.size():
		quit()
		return
	if i!=last:
		room.command("wear_"+LOOKS[i])
		room.wardrobe.end_change(true)
		room.refresh_controls()
		var angle: float = Room.Wardrobe.FRONT+[0.,1.32,.33,-.68][i]
		w.headings.fill(angle)
		w.rotation.y = angle
		w.yaw = angle
		w.turning = angle
		last = i
		jumped = false
	if not jumped and time-i*2.>=.36:
		var key: InputEventKey = InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_SPACE
		room._unhandled_input(key)
		jumped = true
	var dt: float = 1./Engine.physics_ticks_per_second
	w.advance(dt)
	room.update_view()
	room.controls.visible = i==0
	time += dt
	if time>=8.:
		quit()
