extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor: Node3D = Node3D.new()
	root.add_child(actor)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path("res://../.local/free3.glb"),state)!=OK:
		quit(1)
		return
	var model: Node3D = doc.generate_scene(state)
	actor.add_child(model)
	model.scale = Vector3.ONE*1.115
	var rig: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
	var motion := preload("res://motion.gd").new(rig,true)
	var legs := preload("res://legs.gd").new(rig)
	legs.cache_soles(model.find_child("Body",true,false) as MeshInstance3D)
	legs.slippers = true
	var failed: bool = false
	for direction: float in [1.,-1.]:
		var minimum: Vector2 = Vector2(2,2)
		for frame: int in 480:
			var dt: float = 1./60.
			var walk: bool = frame<65
			if walk:
				actor.position -= actor.basis.z*dt
			elif frame>94 and frame<320:
				actor.rotation.y += direction*.017
			motion.change("walk" if walk else ("rest" if frame<185 else "hello" if frame<265 else "talk"))
			motion.update(dt,dt if walk else 0.,0.,0.)
			legs.apply(dt,motion,0.,actor.global_transform,false)
			if frame<75:
				continue
			var gaps: Vector2 = Vector2.ZERO
			for j: int in 2:
				var l: Vector3 = actor.to_local(rig.to_global(rig.get_bone_global_pose(motion.bones[7+j]).origin))
				var r: Vector3 = actor.to_local(rig.to_global(rig.get_bone_global_pose(motion.bones[14+j]).origin))
				gaps[j] = r.x-l.x
			minimum = minimum.min(gaps)
		print("Standing minimum knee and ankle spacing ",minimum)
		failed = failed or minimum.x<.105 or minimum.y<.11
	actor.queue_free()
	await process_frame
	quit(1 if failed else 0)
