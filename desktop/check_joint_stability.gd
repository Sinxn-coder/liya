extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := ProjectSettings.globalize_path("res://../.local/free3.glb")
	if doc.append_from_file(path,state)!=OK:
		quit(1)
		return
	var avatar := doc.generate_scene(state)
	root.add_child(avatar)
	var rig := avatar.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var motion := preload("res://motion.gd").new(rig,true)
	var hands := preload("res://walking_hands.gd").new()
	var worst := 0.0
	for frame: int in 36000:
		motion.change("rest" if frame%900>=810 else "walk")
		motion.update(1./60.,.018,0,0)
		hands.apply(1./60.,rig,motion,false)
		for bone: int in motion.bones:
			var local := rig.get_bone_pose(bone)
			var rest := rig.get_bone_rest(bone)
			var error := maxf(local.origin.distance_to(rest.origin),local.basis.get_scale().distance_to(rest.basis.get_scale()))
			worst = maxf(worst,error)
			if not local.is_finite() or error>.0001:
				push_error("Unstable bone %s at frame %s"%[rig.get_bone_name(bone),frame])
				quit(1)
				return
	print("36000 frames, peak local translation or scale error ",worst)
	quit()
