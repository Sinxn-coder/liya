extends SceneTree
## Record pulls on the physical chain. Uses the same physics ticks as Walk.
const Room = preload("res://bedroom.gd")
var room: Room
var tick: int = 0

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(sample)

func sample() -> void:
	if not room.is_node_ready():
		return
	if tick==0:
		room.set_clock_hour(15.5)
		room.wardrobe.wear("Original")
		room.viewer.position = Vector3(.4,0.,1.45)
		room.yaw = 1.07
		room.pitch = -.209
		room.eye.fov = 70.
		room.update_view()
	if tick==33:
		room.click_object(room.eye.unproject_position(Room.Comfort.Cord.CENTER))
	if tick==492:
		room.click_object(room.eye.unproject_position(Room.Comfort.Cord.CENTER))
	if tick==802:
		room.pull_side_chain(Room.Comfort.Cord.CENTER+Vector3.BACK*.04,.39)
	if tick%30==0 and room.wardrobe.draw.at_window:
		var draw: Room.Wardrobe.Draw = room.wardrobe.draw
		print("Chain ",tick," gap mm ",draw.grip_error*1000.," coverage ",draw.drawn," pos ",room.wardrobe.position)
	tick += 1
