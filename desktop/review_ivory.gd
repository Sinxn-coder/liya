extends SceneTree
## Capture a complete twirl and a second pass from the side.
const Room = preload("res://bedroom.gd")
var room: Room
var time: float = 0.
var stage: int = 0
var sample: int = 0

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(record)

func record() -> void:
	if not room.is_node_ready():
		return
	if stage==0:
		room.set_physics_process(false)
		room.show_furniture("wardrobe")
		room.command("wear_WeddingDress")
		room.wardrobe.end_change(true)
		room.refresh_controls()
		if not room.wardrobe.active:
			quit(1)
			return
		stage = 1
	var dt: float = 1./Engine.physics_ticks_per_second
	if (stage==1 and time>.82) or (stage==2 and time>6.72):
		room.controls.buttons["twirl"].pressed.emit()
		stage += 1
	var w: Room.Wardrobe = room.wardrobe
	w.advance(dt)
	room.controls.visible = time<.73
	var side: float = smoothstep(5.13,6.66,time)-smoothstep(10.55,11.83,time)
	var focus: Vector3 = w.global_position+Vector3.UP*(.881-.091*side)
	room.eye.position = Vector3(2.56,1.053,-.34).lerp(Vector3(2.79,1.49,-1.61),side)
	room.eye.look_at(focus)
	room.eye.fov = 66.+12.*side
	if sample<=time*4.:
		print("Turn ",sample," angle ",roundi(rad_to_deg(w.yaw-w.FRONT))," flare mm ",roundi(1000.*w.gown.peak)," lag ",snappedf(w.gown.lag[-1],.01))
		sample += 1
	time += dt
	if time>=12.:
		quit()
