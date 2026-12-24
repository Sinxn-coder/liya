extends "res://check_room_walk.gd"
## Test the fitted shelf geometry and actual wardrobe controls.
func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.set_clock_hour(15.5)
	await physics_frame
	room.command("wardrobe")
	var outfit: String = room.wardrobe.choice
	room.eye.fov = 57.
	room.controls.buttons["shoes"].pressed.emit()
	check(room.shoes_open and room.controls.buttons["shoes"].text=="Back","Shelf view unavailable")
	var occupied: Array[AABB] = []
	var tiers: Vector2i
	for mesh: MeshInstance3D in room.dressing.shoe_display.find_children("*","MeshInstance3D",true,false):
		var bounds: AABB = mesh.global_transform*mesh.get_aabb()
		var tier: int = int(bounds.position.y>.4)
		tiers[tier] += 1
		var shelf: float = .4365 if tier else .165
		check(absf(bounds.position.y-shelf)<.0005 and bounds.end.y<shelf+.225,"Shelf contact "+mesh.name)
		check(bounds.position.x>2.595 and bounds.end.x<3.525 and bounds.position.z> -2.56 and bounds.end.z< -2.036,"Outside shelf "+mesh.name)
		for other: AABB in occupied:
			check(not bounds.intersects(other),"Overlapping shoes "+mesh.name)
		occupied.append(bounds)
	check(tiers==Vector2i(6,6),"Missing pairs")
	if "--capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../.local/shoe-ui.png")
		room.controls.hide()
		room.eye.position = Vector3(3.06,.619,-1.27)
		room.eye.look_at(Vector3(3.06,.393,-2.168))
		room.eye.fov = 37.
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../.local/shoe-view.png")
		room.controls.show()
	key(KEY_ESCAPE)
	check(not room.shoes_open and is_equal_approx(room.eye.fov,57.),"Mirror not restored")
	room.command("shoes")
	room.command("makeup")
	check(not room.shoes_open and room.makeup_open,"Makeup shelf switch")
	room.command("shoes")
	room.command("rack")
	check(not room.shoes_open and room.rack_open,"Rack switch")
	room.command("rack")
	room.eye.position = Vector3(3.05,.74,-1.10)
	room.eye.look_at(Vector3(3.05,.29,-2.17))
	room.click_object(room.eye.unproject_position(Vector3(3.05,.29,-2.17)))
	check(room.shoes_open and room.wardrobe.choice==outfit,"Shelf click failed or changed outfit")
	room.command("liya_walk")
	check(room.wardrobe.roam.active and not room.shoes_open,"Shelf remained active when walking")
	print("SHOE SHELVES passed ",not failed)
	quit(int(failed))
