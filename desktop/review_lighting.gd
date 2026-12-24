extends SceneTree
## A repeatable offline review without changing the Windows clock.
const Room = preload("res://bedroom.gd")
var room: Room
var shots: int = 0

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.controls.hide()
	await physics_frame
	await physics_frame
	for hour: float in [6.25,12.5,18.1,23.75,.25]:
		room.set_clock_hour(hour)
		await shot(Vector3(.53,1.54,.12),Vector3(-2.3,1.60,.12),39.)
	for hour: float in [12.5,18.1,22.5]:
		room.set_clock_hour(hour)
		if hour>17. and not room.comfort.running:
			room.comfort.toggle_air()
		for i: int in 150:
			room.comfort.advance(1./60.)
		await shot(Vector3(1.75,1.23,1.19),Vector3(-.84,1.38,-1.03),73.)
		await shot(Vector3(.51,1.12,1.15),Vector3(0.,2.63,.08),61.)
		await shot(Vector3(-.18,1.49,-1.06),Vector3(1.05,2.40,-2.49),25.)
		await shot(Vector3(.35,1.19,-2.04),Vector3(.035,1.06,-2.58),23.)
	room.roof_lights_mode = 2
	room.apply_clock_lighting()
	await shot(Vector3(1.75,1.23,1.19),Vector3(-.84,1.38,-1.03),73.)
	room.roof_lights_mode = 1
	room.apply_clock_lighting()
	await shot(Vector3(.12,1.70,.57),Vector3(0.,2.56,.08),37.)
	quit()

func shot(at: Vector3, aim: Vector3, fov: float) -> void:
	room.eye.position = at
	room.eye.look_at(aim)
	room.eye.fov = fov
	await RenderingServer.frame_post_draw
	var file: String = ProjectSettings.globalize_path("res://../.local/light%02d.png"%shots)
	var result: Error = root.get_texture().get_image().save_png(file)
	assert(result==OK)
	shots += 1
