extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var kitchen := preload("res://kitchen.gd").new()
	root.add_child(kitchen)
	kitchen.setup()
	var eye := Camera3D.new()
	root.add_child(eye)
	var failed := false
	for view: String in ["","tap","heat","coffee","cold","serve"]:
		kitchen.view = view
		kitchen.camera(eye)
		for id: String in ["Faucet","Tumbler","Espresso","Mug","ColdDoor","Hob","Bowls","Plates"]:
			var groups := {"tap":["Faucet","Tumbler"],"heat":["Hob","Bowls"],"coffee":["Mug","Espresso"],"cold":["ColdDoor"],"serve":["Plates"]}
			if view!="" and not id in groups[view]:
				continue
			var node: MeshInstance3D = kitchen.parts[id]
			var point := eye.unproject_position(node.to_global(node.get_aabb().get_center()))
			var picked := kitchen.pick(eye,point)
			print(view," ",id," ",point," ",picked)
			if not root.get_visible_rect().has_point(point) or (picked!=id and not (id=="Hob" and picked=="Pot")):
				failed = true
	var actor := preload("res://liya.gd").new()
	actor.set_physics_process(false)
	root.add_child(actor)
	actor.add_child(actor.agent)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := ProjectSettings.globalize_path("res://../.local/free3.glb")
	if doc.append_from_file(path,state)!=OK:
		quit(1)
		return
	var model := doc.generate_scene(state)
	actor.add_child(model)
	model.scale = Vector3.ONE*1.115
	actor.rig = model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	actor.fit_cuffs(model.find_child("Body",true,false) as MeshInstance3D)
	actor.motion = preload("res://motion.gd").new(actor.rig,true)
	actor.motion.change("rest")
	actor.fingers = preload("res://fingers.gd").new(actor.rig)
	actor.kitchen_work = kitchen.worker
	for joint: int in actor.fingers.metacarpals:
		if joint<0:
			failed = true
	var frame_counter := 0
	for id: String in ["ColdDoor","ColdDoor","Faucet","Faucet","Tumbler","Tumbler","Espresso","Mug","Hob","Plates","Plates"]:
		kitchen.request(actor,id)
		var worker := kitchen.worker
		worker.log_review = true
		if not worker.busy:
			failed = true
			continue
		var lateral := -.015 if id=="Tumbler" and frame_counter==4 else .01
		actor.position = worker.station+Vector3(lateral,.01,.015)
		actor.rotation.y = atan2(-worker.facing.x,-worker.facing.z)
		for frame: int in range(1,ceili(worker.duration*60)+2):
			var dt := 1./60
			actor.motion.update(dt,0,0,0)
			actor.fingers.reset_palms()
			actor.activity.elapsed = frame*dt
			worker.pose(actor,dt)
			kitchen._process(dt)
			if not worker.busy:
				break
		print(id," reach error mm ",worker.peak*1000)
		if worker.busy or worker.peak>.005:
			failed = true
		if id=="Espresso" and not kitchen.on_tray:
			failed = true
		if id=="ColdDoor" and frame_counter==0 and not kitchen.opened:
			failed = true
		frame_counter += 1
	if not kitchen.serving or kitchen.cooking or not kitchen.brewed or kitchen.opened or kitchen.fruit or kitchen.water<.99 or kitchen.running or kitchen.on_tray or kitchen.under_tap:
		failed = true
	actor.queue_free()
	print("Kitchen result ",not failed)
	kitchen.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
