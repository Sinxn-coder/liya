extends "res://check_room_walk.gd"
## Exercise the actual wardrobe controls and both halves of a pair change.
const Shorts = Room.Wardrobe.TeeChange.Shorts

func tick(count: int) -> void:
	for i: int in count:
		if film:
			await physics_frame
		room._physics_process(STEP)

func choose(index: int) -> void:
	room.controls.buttons["shorts_"+str(index)].pressed.emit()

func verify(index: int, top: String) -> void:
	var w: Room.Wardrobe = room.wardrobe
	var pair: Shorts = w.tee.bottoms
	check(not w.changing() and w.choice==top,"Wrong top or unfinished exchange")
	check(not pair.active and not pair.swapping and not pair.pending,"Unfinished shorts motion")
	check(pair.selected==index and pair.fitted.get_shader_parameter("design")==index,"Wrong print")
	var pants: bool = index>=Shorts.FIRST_PANTS and w.with_shorts(top)
	check(pair.panels.visible==pants,"Wrong pants visibility")
	var cover: Vector2 = w.actor.body_skin.get_shader_parameter("pants_cover")
	check((cover.y>cover.x)==pants,"Stale leg coverage")
	if pants:
		check(pair.panels.mesh==pair.cuts[index-Shorts.FIRST_PANTS] and pair.panels.material_override==pair.fitted,"Wrong cut")
	check(not pair.base or not pair.base.visible,"Base layer left on")
	for shoe: MeshInstance3D in w.footwear.on_rug:
		check(not shoe.visible,"Footwear left behind after change")
	for side: int in 2:
		var worn: MeshInstance3D = w.actor.shoes.worn[side]
		check(not worn.mesh or worn.visible,"Footwear missing after change")
	for i: int in pair.slots.size():
		check(pair.slots[i].visible==(i!=index),"Duplicate or missing shelf pair")
		check(pair.slots[i].position.is_equal_approx(Shorts.slot(i)),"Folded pair left away from shelf")
	check(pair.cloth.visible!=w.with_shorts(top),"Wrong folded shorts visibility")
	check(w.shorts_mesh.get_surface_override_material(w.shorts_surface)==(pair.fitted if w.with_shorts(top) else w.hidden_shorts),"Wrong garment visibility")

func exchange(index: int) -> void:
	var w: Room.Wardrobe = room.wardrobe
	var pair: Shorts = w.tee.bottoms
	var old: int = pair.selected
	var top: String = w.choice
	var set_index: int = w.satin_index
	room.command("shorts_shelf")
	await tick(78 if film else 1)
	for i: int in Shorts.TITLES.size():
		var pt: Vector2 = room.eye.unproject_position(Shorts.slot(i))
		check(pair.pick(room.eye,pt)==i,"Wrong shelf hit")
	room.click_object(room.eye.unproject_position(Shorts.slot(index)))
	check(w.changing() and pair.swapping,"Missing swap")
	var lifts: int = 0
	var delta: float = 0.
	var before: Dictionary[int,Quaternion] = {}
	var miss_time: float = 0.
	var miss: float = 0.
	var covered: int = 0
	var milestones: Array[String] = []
	var grounded: Dictionary[int,Transform3D] = {}
	var knee_to_arm: float = INF
	var knee_to_spine: float = INF
	for i: int in 2000:
		if not w.changing():
			break
		await tick(1)
		check(w.choice==top and w.garment.visible==(top!="Original"),"Top changed")
		check(room.eye.global_transform.is_finite(),"Invalid camera")
		for slot: int in [10,11,12,17,18,19]:
			var rot: Quaternion = w.actor.rig.get_bone_pose_rotation(w.actor.motion.bones[slot])
			if before.has(slot):
				delta = maxf(delta,rot.angle_to(before[slot]))
			before[slot] = rot
		if not pair.active:
			continue
		var spare: MeshInstance3D = pair.slots[old if pair.putting_on else index]
		var folded: Transform3D = spare.material_override.get_shader_parameter("packet")
		check(spare.global_position.distance_to(folded.origin)<.001,"Visibility bounds left behind")
		if pair.clock>2.8 and pair.clock<4.1:
			var carry: String = "return" if pair.putting_on else "fetch"
			if not milestones.has(carry):
				milestones.append(carry)
			var mid: Vector3 = (w.tee.pads[0]+w.tee.pads[1])*.5
			check(folded.origin.distance_to(w.tee.to_global(mid+Vector3(0.,-.015,-.078)))<.002,"Hands lost the folded pair")
		if pair.time>1.9:
			var hip: Vector3 = w.tee.to_global(w.tee.joint(0))
			check(pair.seated>.999 and absf(hip.y-Shorts.SEAT.y-.105)<.004 and absf(hip.z-Shorts.SEAT.z+.113)<.004,"Moved off the ottoman")
			var parked: Vector3 = Shorts.SEAT+Vector3(-.218 if pair.putting_on else .218,.028,-.064)
			check(folded.origin.distance_to(parked)<.002,"Spare pair drifted on the ottoman")
			if pair.time<4.6:
				check(pair.pinch(0)>.99 and pair.pinch(1)>.99,"Released the waistband early")
		if pair.clock>Shorts.TURN-.1:
			var active: Transform3D = pair.fabric.get_shader_parameter("packet")
			check(absf(active.origin.x+folded.origin.x-2.*Shorts.SEAT.x)<.002 and active.origin.distance_to(folded.origin)>.42,"Pairs overlap at handoff")
			if not milestones.has("handoff"):
				milestones.append("handoff")
		if pair.pad_error>miss:
			miss = pair.pad_error
			miss_time = pair.time*(-1. if pair.putting_on else 1.)
		var active_index: int = index if pair.putting_on else old
		var old_pants: bool = active_index>=Shorts.FIRST_PANTS
		check(pair.cloth.visible and pair.cloth.mesh.surface_get_material(0)==pair.fabric,"Missing waistband during change")
		check(pair.base.visible and pair.base.mesh.get_surface_count()>=3,"Missing base layer")
		check(pair.panels.visible==old_pants,"Pants panel disappeared during change")
		check(pair.bundle.visible==(pair.time>5.29),"Fold appeared at the wrong time")
		check(not room.dressing.rail[Room.DressingRoom.SET_IDS[set_index]].visible,"Duplicate cabinet set")
		for j: int in pair.base.mesh.get_surface_count():
			var mat: ShaderMaterial = pair.base.mesh.surface_get_material(j) as ShaderMaterial
			if mat.get_shader_parameter("finish")!=35:
				check(mat.get_shader_parameter("satin_print")==set_index,"Wrong cabinet print")
				var edge: Vector2 = mat.get_shader_parameter("shorts_edge")
				if pair.time<.9:
					check(minf(edge.x,edge.y)>.914,"Early reveal through cotton")
					covered |= 2 if pair.putting_on else 1
				elif pair.time>=1.75:
					check(edge.is_zero_approx(),"Covered layer after cuffs cleared")
				elif pair.time<1.28:
					var pull: Vector2 = pair.fabric.get_shader_parameter("waist_drop")
					check((edge+pull).is_equal_approx(Vector2.ONE*.979),"Elastic mismatch")
		check(pair.fabric.get_shader_parameter("design")==(index if pair.putting_on else old),"Incorrect held pair")
		var long_cut: bool = (index if pair.putting_on else old)>=Shorts.FIRST_PANTS
		check(pair.panels.visible==long_cut and (not long_cut or pair.panels.material_override==pair.fabric),"Wrong moving cuffs")
		check(pair.slots[old].visible==pair.putting_on and pair.slots[index].visible!=pair.putting_on,"Incorrect folded pair")
		for side: int in 2:
			if w.actor.shoes.worn[side].mesh and pair.time>.01:
				check(not w.actor.shoes.worn[side].visible,"Threading cuffs with shoes on")
				if side<w.footwear.on_rug.size():
					var slipper: MeshInstance3D = w.footwear.on_rug[side]
					check(slipper.visible,"Missing slipper on rug")
					if not grounded.has(side):
						grounded[side] = slipper.global_transform
					check(grounded[side].is_equal_approx(slipper.global_transform),"Slipper slid while changing")
			if pair.lift(side)>.95:
				check(pair.lift(1-side)==0.,"Both feet off the floor")
				var step_name: String = ("on" if pair.putting_on else "off")+str(side)
				if not milestones.has(step_name):
					milestones.append(step_name)
				lifts |= 1 << (side+2*int(pair.putting_on))
			if pair.lift(side)>.05:
				var knee: Vector3 = w.tee.joint(7+side*7)
				var elbow: Vector3 = w.tee.joint(11+side*7)
				for slot: int in [10,12]:
					var bone: Vector3 = w.tee.joint(slot+side*7)
					knee_to_arm = minf(knee_to_arm,knee.distance_to(Geometry3D.get_closest_point_to_segment(knee,elbow,bone)))
				var spine: Vector3 = Geometry3D.get_closest_point_to_segment(knee,w.tee.joint(1),w.tee.joint(3))
				knee_to_spine = minf(knee_to_spine,knee.distance_to(spine))
	print("Closest knee to arm / spine in mm ",knee_to_arm*1000.," / ",knee_to_spine*1000.)
	check(knee_to_arm>.127 and knee_to_spine>.188,"Knee crowded arm or torso")
	print("Exchange ",top," to ",Shorts.TITLES[index]," peak grip error mm ",miss*1000.," at ",miss_time," peak arm degrees ",rad_to_deg(delta))
	check(delta<.31,"Abrupt arm motion")
	check(pair.pad_error<.005,"Grip missed by "+str(pair.pad_error))
	check(lifts==15,"Missed a step into or out of the cuffs")
	check(milestones==["fetch","off0","off1","handoff","on1","on0","return"],"Wrong change order")
	check(covered==3,"Missing coverage check at either end")
	verify(index,top)

func run() -> void:
	root.gui_disable_input = true
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_process_input(false)
	room.set_process_unhandled_input(false)
	room.set_physics_process(false)
	room.set_clock_hour(14.)
	await physics_frame
	room.command("wardrobe")
	var w: Room.Wardrobe = room.wardrobe
	w.wear("Original")
	room.refresh_controls()
	room.controls.buttons["shorts"].pressed.emit()
	check(room.shorts_open and room.controls.shorts.visible,"Shorts panel missing")
	var inner: ArrayMesh = w.tailor("RoseSet")
	for i: int in inner.get_surface_count():
		var data: Array = inner.surface_get_arrays(i)
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		check(uv.size()==points.size(),"Missing coverage coordinates")
		for j: int in uv.size():
			check(uv[j].distance_to(Vector2(points[j].x,points[j].y))<.0001,"Drifting seam coordinates")
	var arrays: Array = w.shorts_mesh.mesh.surface_get_arrays(w.shorts_surface)
	var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	check(coords.size()==arrays[Mesh.ARRAY_VERTEX].size(),"Missing fabric coordinates")
	var bounds: Rect2 = Rect2(coords[0],Vector2.ZERO)
	for pos: Vector2 in coords:
		bounds = bounds.expand(pos)
	print("Cotton bounds ",bounds)
	await tick(60 if film else 1)
	var first: int = Shorts.FIRST_PANTS if film else 1
	await exchange(first)
	choose(first)
	check(not w.changing(),"Repeated selection started a change")
	for index: int in [7,8,1,2,3,4,5,0]:
		await tick(78 if film else 1)
		choose(index)
		key(KEY_ENTER)
		verify(index,"Original")
	if film:
		await tick(60)
	else:
		await exchange(6)
		await exchange(7)
		await exchange(8)
		await exchange(0)
		for frames: int in [1,251,699,932,1510]:
			choose(3)
			await tick(frames)
			key(KEY_ESCAPE)
			verify(0,"Original")
		w.wear("Satin4")
		w.wear("Hoodie")
		w.footwear.equip(w.actor,room.dressing,1)
		await exchange(5)
		for side: int in 2:
			check(w.footwear.on_rug[side].mesh==w.footwear.loose[2+side],"Wrong shoes on rug")
		w.footwear.equip(w.actor,room.dressing,-1)
		w.wear("CatTee")
		await exchange(2)
		w.wear("SailorTop")
		await exchange(3)
		w.wear("Sundress")
		choose(3)
		key(KEY_ESCAPE)
		verify(3,"Sundress")
		choose(4)
		for i: int in 2400:
			if not w.changing():
				break
			await tick(1)
		verify(4,"Original")
		key(KEY_ESCAPE)
		check(not room.shorts_open and room.controls.outfits.visible,"Outfits did not return")
	print("SHORTS passed ",not failed)
	quit(int(failed))
