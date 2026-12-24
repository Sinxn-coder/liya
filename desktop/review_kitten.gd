extends SceneTree
## Reproducible wardrobe review, including the actual panel command and camera.
const Room = preload("res://bedroom.gd")
var room: Room
var tick: int = 0
var target: String = "CatTee"

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(record)

func record() -> void:
	if not room.is_node_ready():
		return
	if tick==0:
		room.show_furniture("wardrobe")
		var start: String = "Original"
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--to="):
				target = arg.trim_prefix("--to=")
			if arg.begins_with("--from="):
				start = arg.trim_prefix("--from=")
			if arg.begins_with("--set="):
				room.wardrobe.wear(arg.trim_prefix("--set="))
		room.wardrobe.wear(start)
		room.refresh_controls()
	if tick==36:
		room.controls.buttons["wear_"+target].pressed.emit()
	if tick%30==0 and room.wardrobe.changing():
		var tee: Room.Wardrobe.TeeChange = room.wardrobe.tee
		print("Take ",tick," time ",snappedf(tee.time,.01)," max error mm ",snappedf(tee.grip_error*1000.,.01),
			" hand ",tee.joint(12)," pos ",room.wardrobe.position)
	if tick>36 and not room.wardrobe.changing() and room.wardrobe.choice==target and tick%60==0:
		print("Dressed in ",target," at ",tick)
	tick += 1
