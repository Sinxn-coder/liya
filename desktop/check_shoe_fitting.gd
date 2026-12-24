extends "res://check_walk_motion.gd"
## Fit by clicking the actual shelf meshes, then sample the fitted rubber
## against the rug, sill and floor in the same walk controller as the game.
func inspect_pair(index: int) -> void:
	var w: Room.Wardrobe = room.wardrobe
	var rig: Skeleton3D = w.actor.rig
	for i: int in Room.DressingRoom.PAIRS.size():
		for side: int in 2:
			check(room.dressing.shoe_on_shelf(i,side).visible==(index!=i),"Shelf duplicate")
	for side: int in 2:
		var shoe: MeshInstance3D = w.actor.shoes.worn[side]
		var foot: int = w.actor.motion.bones[8+7*side]
		check(shoe.visible and shoe.skin.get_bind_bone(0)==foot,"Shoe bound to wrong side")
		var name_on_rig: String = "J_Bip_L_Foot" if side==0 else "J_Bip_R_Foot"
		check(rig.get_bone_name(foot)==name_on_rig,"Wrong ankle for "+name_on_rig)
		check(shoe.mesh==w.footwear.worn[index*2+side],"Old footwear still equipped")
		var inv: Transform3D = rig.get_bone_global_rest(foot).affine_inverse()
		var data: Array = shoe.mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var outward: float = -1. if side==0 else 1.
		var tip: Vector3 = Vector3.ZERO
		var buckle: float = -INF
		soles[side].clear()
		for j: int in pts.size():
			var p: Vector3 = pts[j]
			var local: Vector3 = inv*p
			if local.z<tip.z:
				tip = local
			if index==0 and uv[j].x>.5:
				buckle = maxf(buckle,outward*local.x)
			if p.y<.007-w.actor.legs.sole_thickness:
				check(weights[j*4]>.999,"Heel or toe pulled by shin")
				soles[side].append(local)
		# A reversed mesh can pass every binding and floor contact check.
		check(tip.z<-.16 and tip.x*outward<-.006,"Big toe faces out on "+name_on_rig)
		if index==0:
			check(buckle>.037,"Mary Jane buckle faces inward on "+name_on_rig)
		check(soles[side].size()>200,"Missing tread samples")
		var ground: float = INF
		var pose_world: Transform3D = rig.global_transform*rig.get_bone_global_pose(foot)
		for point: Vector3 in soles[side]:
			ground = minf(ground,(pose_world*point).y)
		check(absf(ground-.015)<.0006,"Shoe missed rug at rest %f"%ground)

func capture(index: int) -> void:
	var w: Room.Wardrobe = room.wardrobe
	for angle: int in 4:
		room.shoe_orbit.x = w.yaw+[-.57,1.46,2.79,0.][angle]
		room.shoe_orbit.y = 1.06 if angle==3 else .35
		room.update_view()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../.local/fit-%d-%d.png"%[angle,index])

func reading(index: int) -> void:
	var w: Room.Wardrobe = room.wardrobe
	room.command("sofa")
	room.command("read_sofa")
	var action: Room.Wardrobe.Lounge.Reading = w.lounge.reading
	for tick: int in 2100:
		await physics_frame
		room._physics_process(STEP)
		if action.clock>=action.END:
			break
	check(action.clock>=action.END and action.worn.size()==2,"Missing parked shoes at %f / %f"%[w.lounge.time,action.clock])
	if action.worn.size()!=2:
		return
	for side: int in 2:
		check(action.slippers[side].mesh==w.footwear.loose[index*2+side],"Wrong pair beside sofa")
		check(action.slippers[side].visible and not w.actor.shoes.worn[side].visible,"Pair duplicated on sofa")
	await return_to_mirror()
	check(w.actor.shoes.worn[0].visible and action.worn.is_empty(),"Pair did not return from sofa")

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.set_clock_hour(15.5)
	await physics_frame
	room.command("wardrobe")
	var w: Room.Wardrobe = room.wardrobe
	w.wear("Original")
	room.command("shoes")
	var render: bool = "--capture" in OS.get_cmdline_user_args()
	for index: int in Room.DressingRoom.PAIRS.size():
		var part: MeshInstance3D = room.dressing.shoe_on_shelf(index,index%2)
		var pos: Vector3 = part.to_global(part.get_aabb().get_center())
		room.click_object(room.eye.unproject_position(pos))
		check(room.shoe_preview and w.footwear.selected==index,"Cannot select pair %d"%index)
		if failed:
			quit(1)
			return
		for tick: int in 5:
			w.advance(STEP)
		inspect_pair(index)
		if render:
			await capture(index)
		room.controls.buttons["shoe_shelves"].pressed.emit()
		check(room.shoes_open and not room.shoe_preview,"Cannot return to shelves")
		if not render:
			w.wear("Sundress")
			await forward_stride(1.)
			print("Pair ",index," slip mm ",slip*1000.," below mm ",below*1000.," above mm ",above*1000.)
			# The shelf is selectable only once the return walk finishes.
			await return_to_mirror()
			w.wear("Original")
			room.command("shoes")
	if not render:
		for index: int in [2,4]:
			room.controls.buttons["shoe_"+str(index)].pressed.emit()
			key(KEY_ESCAPE)
			key(KEY_SPACE)
			for tick: int in 140:
				w.advance(STEP)
			check(not w.jump.active() and not w.jump.pending,"Jump stuck")
			inspect_pair(index)
			await reading(index)
			room.command("shoes")
	room.controls.buttons["shoe_-1"].pressed.emit()
	check(w.footwear.selected== -1 and is_equal_approx(w.actor.legs.sole_thickness,w.footwear.thickness),"Original thickness lost")
	for side: int in 2:
		check(w.actor.shoes.worn[side].mesh==w.footwear.original[side],"Original sandals lost")
	print("SHOE FITTING passed ",not failed)
	quit(int(failed))
