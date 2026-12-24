extends SceneTree

const Room = preload("res://bedroom.gd")
var house: Room
var failed: bool = false

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func cast(start: Vector3, end: Vector3) -> Dictionary:
	# Use the walker's mask. The linen's picking surfaces are on a different layer.
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start,end,house.viewer.collision_mask)
	query.exclude = [house.viewer.get_rid()]
	return house.get_world_3d().direct_space_state.intersect_ray(query)

func advance(frames: int) -> void:
	for i: int in frames:
		house.advance_door(1./60.)

func check_pocket_door() -> void:
	var start: Vector3 = Vector3(1.37,1.1,-1.30)
	var end: Vector3 = Vector3(2.48,1.1,-1.30)
	house.viewer.position = Vector3(.14,0.,.19)
	house.yaw = -.96
	house.pitch = -.156
	house.update_view()
	verify(cast(start,end).get("collider")==house.pocket,"Slider missing from closed doorway")
	verify(absf(house.pocket_shape.size.z-.824)<.001,"Incorrect pocket leaf width")
	var pull: Vector3 = Vector3(2.37,.99,-.954)
	house.click_object(house.eye.unproject_position(pull))
	advance(35)
	var progress: float = house.pocket_closed.z-house.pocket.position.z
	verify(absf(progress-.345)<.01 and is_zero_approx(house.angle),"Pocket door failed to slide independently")
	advance(45)
	await physics_frame
	await physics_frame
	verify(house.pocket_progress==1. and cast(start,end).is_empty(),"Side opening blocked")
	verify(cast(start+Vector3.BACK*.38,end+Vector3.BACK*.38).is_empty(),"Wider opening still collides")
	verify(not cast(start+Vector3.BACK*.41,end+Vector3.BACK*.41).is_empty(),"Missing jamb")
	verify(cast(start,end+Vector3.RIGHT*1.5).is_empty(),"Old threshold still blocks dressing room")
	verify(cast(start+Vector3.UP,end+Vector3.UP).get("collider")==house.get_node("ShellCollision"),"Missing lintel")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	house._unhandled_input(key)
	verify(not house.pocket_open and not house.opening,"E missed the open pocket door")
	house.viewer.position = Vector3(2.26,0.,-1.265)
	advance(100)
	verify(house.pocket_progress>0. and house.pocket_progress<1.,"Slider closed through the viewer")
	house.viewer.position = house.START
	advance(100)
	await physics_frame
	await physics_frame
	verify(house.pocket.position.is_equal_approx(house.pocket_closed) and
		cast(start,end).get("collider")==house.pocket,"Slider failed to close after obstruction cleared")
	house._unhandled_input(key)
	advance(85)
	await physics_frame
	await physics_frame
	house.click_object(house.eye.unproject_position(end))
	advance(85)
	verify(not house.pocket_open and house.pocket_progress==0. and not house.opening,"Clicking the opening failed to close the slider")
	house.reset_view()

func check_dressing_room() -> void:
	var viewer: CharacterBody3D = house.viewer
	var entry: Vector3 = Vector3(1.32,0.,-1.245)
	var walk: Vector3 = Vector3.RIGHT*2.80
	viewer.position = entry
	house.yaw = -PI*.5
	house.pitch = -.13
	house.update_view()
	await physics_frame
	await physics_frame
	verify(viewer.test_move(viewer.transform,walk),"Can walk through closed slider")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	house._unhandled_input(key)
	advance(85)
	await physics_frame
	await physics_frame
	verify(house.pocket_open and not house.opening,"Could not open slider from bedroom")
	verify(viewer.move_and_collide(walk)==null and viewer.position.distance_to(entry+walk)<.002,
		"Walking capsule caught on sill or furniture on entry")
	var center: Vector3 = viewer.position+Vector3.UP
	for dir: Vector3 in [Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT]:
		verify(cast(center,center+3.*dir).get("collider")==house.dressing,"Missing dressing collision "+str(dir))
	verify(viewer.test_move(viewer.transform,Vector3(.53,0.,1.15)),"Ottoman collision missing")
	verify(house.dressing.makeup_display!=null and house.dressing.makeup_display.get_child_count()==7,
		"Wardrobe makeup sets missing")
	house.yaw = PI*.5
	house.update_view()
	house.click_object(house.eye.unproject_position(house.pocket_closed))
	advance(85)
	await physics_frame
	await physics_frame
	verify(not house.pocket_open and viewer.test_move(viewer.transform,-walk),"Could not close slider from inside")
	house._unhandled_input(key)
	advance(85)
	await physics_frame
	await physics_frame
	verify(house.pocket_open and viewer.move_and_collide(-walk)==null and viewer.position.distance_to(entry)<.002,
		"Could not exit dressing room")
	house.pocket_open = false
	advance(85)
	house.reset_view()

func check_clock_and_roof_lights() -> void:
	verify(absf(house.clock_hour-house.system_hour())<.05 or absf(house.clock_hour-house.system_hour())>23.95,
		"Clock did not sync to local laptop time on startup")
	house.set_clock_hour(12.5)
	verify(float(house.materials["View"].get_shader_parameter("sky_day"))>.95,"Midday sky_day low")
	verify(float(house.materials["Floor"].get_shader_parameter("roof_lamp"))<.40,"Midday auto roof_lamp too high")
	house.set_clock_hour(18.1)
	verify(float(house.materials["View"].get_shader_parameter("sunset_mix"))>.9,"Sunset mix missed at 18:06")
	house.set_clock_hour(22.5)
	verify(float(house.materials["View"].get_shader_parameter("sky_day"))<.05,"Night sky_day did not drop")
	for window: ShaderMaterial in [house.extension.hall_view,house.extension.living_view]:
		for uniform_name: String in ["sky_day","sunset_mix","solar","lunar","moonlight"]:
			verify(window.get_shader_parameter(uniform_name)==house.materials["View"].get_shader_parameter(uniform_name),
				"Ground floor window lost clock sync for "+uniform_name)
	verify(float(house.materials["Floor"].get_shader_parameter("roof_lamp"))>.95,"Night auto roof_lamp did not turn on")
	verify(float(house.bed.surfaces["Duvet"][0].get_shader_parameter("sky_day"))<.05,"Bed missed night clock update")
	verify(float(house.materials["Voile"].get_shader_parameter("roof_lamp"))>.95,"Curtains missed roof_lamp update")
	house.toggle_roof_lights()
	verify(house.roof_lights_mode==1 and is_equal_approx(house.roof_lamp_level,1.),"Roof light manual ON failed")
	house.toggle_roof_lights()
	verify(house.roof_lights_mode==2 and is_zero_approx(house.roof_lamp_level),"Roof light manual OFF failed")
	house.toggle_roof_lights()
	verify(house.roof_lights_mode==0 and house.roof_lamp_level>.95,"Roof light Auto restore failed")
	house.clear_clock_override()

func check_rug() -> void:
	var rug: Room.Rug = house.carpet
	verify(rug.get_active_material(0)==house.materials["Floor"],"Rug lost foot or daylight shadows")
	for key: String in ["kitten","rug_wool","rug_loops"]:
		verify(house.materials["Floor"].get_shader_parameter(key) is Texture2D,"Missing rug texture "+key)
	var middle: Vector3 = rug.global_position
	var floor_y: float = house.wardrobe.lounge.floor_height(middle)
	verify(absf(floor_y-.003-rug.get_aabb().end.y)<.0001,"Rug mesh and footsteps disagree")
	verify(Room.Rug.elevation(Room.START)==0. and Room.Rug.elevation(Room.SOFA_CENTER)==0.,"Rug reaches entry or sofa")
	var route: Transform3D = Transform3D(Basis.IDENTITY,middle+Vector3.FORWARD*.66)
	verify(not house.viewer.test_move(route,Vector3.BACK*1.4),"Rug blocks walking")
	for center: Vector3 in [Room.BUNNY,Room.STAR]:
		var hit: Dictionary = cast(center+Vector3.UP*.8,center)
		verify(hit.get("collider")==house.get_node("FloorPlushies"),"Missing plush collision")
	var toys: Array[Node] = house.get_node("FloorPlushies").find_children("*","MeshInstance3D",true,false)
	verify(toys.size()==2,"Missing bunny or star")
	for toy: MeshInstance3D in toys:
		verify(absf((toy.global_transform*toy.get_aabb()).position.y)<.0015,"Plush missed floor "+toy.name)
		verify(toy.get_surface_override_material(0) in house.daylight_materials,"Unlit plush")

func check_window() -> void:
	for key: String in ["View","Art"]:
		verify(house.materials[key].get_shader_parameter("picture") is Texture2D,"Missing "+key)
	var views: Dictionary[String,String] = {"MoonView":"hall_garden","GardenView":"living_coast"}
	for key: String in views:
		var frame: MeshInstance3D = house.extension.find_child(key,true,false) as MeshInstance3D
		verify(frame!=null,"Missing "+key)
		if frame==null:
			continue
		var view: ShaderMaterial = frame.get_surface_override_material(0) as ShaderMaterial
		var image: Texture2D = load("res://surfaces/"+views[key]+".png") as Texture2D
		verify(view!=null and image!=null and view.get_shader_parameter("picture")==image,"Wrong view on "+key)
	verify(house.materials["View"].get_shader_parameter("picture")==preload("res://surfaces/spring_view.png"),
		"Bedroom panorama changed")
	var pane: Vector2 = house.eye.unproject_position(Vector3(-2.30,1.51,.48))
	var curtain: Vector2 = house.eye.unproject_position(Vector3(-2.161,1.51,1.24))
	house.click_object(pane)
	house.advance_window(.62)
	verify(house.window_open and absf(house.sash.position.z+.503)<.001,"Sash did not slide")
	house.advance_window(1.)
	var cloth: MeshInstance3D = house.curtains
	verify(house.half_fold>=0 and house.full_fold>=0,"Missing curtain shapes")
	for key: String in ["textile","weave","roughness_map","embroidery"]:
		verify(house.materials["Voile"].get_shader_parameter(key) is Texture2D,"Missing curtain "+key)
	house.click_object(curtain)
	house.advance_window(.815)
	verify(is_equal_approx(cloth.get_blend_shape_value(house.half_fold),1.),"Missing halfway folds")
	verify(house.hem_lag>0.,"Hem did not trail the rings")
	house.advance_window(2.)
	verify(is_equal_approx(cloth.get_blend_shape_value(house.full_fold),1.),"Curtains did not meet")
	verify(house.curtains_closed and house.gathering==1.,"Curtain missed")
	verify(house.materials["Floor"].get_shader_parameter("drawn")==1.,"Curtain did not shade floor")
	verify(house.sofa.seat[0].get_shader_parameter("drawn")==1.,"Curtain did not shade sofa")
	verify(house.bed.surfaces["Duvet"][0].get_shader_parameter("drawn")==1.,"Curtain did not shade bed")
	house.click_object(pane)
	house.advance_window(2.)
	verify(house.window_open and house.gathering==0.,"Click passed through curtain")
	verify(is_zero_approx(cloth.get_blend_shape_value(house.half_fold)) and
		is_zero_approx(cloth.get_blend_shape_value(house.full_fold)),"Gathered pose did not return")
	house.click_object(pane)
	house.advance_window(2.)
	verify(not house.window_open and house.sash.position.is_zero_approx(),"Sash did not return")

func check_prints() -> void:
	var has_bunny: bool = false
	var has_sky: bool = false
	var has_cuff: bool = false
	for mat: ShaderMaterial in house.bed.surfaces["Pillow"]:
		if mat.get_shader_parameter("pillow_print")==true:
			has_bunny = mat.get_shader_parameter("bunny_art") is Texture2D
	for mat: ShaderMaterial in house.bed.surfaces["Duvet"]:
		if mat.get_shader_parameter("cuff")==true:
			has_cuff = mat.get_shader_parameter("bow_art") is Texture2D
		elif mat.get_shader_parameter("blanket")==true:
			has_sky = mat.get_shader_parameter("sky_art") is Texture2D
	verify(has_bunny and has_sky and has_cuff,"Missing pillow or blanket print")
	var has_ribbon: bool = false
	for mat: ShaderMaterial in house.sofa.backs:
		if mat.get_shader_parameter("cushion")==true:
			has_ribbon = mat.get_shader_parameter("bow_art") is Texture2D
	verify(has_ribbon,"Missing sofa cushion print")

func check_linen(part: String, point: Vector3) -> void:
	var target: Vector2 = house.eye.unproject_position(house.BED_CENTER+point)
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.position = target
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_RIGHT
	house._unhandled_input(mouse)
	verify(house.bed.held==part,"Right click missed "+part+" (hit "+house.bed.held+")")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(14.,-90.)
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	house._unhandled_input(motion)
	for i: int in 20:
		house.bed.settle(1./60.,house.dragging_fabric)
	if part=="Duvet":
		var delta: Vector3 = house.bed.blanket.offset_at(house.bed.grip)
		verify(delta.y>.055 and delta.y<=.62,"Duvet lift is outside range")
		for mat: ShaderMaterial in house.bed.surfaces[part]:
			verify(mat.get_shader_parameter("offsets")==house.bed.blanket.texture,"Duvet seam separated")
	else:
		verify(house.bed.pull.y>.055 and house.bed.pull.y<=.091,"Pillow lift is outside range")
		for mat: ShaderMaterial in house.bed.surfaces[part]:
			var offset: Vector3 = mat.get_shader_parameter("pull")
			verify(offset.is_equal_approx(house.bed.pull),part+" seam separated")
		motion.relative = Vector2(0.,130.)
		house._unhandled_input(motion)
		for i: int in 24:
			house.bed.settle(1./60.,house.dragging_fabric)
		verify(house.bed.pull.y<-.04 and house.bed.pull.y>=-.063,"Pillow compression")
	mouse.pressed = false
	house._unhandled_input(mouse)
	for i: int in 80:
		house.bed.settle(1./60.,house.dragging_fabric)
	verify(house.bed.held.is_empty() and house.bed.pull.is_zero_approx(),part+" did not settle")

func check_mobility() -> void:
	var rig: Room.RollingChair = house.corner.chair
	var home: Vector3 = rig.global_position
	var contact: Vector2 = house.eye.unproject_position(home+Vector3.UP*.46)
	screen_mouse(contact,true,MOUSE_BUTTON_RIGHT)
	verify(house.moving_chair,"Chair right drag missed")
	house.drag_chair(contact+Vector2(76.,34.))
	verify(house.chair_target.distance_to(home)>.08,"Chair drag has no floor target")
	screen_mouse(contact,false,MOUSE_BUTTON_RIGHT)
	verify(not house.moving_chair,"Chair drag not released")
	ui_click("chair")
	await process_frame
	await process_frame
	verify(house.mode=="chair","Chair controls did not open")
	house.adjust("tilt",1.)
	rig.advance(1.5)
	verify(rig.blocked and rig.tilt<rig.MAX_TILT and rig.tilt>0.,"Tilt failed to stop at desk")
	house.adjust("tilt",0.)
	rig.advance(1.5)
	verify(is_zero_approx(rig.tilt),"Could not raise chair after desk contact")
	rig.direction = Vector3.FORWARD
	rig.advance(.85)
	rig.direction = Vector3.ZERO
	rig.advance(.35)
	verify(rig.global_position.z<home.z-.71 and rig.velocity.is_zero_approx(),"Chair did not roll and stop")
	for i: int in 5:
		var wheel: MeshInstance3D = rig.wheels[i]
		var axle: Vector3 = wheel.global_position-rig.forks[i].global_position
		var surface_y: float = Room.Rug.elevation(wheel.global_position)
		verify(absf(wheel.global_position.y-rig.TYRE_RADIUS-surface_y)<.0001,"Caster missed floor or rug")
		verify(is_equal_approx(Vector2(axle.x,axle.z).length(),.019),"Caster trail changed")
		verify(absf(rig.spins[i])>15. and absf(axle.x)<.0005,"Caster did not steer and spin")
	var center: Vector3 = rig.global_position
	var pivot: Vector3 = rig.back.global_position
	house.controls.sliders["tilt"].value = .425
	rig.advance(.7)
	verify(absf(rad_to_deg(rig.tilt)-25.5)<.1 and pivot.is_equal_approx(rig.back.global_position),"Intermediate recline moved the hinge")
	house.controls.sliders["tilt"].value = 1.
	house.controls.sliders["lift"].value = 1.
	house.controls.sliders["arms"].value = 1.
	rig.advance(1.)
	verify(is_equal_approx(rig.tilt,rig.MAX_TILT),"Full recline failed")
	verify(is_equal_approx(rig.seat.position.y,.06) and is_equal_approx(rig.arms.position.y,.048),"Height adjustments failed")
	verify(rig.global_position.is_equal_approx(center),"Adjustment moved base")
	ui_click("ride")
	house.update_view()
	verify(house.riding and house.eye.position.distance_to(rig.back.global_position)<.8,"Chair seat camera")
	ui_click("ride")
	house.controls.sliders["tilt"].value = 0.
	rig.advance(1.5)
	house.controls.sliders["turn"].value = .627
	rig.advance(2.)
	verify(absf(angle_difference(rig.angle,.254*PI))<.01,"Free swivel failed at %f"%rig.angle)
	var before_turn: float = rig.angle
	rig.spin_input = 1.
	rig.advance(3.6)
	rig.spin_input = 0.
	verify(rig.angle-before_turn>TAU,"Continuous swivel stopped after a turn")
	ui_click("reset_chair")
	verify(rig.global_position.is_equal_approx(home) and rig.height==0. and rig.tilt==0.,"Chair reset")
	rig.direction = Vector3.BACK
	rig.advance(.8)
	verify(rig.blocked and rig.global_position.z<1.46,"Chair passed through desk")
	rig.reset_chair()
	rig.direction = Vector3.RIGHT
	rig.advance(2.)
	verify(rig.blocked and rig.global_position.x<=1.906,"Chair passed through wall")
	await physics_frame
	house.corner.targets[0] = true
	house.corner.advance(1.,house.viewer.global_position,house.RADIUS)
	verify(house.corner.travel[0]==0.,"Drawer opened through chair")
	house.corner.targets[0] = false
	rig.reset_chair()
	rig.direction = Vector3.FORWARD
	rig.advance(3.6)
	rig.direction = Vector3.ZERO
	rig.advance(.4)
	await physics_frame
	verify(house.obstructed(1.12),"Door failed to detect chair")
	rig.reset_chair()
	ui_click("walk")
	await physics_frame
	verify(house.mode=="walk","Walk did not resume after chair controls")

func check_computer() -> void:
	var pc: Room.Computer = house.computer
	var center: Vector3 = house.DESK_CENTER
	var chair_pose: Transform3D = house.corner.chair.global_transform
	house.eye.position = center+Vector3(-.19,1.275,-.49)
	house.eye.look_at(center+Vector3(-.134,1.062,.169))
	var middle: Vector3 = center+Vector3(-.134,1.062,.169)
	verify(house.pick(house.eye.unproject_position(middle)).get("collider")==house.corner.chair,"Clicked through chair")
	house.eye.position = center+Vector3(-.916,1.51,-.864)
	house.eye.look_at(middle)
	house.click_object(house.eye.unproject_position(middle))
	verify(house.mode=="desk","Monitor picking missed")
	await process_frame
	verify(pc.keys.size()==68 and pc.fans.size()==3,"Missing hardware")
	verify(pc.display.size==Vector2i(1680,720) and not pc.screen.clock.is_empty(),"Desktop failed to start")
	for u: float in [.007,.25,.5,.75,.993]:
		var theta: float = (.5-u)*.84/.90
		var pixel: Vector3 = pc.CURVE+Vector3(.8988*sin(theta),-.029,.8988*cos(theta))
		var origin: Vector3 = pc.to_local(house.eye.global_position)
		var projected: Vector2 = pc.screen_uv(origin,origin.direction_to(pixel))
		verify(projected.distance_to(Vector2(u,.5+.029/.36))<.0001,"Curved pixel drift")
	var wallpaper: Vector2 = pc.screen.ART.get_center()/pc.screen.SIZE
	var a: float = (.5-wallpaper.x)*.84/.9
	var pos: Vector3 = pc.CURVE+Vector3(.8988*sin(a),(.5-wallpaper.y)*.36,.8988*cos(a))
	var point: Vector2 = house.eye.unproject_position(center+pos)
	screen_mouse(point,true)
	screen_mouse(point,false)
	verify(pc.screen.spring and pc.clicks[0]>0.,"Click missed the wallpaper switch")
	pc._process(.04)
	verify(pc.buttons[0].rotation.x>0. and pc.mouse.position.distance_to(pc.MOUSE)>.005,"Mouse did not follow input")
	verify(pc.buttons[1].rotation.x==0. and pc.wheel.get_parent()==pc.mouse,"Mouse parts coupled incorrectly")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.unicode = 101
	key.pressed = true
	root.push_input(key,true)
	pc._process(.04)
	var index: int = pc.LEGENDS.find("E")
	verify(pc.keys[index].position.y<pc.rests[index] and pc.keys[index+1].position.y==pc.rests[index+1],"Key travel")
	verify(pc.screen.note=="e" and pc.screen.writing and not house.opening,"Typing triggered a room shortcut")
	var b: Node3D = pc.keys[pc.LEGENDS.find("B")]
	point = house.eye.unproject_position(b.global_position+Vector3.UP*.005)
	screen_mouse(point,true)
	screen_mouse(point,false)
	verify(pc.screen.note=="eb","Click missed the B key")
	pc._process(.25)
	verify(pc.timers.is_empty() and pc.buttons[0].rotation.x==0.,"Stuck key or mouse button")
	key.keycode = KEY_BACKSPACE
	key.unicode = 0
	root.push_input(key,true)
	verify(pc.screen.note=="e","Backspace")
	key.keycode = KEY_ESCAPE
	root.push_input(key,true)
	verify(house.mode=="walk" and house.corner.chair.visible,"Desk mode did not release controls")
	verify(house.corner.chair.global_transform.is_equal_approx(chair_pose),"Desk view moved the chair")
	ui_click("desk")
	verify(house.mode=="desk","Desk button")
	ui_click("walk")
	house.reset_view()

func check_corner() -> void:
	var corner: Room.GamingCorner = house.corner
	var base: Vector3 = corner.chair.global_position
	verify(not house.viewer.test_move(house.viewer.global_transform,Vector3.FORWARD*.025),"Desk view blocked")
	var hit: Vector2 = house.eye.unproject_position(base+Vector3.UP*.47)
	verify(house.eye.is_position_in_frustum(base+Vector3.UP*.47),"Chair outside starting frame")
	house.click_object(hit)
	corner.advance(2.,house.viewer.global_position,house.RADIUS)
	verify(corner.chair.turned and is_zero_approx(corner.chair.seat.rotation.y),"Chair missed desk")
	verify(corner.chair.seat.global_position.is_equal_approx(base),"Seat left gas lift")
	house.click_object(hit)
	corner.advance(2.,house.viewer.global_position,house.RADIUS)
	verify(not corner.chair.turned and is_equal_approx(corner.chair.seat.rotation.y,corner.chair.OUTWARD),"Chair return")
	var top: Vector3 = house.DESK_CENTER
	verify(cast(top+Vector3.UP*1.2,top).get("collider")==corner,"Tabletop missing")
	house.eye.position = top+Vector3(.532,.67,-1.282)
	house.eye.look_at(top+Vector3(.532,.42,-.27))
	var items: Node3D = corner.stationery
	verify(corner.drawers[0].is_ancestor_of(items),"Stationery belongs in the top drawer")
	verify(items.has_node("Diary") and items.has_node("Pen"),"Missing diary or pen")
	var closed: Vector3 = items.global_position
	for i: int in corner.drawers.size():
		var knob: Vector3 = top+Vector3(.532,corner.HEIGHTS[i],-.317)
		house.click_object(house.eye.unproject_position(knob))
		corner.advance(1.,top+Vector3(.532,0.,-.66),house.RADIUS)
		verify(corner.targets[i] and corner.travel[i]==0.,"Drawer failed to stop for viewer")
		verify(not items.visible and items.global_position.is_equal_approx(closed),"Stationery moved while blocked")
		corner.advance(.375,house.viewer.global_position,house.RADIUS)
		var travel: float = corner.DEPTH*.5 if i==0 else 0.
		verify(items.visible==(i==0) and items.global_position.is_equal_approx(closed+Vector3.FORWARD*travel),
			"Stationery detached mid-slide")
		corner.advance(1.,house.viewer.global_position,house.RADIUS)
		verify(is_equal_approx(corner.drawers[i].position.z,-corner.DEPTH),"Drawer travel")
		await physics_frame
		house.click_object(house.eye.unproject_position(knob+Vector3.FORWARD*corner.DEPTH))
		corner.advance(1.,house.viewer.global_position,house.RADIUS)
		verify(corner.travel[i]==0.,"Drawer failed to close")
		verify(not items.visible and items.global_position.is_equal_approx(closed),"Stationery failed to return")
		await physics_frame
	house.preview_drawer()
	corner.advance(1.,house.viewer.global_position,house.RADIUS)
	await physics_frame
	verify(corner.travel[0]==1. and items.visible,"Preview blocked top drawer")
	for part: String in ["Diary","Pen"]:
		var obj: MeshInstance3D = items.get_node(part) as MeshInstance3D
		var bounds: AABB = obj.get_aabb()
		for index: int in 8:
			verify(house.eye.is_position_in_frustum(obj.to_global(bounds.get_endpoint(index))),"Preview cropped "+part)
	house.click_object(house.eye.unproject_position(top+Vector3(.532,.618,-.317-corner.DEPTH)))
	corner.advance(1.,house.viewer.global_position,house.RADIUS)
	await physics_frame
	verify(corner.travel[0]==0.,"Could not close top drawer from preview")
	house.reset_view()
	await check_mobility()
	await check_computer()
	house.viewer.position = house.WINDOW_VIEW
	house.yaw = 1.90
	house.pitch = -.123
	house.eye.fov = 50.
	house.update_view()

func check_sofa() -> void:
	var point: Vector3 = house.SOFA_CENTER+Vector3(.105,.448,-.207)
	var start: Vector3 = house.WINDOW_VIEW+Vector3.UP*.32
	verify(cast(start,point-Vector3.UP*.12).get("collider")==house.sofa,"Missing sofa collision")
	verify(cast(Vector3(-2.06,.33,.804),Vector3(2.05,.33,.804)).is_empty(),"Cross-room passage blocked")
	verify(cast(Vector3(-.45,.33,.82),Vector3(-.45,.33,2.32)).is_empty(),"Sofa blocks the side passage")
	verify(not house.viewer.test_move(house.viewer.global_transform,Vector3.FORWARD*.025),"Spawn blocked")
	verify(not house.eye.is_position_behind(point),"Sofa behind the camera")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = house.eye.unproject_position(point)
	click.pressed = true
	house._unhandled_input(click)
	for i: int in 30:
		house.sofa.advance(1./60.)
	verify(house.sofa.pressure>.98 and house.bed.held.is_empty(),"Seat press missed")
	for mat: ShaderMaterial in house.sofa.seat:
		var load_amount: float = mat.get_shader_parameter("pressure")
		verify(load_amount>.98,"Seat seam failed to compress")
	click.pressed = false
	house._unhandled_input(click)
	for i: int in 60:
		house.sofa.advance(1./60.)
	verify(house.sofa.pressure==0. and not house.sofa.pushing,"Seat failed to rebound")

func screen_mouse(pos: Vector2, down: bool, key: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = pos
	root.push_input(move,true)
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.position = pos
	mouse.button_index = key
	mouse.pressed = down
	root.push_input(mouse,true)

func ui_click(key: String) -> void:
	var center: Vector2 = house.controls.buttons[key].get_global_rect().get_center()
	screen_mouse(center,true)
	screen_mouse(center,false)

func advance_load() -> void:
	for i: int in 90:
		house.sofa.advance(1./60.)
	house.update_view()

func interaction_checks() -> void:
	var quilt: Room.Blanket = house.bed.blanket
	ui_click("blanket")
	await process_frame
	await process_frame
	verify(house.mode=="blanket","Blanket UI click missed")
	var slider: HSlider = house.controls.sliders["fold"]
	var knob: Vector2 = slider.get_global_rect().get_center()
	screen_mouse(knob,true)
	screen_mouse(knob,false)
	verify(absf(quilt.fold-.5)<.06,"Pull back slider did not change")
	ui_click("undo")
	verify(is_zero_approx(quilt.fold),"Pull back slider undo")
	ui_click("reset")
	quilt.advance(1.3)
	ui_click("pin")
	verify(quilt.keep_lift,"Keep lifted button")
	var grip: Vector3 = Vector3(.125,.624,.14)
	var point: Vector2 = house.eye.unproject_position(house.BED_CENTER+grip)
	screen_mouse(point,true,MOUSE_BUTTON_RIGHT)
	verify(house.bed.held=="Duvet","UI blocked the blanket")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(26.,-87.)
	motion.position = point+motion.relative
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(motion,true)
	screen_mouse(knob,false,MOUSE_BUTTON_RIGHT)
	quilt.advance(1.3)
	verify(not house.dragging_fabric and not quilt.active,"Release over slider lost")
	var before: Vector3 = quilt.offset_at(grip)
	verify(before.y>.14,"Pin was lost on release")
	var raised: Vector2 = house.eye.unproject_position(house.BED_CENTER+grip+before)
	screen_mouse(raised,true)
	verify(house.bed.held=="Duvet","Failed to re-grab lifted fabric")
	motion.relative = Vector2(-60.,-37.)
	motion.position = raised+motion.relative
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	screen_mouse(motion.position,false)
	quilt.advance(1.3)
	verify(quilt.offset_at(grip).distance_to(before)>.06,"Failed to move a pinned section")
	ui_click("undo")
	quilt.advance(1.3)
	verify(quilt.offset_at(grip).is_equal_approx(before),"Undo lost pinned position")
	ui_click("drop")
	quilt.advance(1.3)
	verify(quilt.offset_at(grip).y<.05,"Lower failed")
	# Stress neighbouring folds, including the side overhangs.
	for i: int in 25:
		quilt.begin(Vector3(.54*cos(i),.63,.29+.35*sin(i)))
		quilt.set_move(Vector3(.44*sin(i),.7,.42*cos(i)))
		quilt.release()
	quilt.set_fold(1.)
	quilt.advance(1.3)
	verify(quilt.history.size()==quilt.HISTORY,"Undo history limit")
	for i: int in quilt.coords.size():
		if i%quilt.N==quilt.N-1 or i>=quilt.coords.size()-quilt.N:
			continue
		var p: Vector3 = quilt.current[i]
		var a: Vector3 = quilt.current[i+1]-p+Vector3.RIGHT*quilt.STEP
		var b: Vector3 = quilt.current[i+quilt.N]-p+Vector3.BACK*quilt.STEP
		if not p.is_finite() or p.y<0. or b.cross(a).y<=0.:
			verify(false,"Overstretched blanket cell")
			break
	ui_click("reset")
	quilt.advance(1.3)
	verify(quilt.offset_at(grip).is_zero_approx() and not quilt.keep_lift and quilt.fold==0.,"Reset failed")
	ui_click("sofa")
	await process_frame
	await process_frame
	var cushion: Vector2 = house.eye.unproject_position(house.SOFA_CENTER+Vector3(-.26,.65,.10))
	screen_mouse(cushion,true,MOUSE_BUTTON_RIGHT)
	advance_load()
	verify(house.sofa.back_pressure>.98,"Back cushion missed")
	screen_mouse(cushion,false,MOUSE_BUTTON_RIGHT)
	ui_click("sit")
	advance_load()
	verify(house.sofa.seated and house.sofa.weight>.98 and house.sofa.blend==1.,"Sit failed")
	var upright: Vector3 = house.eye.position
	house.controls.sliders["side"].value = .98
	house.controls.sliders["lean"].value = 1.
	advance_load()
	verify(house.eye.position.x>upright.x+.25 and house.eye.position.y<upright.y-.06,"Posture controls")
	ui_click("inspect")
	advance_load()
	verify(house.sofa.seated and house.sofa.blend==0. and house.sofa.weight>.98,"Inspect lost pressure")
	ui_click("sit")
	advance_load()
	verify(not house.sofa.seated and house.sofa.weight==0.,"Stand failed")
	ui_click("walk")
	verify(house.mode=="walk","Walking mode did not resume")

func run() -> void:
	house = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(house)
	house.set_physics_process(false)
	await physics_frame
	await physics_frame
	verify(house.room.get_child_count()==17 and house.materials.size()==Room.SURFACES.size(),"Unexpected objects in room")
	check_rug()
	check_clock_and_roof_lights()
	await check_corner()
	check_window()
	verify(house.bed.surfaces.size()==6,"Bed surfaces missing")
	var bed_point: Vector3 = house.BED_CENTER+Vector3.UP*.42
	verify(cast(bed_point+Vector3.BACK*1.6,bed_point).get("collider")==house.bed,"Missing bed collision")
	verify(cast(bed_point+Vector3.RIGHT*1.4,bed_point).get("collider")==house.bed,"Missing side collision")
	verify(cast(Vector3(-2.06,.4,.12),Vector3(-2.06,.4,-2.31)).is_empty(),"Left passage blocked")
	check_prints()
	check_sofa()
	await interaction_checks()
	house.viewer.position = house.BED_VIEW
	house.yaw = .505
	house.pitch = -.266
	house.update_view()
	check_linen("Duvet",Vector3(.2,.626,.13))
	check_linen("Pillow",Vector3(.04,.722,-.72))
	var start: Vector3 = Vector3(1.,1.,-1.)
	var end: Vector3 = Vector3(1.,1.,-2.77)
	verify(cast(start,end).get("collider")==house.pivot,"Door does not block the opening")
	for x: float in [-2.04,0.,2.04]:
		for z: float in [-2.35,0.,2.35]:
			var hit: Dictionary = cast(Vector3(x,1.,z),Vector3(x,4.,z))
			verify(not hit.is_empty() and absf(hit.position.y-2.76)<.001,"Ceiling is not level")
	for dir: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK,Vector3.DOWN]:
		verify(not cast(Vector3.UP,Vector3.UP+dir*5.).is_empty(),"Missing wall or floor")
	house.viewer.position = Vector3(.97,0.,-2.1)
	house.toggle_door()
	advance(8)
	verify(house.bolt.position.x>house.bolt_rest and house.lever.rotation.z<-.16 and house.angle==0.,"Latch timing")
	advance(150)
	verify(house.blocked and house.angle>0. and house.angle<house.STOP,"Door failed to stop")
	house.viewer.position = house.START
	advance(160)
	await physics_frame
	await physics_frame
	verify(is_equal_approx(house.angle,house.STOP) and not house.blocked,"Door failed to resume")
	verify(cast(start,end).is_empty(),"Door still blocks its own opening")
	verify(absf(house.lever.rotation.z)<.001,"Lever did not spring back")
	house.toggle_door()
	advance(190)
	await physics_frame
	await physics_frame
	verify(cast(start,end).get("collider")==house.pivot and is_zero_approx(house.angle),"Door failed to close")
	await check_pocket_door()
	await check_dressing_room()
	print("BEDROOM chair, desk, computer, drawers, art, window, curtains, daylight, controls, sofa, seating, clearance, duvet, undo, pillow, ceiling, shell, both doors and walk-in dressing room | passed ",not failed)
	quit(int(failed))
