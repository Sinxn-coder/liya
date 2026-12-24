extends CharacterBody3D

var rig: Skeleton3D
var face: MeshInstance3D
var agent: NavigationAgent3D = NavigationAgent3D.new()
var elapsed: float = 0
const Motion = preload("res://motion.gd")
const Activity = preload("res://activity.gd")
var motion: Motion
var deformation := preload("res://deformation.gd").new()
const Fingers = preload("res://fingers.gd")
var fingers: Fingers
const Legs = preload("res://legs.gd")
var legs: Legs
const Karate = preload("res://karate.gd")
var karate: Karate = Karate.new()
const Alternate = preload("res://alternate.gd")
var alternate: Alternate
var avatar: Node3D
var iris: bool = "--classic" not in OS.get_cmdline_user_args()
var free3: bool = false
var studio_finish: bool = "--knit" not in OS.get_cmdline_user_args()
var source_hair: bool = "--strand-hair" not in OS.get_cmdline_user_args() and studio_finish
var dyed: Array[ShaderMaterial] = []
const FREE3_SHA256: String = "a07a5bdf722963105821a578bdcac1a0ffc82eb4815a9ec6f1ecf1f58408c651"
var shorts_material: ShaderMaterial
var body_skin: ShaderMaterial
const Hem = preload("res://hem.gd")
var hem: Hem = Hem.new()
const WalkingHands = preload("res://walking_hands.gd")
var walking_hands: WalkingHands = WalkingHands.new()
const HandClearance = preload("res://hand_clearance.gd")
var hand_clearance: HandClearance
var kitchen_work: RefCounted
var shoes := preload("res://shoes.gd").new()
var hair_motion: RefCounted
var upper_motion := preload("res://upper_motion.gd").new()
var automatic_gestures: bool = false
var activity: Activity
var actions: Dictionary = {}
const Workstation = preload("res://workstation.gd")
var computer: Workstation
var swivel: Node3D
var seated_offset := Vector3.ZERO
var desk_seat := false
var desk_weight := 0.0
var wrist_gap := 0.0
var desk_base: Array[Quaternion] = []
var desk_pose := preload("res://desk_posture.gd").new()
var door: StaticBody3D
var quality: int = 1
var cruise := 1.19
var obstacle: CharacterBody3D
var turning: float = 0
var pivot_time: float = 0
var pivot_span: float = 0
var pivot_yaw: float
var pivot_angle: float
var pivot_cooldown: float = 0
var braking_turn: bool = false
var turn_debug: bool = "--turns" in OS.get_cmdline_user_args()
var pivot_sample: float = 0
var pivot_clip: String
var pivot_feet: Array[Transform3D] = []
var pivoting: bool = false
var lead: float = 0
var walking_gaze := preload("res://walking_gaze.gd").new()
var head_aim := preload("res://head_aim.gd").new()
var speaking: float = 0
var listening: bool = false
var blink_due: float = 2.3
var glance_due: float = 1
var focus_shift: float = 0
var expressions := preload("res://expressions.gd").new()
var gaze_offset: float = 0
var attention := 0.0
var voice_mix := 0.0
var base_tints: Dictionary = {}
var standing: float = 0
var stair_dir: int = 0
var suspended: String = ""
var suspended_goal: Vector3
var deferred_label: String = ""
var deferred_point: Vector3
var fabric: Array[StandardMaterial3D] = []
var shade: int = 0
var posture: float = 0
var greeting: float = 0
var sit: float = 0
var target_name: String = ""
var goal: Vector3
var camera: Camera3D
var distance_walked: float = 0
var intent := preload("res://character_intent.gd").new()
var hair_time: float = 0.

func request_intent(kind: String, params: Dictionary = {}) -> bool:
	return rig!=null and intent.submit(self,kind,params)

func update_hair(dt: float) -> void:
	if not hair_motion:
		return
	hair_time += dt
	var near_view: bool = camera.global_position.distance_squared_to(global_position)<23. and not camera.is_position_behind(global_position+Vector3.UP)
	var interval: float = 0. if quality==2 and near_view else (1./30. if quality>0 and near_view else 1./20.)
	if hair_time>=interval:
		hair_motion.update(minf(hair_time,.05),rig,motion)
		hair_time = 0.
	else:
		hair_motion.sync_pose(rig,motion)

func setup(view: Camera3D, screen: StaticBody3D) -> void:
	door = screen
	camera = view
	var hit: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = 1.65
	hit.shape = capsule
	hit.position.y = 0.83
	add_child(hit)
	add_child(agent)
	agent.path_desired_distance = 0.16
	agent.target_desired_distance = 0.09
	if iris and "--iris" not in OS.get_cmdline_user_args():
		avatar = local_model("free3",FREE3_SHA256)
		free3 = avatar!=null
		iris = not free3
	if iris:
		avatar = local_model("iris","d6ea785b4fd046fcaddf882d82f94a94dc11523501ab82a5d97cbf103f0022b2")
	if not avatar:
		iris = false
		avatar = (load("res://liya.glb") as PackedScene).instantiate()
	add_child(avatar)
	avatar.scale = Vector3.ONE*1.115
	rig = avatar.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	for mesh: MeshInstance3D in avatar.find_children("*","MeshInstance3D",true,false):
		if free3 and mesh.name=="Body":
			fit_cuffs(mesh)
		if free3 and mesh.get_blend_shape_count()>10 and "--original-face" not in OS.get_cmdline_user_args():
			mesh.mesh = preload("res://face_shape.gd").sculpt(mesh.mesh)
		for surface_id: int in mesh.mesh.get_surface_count():
			var source: StandardMaterial3D = mesh.mesh.surface_get_material(surface_id) as StandardMaterial3D
			if source:
				var m: StandardMaterial3D = source.duplicate()
				if free3 and "Onepiece" in m.resource_name:
					# Keep the original skinned surface, painted seams and cutout.
					var cotton: ShaderMaterial = ShaderMaterial.new()
					cotton.shader = preload("res://shorts_change.gdshader")
					cotton.set_shader_parameter("paint",m.albedo_texture)
					cotton.set_shader_parameter("fitted",true)
					mesh.set_surface_override_material(surface_id,cotton)
					continue
				if free3 and studio_finish and m.albedo_texture and "CLOTH" not in m.resource_name:
					var ink: bool = "FaceBrow" in m.resource_name or "FaceEyeline" in m.resource_name or "EYE" in m.resource_name
					if ink:
						m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
						mesh.set_surface_override_material(surface_id,m)
						continue
					var anime: ShaderMaterial = ShaderMaterial.new()
					anime.shader = preload("res://free3.gdshader")
					anime.set_shader_parameter("paint",m.albedo_texture)
					anime.set_shader_parameter("hair","HAIR" in m.resource_name)
					anime.set_shader_parameter("locks",mesh.name=="Hair" and surface_id==0)
					anime.set_shader_parameter("face",mesh.name=="Face")
					anime.set_shader_parameter("skin","SKIN" in m.resource_name)
					if mesh.name=="Body" and "Body_00_SKIN" in m.resource_name:
						body_skin = anime
					if m.emission_texture:
						anime.set_shader_parameter("reflection",m.emission)
						anime.set_shader_parameter("sheen",m.emission_texture)
					mesh.set_surface_override_material(surface_id,anime)
					continue
				if free3 and mesh.name=="Body" and "Body_00_SKIN" in source.resource_name:
					m.vertex_color_use_as_albedo = true
					m.vertex_color_is_srgb = false
					m.shading_mode = source.shading_mode
					m.roughness = .81
					m.metallic_specular = .26
				if free3 and mesh.name=="Body" and "Tops" in source.resource_name and m.albedo_texture:
					hem.sweater = ShaderMaterial.new()
					hem.sweater.shader = preload("res://sweater.gdshader")
					hem.sweater.set_shader_parameter("paint",m.albedo_texture)
					hem.sweater.set_shader_parameter("studio",studio_finish)
					hem.sweater.set_shader_parameter("weave",load("res://surfaces/rough_linen_nor_gl_1k.jpg"))
					mesh.set_surface_override_material(surface_id,hem.sweater)
					continue
				m.resource_name = source.resource_name
				if iris and m.albedo_texture:
					var section: int = 0
					for token: String in ["_HAIR","EyeIris","Bottoms","Tops","Body_00_SKIN","Face_00_SKIN"]:
						section += 1
						if token not in m.resource_name:
							continue
						var material: ShaderMaterial = ShaderMaterial.new()
						material.shader = preload("res://iris.gdshader")
						material.set_shader_parameter("paint",m.albedo_texture)
						material.set_shader_parameter("weave",load("res://surfaces/rough_linen_nor_gl_1k.jpg"))
						material.set_shader_parameter("part",section)
						mesh.set_surface_override_material(surface_id,material)
						dyed.append(material)
						break
					if mesh.get_surface_override_material(surface_id):
						continue
				mesh.set_surface_override_material(surface_id,m)
				fabric.append(m)
				base_tints[m] = m.albedo_color
		if mesh.get_blend_shape_count() > 10:
			face = mesh
	expressions.bind(face)
	print("RIG ",rig.get_bone_count()," head ",rig.get_bone_global_rest(rig.find_bone("J_Bip_C_Head")).origin," shapes ",face.get_blend_shape_count()," blink ",face.find_blend_shape_by_name("EYE_Close"))
	look(0)
	if iris:
		rig.add_child(preload("res://hairpin.gd").new())
	motion = Motion.new(rig,free3)
	if free3:
		fingers = Fingers.new(rig)
		hand_clearance = HandClearance.new(rig)
		var hair: MeshInstance3D = avatar.find_child("Hair",true,false)
		if source_hair and hair:
			hair_motion = preload("res://vrm_hair.gd").new(rig,hair)
		else:
			hair_motion = preload("res://hair_motion.gd").new(rig,hair,avatar.find_child("Body",true,false) as MeshInstance3D)
		motion.dynamic_hair = hair_motion.material!=null
		legs = Legs.new(rig)
		legs.excluded.append(get_rid())
		legs.sample_floor = true
		legs.cache_soles(avatar.find_child("Body",true,false) as MeshInstance3D)
		shoes.fit(rig,legs,door.get_parent())
	rotation.y = PI
	goal = position
	if "--ara" in OS.get_cmdline_user_args():
		switch_model()

# Retain the original skin's inverse bind transforms and bone order.
func body_surfaces(body: MeshInstance3D) -> Array:
	var path: String = ProjectSettings.globalize_path("res://../.local/world/HandSkin.glb")
	if not FileAccess.file_exists(path) or body.skin==null:
		return []
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(path,state)!=OK:
		return []
	var root: Node = doc.generate_scene(state)
	var source: MeshInstance3D = root.find_child("Body",true,false) as MeshInstance3D
	var joints: Skeleton3D = root.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	body.skin = body.skin.duplicate() as Skin
	deformation.install(rig,joints,body.skin)
	for side: String in ["L","R"]:
		var prefix := "J_Bip_"+side+"_"
		var name_id := prefix+"Midcarpal"
		var source_joint := joints.find_bone(name_id)
		if source_joint<0:
			continue
		var parent := rig.find_bone(prefix+"Hand")
		var palm := rig.add_bone(name_id)
		var pivot := Transform3D(Basis.IDENTITY,joints.get_bone_global_rest(source_joint).origin)
		rig.set_bone_parent(palm,parent)
		rig.set_bone_rest(palm,rig.get_bone_global_rest(parent).affine_inverse()*pivot)
		rig.reset_bone_pose(palm)
		for digit: String in Fingers.DIGITS:
			var idx := rig.find_bone(prefix+digit+"1")
			var bind := rig.get_bone_global_rest(idx)
			var anchor := palm
			var joint_name := prefix+digit+"Metacarpal"
			var source_meta := joints.find_bone(joint_name)
			if source_meta>=0:
				anchor = rig.add_bone(joint_name)
				var base := Transform3D(Basis.IDENTITY,joints.get_bone_global_rest(source_meta).origin)
				rig.set_bone_parent(anchor,palm)
				rig.set_bone_rest(anchor,pivot.affine_inverse()*base)
				rig.reset_bone_pose(anchor)
				body.skin.add_named_bind(joint_name,base.affine_inverse())
			rig.set_bone_parent(idx,anchor)
			rig.set_bone_rest(idx,rig.get_bone_global_rest(anchor).affine_inverse()*bind)
			rig.reset_bone_pose(idx)
		body.skin.add_named_bind(name_id,pivot.affine_inverse())
	var lookup: Dictionary = {}
	for i: int in body.skin.get_bind_count():
		var name_id: String = body.skin.get_bind_name(i)
		if name_id.is_empty():
			name_id = rig.get_bone_name(body.skin.get_bind_bone(i))
		lookup[name_id] = i
	var remap: PackedInt32Array = PackedInt32Array()
	for i: int in source.skin.get_bind_count():
		var name_id: String = source.skin.get_bind_name(i)
		if name_id.is_empty():
			name_id = joints.get_bone_name(source.skin.get_bind_bone(i))
		remap.append(lookup.get(name_id,-1))
	var surfaces: Array = []
	if source.mesh.get_surface_count()!=body.mesh.get_surface_count():
		root.free()
		return []
	for section: int in 3:
		var surface: Array = source.mesh.surface_get_arrays(section)
		var ids: PackedInt32Array = surface[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
		for i: int in ids.size():
			var mapped: int = remap[ids[i]]
			if mapped<0 and weights[i]>.00001:
				root.free()
				push_warning("Missing body bind")
				return []
			ids[i] = maxi(mapped,0)
		surface[Mesh.ARRAY_BONES] = ids
		surfaces.append(surface)
	root.free()
	print("Blender skin vertices ",surfaces[0][Mesh.ARRAY_VERTEX].size()," sweater ",surfaces[2][Mesh.ARRAY_VERTEX].size())
	return surfaces

static func round_wrist(surface: Array) -> void:
	# Ease the abrupt width change where the thumb pad meets the wrist.
	# Leave the palm joints, fingertips and their contact points alone.
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	for j: int in vertices.size():
		var p: Vector3 = vertices[j]
		var x: float = absf(p.x)
		if x<.478 or x>.559 or p.y<1.19 or p.z>.024:
			continue
		var span: float = .056 if x<.534 else .025
		var u: float = (x-.534)/span
		var v: float = clampf((.024-p.z)/.022,0.,1.)
		var pad: float = v*v*(3.-2.*v)
		var bulge: float = .0042*(1.-u*u)**2
		vertices[j].z -= bulge*pad
		var dx: float = .0168*u*(1.-u*u)*pad*signf(p.x)/span
		var dz: float = bulge*6.*v*(1.-v)/.022
		var n: Vector3 = normals[j]
		normals[j] = (n-Vector3(dx,0.,dz)*n.z/(1.+dz)).normalized()
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals

func seated_shorts(on: bool) -> void:
	if body_skin:
		body_skin.set_shader_parameter("under_shorts",on)

# Fit the oversized sweater sleeves in bind space on a private mesh copy.
func fit_cuffs(body: MeshInstance3D) -> void:
	if body.mesh.get_blend_shape_count()>0:
		return
	var fitted := ArrayMesh.new()
	var detail: Array = body_surfaces(body)
	for i: int in body.mesh.get_surface_count():
		var material := body.mesh.surface_get_material(i)
		var surface := body.mesh.surface_get_arrays(i)
		# Keep the original shorts cut and original bind indices.
		if i<detail.size() and "Onepiece" not in material.resource_name:
			surface = detail[i]
		if "Body_00_SKIN" in material.resource_name:
			round_wrist(surface)
			# Mark the region under the original garment in bind space. Its
			# boundary follows the skinned triangles at any knee angle.
			var covered: PackedVector2Array = PackedVector2Array()
			for point: Vector3 in surface[Mesh.ARRAY_VERTEX]:
				covered.append(Vector2(point.x,point.y))
			surface[Mesh.ARRAY_TEX_UV2] = covered
		if "Body_00_SKIN" in material.resource_name or "Onepiece" in material.resource_name or "Tops" in material.resource_name:
			var top: bool = "Tops" in material.resource_name
			var fit: float = preload("res://hip_fit.gd").TOP_EASE if top else 1.
			preload("res://hip_fit.gd").apply(surface,top,0. if "Onepiece" in material.resource_name else fit)
		if "Onepiece" in material.resource_name:
			# The same fabric coordinates are copied into the loose garment.
			var cotton: PackedVector2Array = PackedVector2Array()
			for point: Vector3 in surface[Mesh.ARRAY_VERTEX]:
				cotton.append(Vector2(point.x,point.y))
			surface[Mesh.ARRAY_TEX_UV2] = cotton
		if "Tops" in material.resource_name:
			var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			var bind: PackedVector2Array = PackedVector2Array()
			var cloth_coords := PackedColorArray()
			for j: int in vertices.size():
				var p := vertices[j]
				bind.append(Vector2(p.x,p.y))
				cloth_coords.append(Color(.5+p.z*2.,.5+p.x*.78,p.y*.63,1.))
				if deformation.drivers.is_empty():
					var amount := smoothstep(.345,.593,absf(p.x))
					p.x -= signf(p.x)*.041*amount
					p.y = lerpf(p.y,1.25,.19*amount)
					p.z = lerpf(p.z,.024,.19*amount)
					vertices[j] = p
			surface[Mesh.ARRAY_VERTEX] = vertices
			surface[Mesh.ARRAY_TEX_UV2] = bind
			surface[Mesh.ARRAY_COLOR] = cloth_coords
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		fitted.surface_set_material(i,material)
	body.mesh = fitted

func local_model(model: String, digest: String) -> Node3D:
	var path: String = ProjectSettings.globalize_path("res://../.local/"+model+".glb")
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=digest:
		return null
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(path,state)!=OK:
		return null
	print("Loaded reviewed avatar ",model)
	return doc.generate_scene(state)

func switch_model() -> bool:
	if alternate==null:
		alternate = Alternate.new()
		add_child(alternate)
		if not alternate.setup(rig):
			alternate.queue_free()
			alternate = null
			return false
		alternate.hide()
	alternate.visible = not alternate.visible
	avatar.visible = not alternate.visible
	return true

func look(index: int) -> void:
	shade = index
	if hem.sweater:
		var palette: Array[String] = ["fb87ad","ffc2a7","c9b8fb"]
		if not studio_finish:
			palette = ["ffffff","ffead1","d5dbff"]
		hem.sweater.set_shader_parameter("dye",Color(palette[index]))
	for material: ShaderMaterial in dyed:
		material.set_shader_parameter("plum",Color(["391e30","442c26","2e2a47"][index]))
		material.set_shader_parameter("accent",Color(["359f92","bf744e","7973c3"][index]))
	for m: StandardMaterial3D in fabric:
		var name_id: String = m.resource_name
		if free3:
			m.albedo_color = base_tints[m]
			if "HAIR" in name_id:
				m.albedo_color = Color(["ffffff","e5c7bc","d5caef"][index])
			elif "CLOTH" in name_id:
				m.albedo_color = base_tints[m] if index==0 else Color(["ffffff","ffdfc7","cadcfb"][index])
			continue
		if "Tops" in name_id:
			m.albedo_color = Color(["c0d8c7","f1a995","eee5ff"][index])
			m.normal_enabled = true
			m.normal_texture = load("res://surfaces/rough_linen_nor_gl_1k.jpg")
			m.normal_scale = 0.19
			m.roughness = 0.94
		elif "HAIR" in name_id:
			m.albedo_color = Color(["ad909d","ffddbc","b9afff"][index])
			m.roughness = 0.53
		elif "Iris" in name_id:
			m.albedo_color = Color(["bddaca","ffbc8c","bfd2ff"][index])
			m.roughness = 0.25
		elif "SKIN" in name_id:
			m.roughness = 0.89
			m.metallic_specular = 0.22

func travel(label: String, p: Vector3) -> void:
	if label!="Desk":
		desk_pose.requested = 0
	karate.stop()
	if stair_dir!=0 or position.y>2.95:
		if label!="Balcony":
			suspended = label
			suspended_goal = p
			stair_dir = -1
		return
	if desk_weight>.001 and target_name=="Desk":
		deferred_label = label
		deferred_point = p
		return
	if activity and not activity.interruptible:
		deferred_label = label
		deferred_point = p
		return
	if target_name=="KitchenWork" and label!="KitchenWork" and kitchen_work:
		kitchen_work.busy = false
		kitchen_work.pending_work = ""
	if label=="Screen":
		p = Vector3(door.position.x-1.06,0,-3.385)
	if sit>0.01:
		standing = 1.035
	var stop_for_shoes: bool = shoes.route(label,p)
	if stop_for_shoes:
		p = shoes.STATION
		label = "ShoeTray"
	activity = Activity.new(label,p)
	if label=="KitchenWork":
		activity.facing = kitchen_work.facing
		activity.duration = 60.
		activity.clearance = .08
	if stop_for_shoes:
		activity.facing = Vector3.FORWARD
	if actions.has(label):
		activity.bind(actions[label])
	goal = p
	target_name = label
	agent.target_position = p

func pose(bone: String, angles: Vector3) -> void:
	var index: int = rig.find_bone(bone)
	if index >= 0:
		rig.set_bone_pose_rotation(index,Quaternion.from_euler(angles))

func animate_face(dt: float, asleep: float = 0.) -> void:
	if elapsed>=blink_due+.16:
		blink_due = elapsed+randf_range(2.2,5.1)
	var blink: float = smoothstep(blink_due-.085,blink_due,elapsed)*smoothstep(blink_due+.15,blink_due+.025,elapsed)
	var mood: String = "Automatic"
	if greeting>.25:
		mood = "Delighted"
	elif speaking>0:
		mood = "Soft smile"
	elif listening:
		mood = "Curious"
	elif desk_pose.current==2 and desk_pose.progress>.6:
		mood = "Sleepy"
	elif desk_pose.current in [3,4,5] and desk_pose.progress>.6:
		mood = "Peaceful"
	elif desk_weight>.9 or karate.guard>.1:
		mood = "Focused"
	expressions.update(dt,face,mood,blink,maxf(desk_pose.eyes,asleep),voice_mix)
	if alternate:
		alternate.sync(maxf(expressions.blink,expressions.weights["EYE_Close"]),expressions.smile,expressions.speech,expressions.weights["BRW_Surprised"],posture*.34+gaze_offset)

func _physics_process(dt: float) -> void:
	if rig == null:
		return
	if not desk_base.is_empty():
		for i: int in motion.bones.size():
			rig.set_bone_pose_rotation(motion.bones[i],desk_base[i])
		desk_base.clear()
	rig.global_position -= seated_offset
	seated_offset = Vector3.ZERO
	elapsed += dt
	greeting = maxf(0,greeting-dt)
	speaking = maxf(0,speaking-dt)
	intent.advance(self,dt)
	standing = maxf(0,standing-dt)
	if stair_dir!=0:
		stairs(dt)
		deformation.apply()
		update_hair(dt)
		animate_face(dt)
		return
	if activity and activity.name=="Balcony" and activity.phase=="complete" and position.y<0.12:
		stair_dir = 1
		return
	if activity and activity.interruptible and deferred_label!="" and desk_weight<=.001:
		var pending: String = deferred_label
		deferred_label = ""
		travel(pending,deferred_point)
	var moving: bool = activity!=null and activity.phase=="approach" and not agent.is_navigation_finished() and standing<=0
	var working: bool = target_name=="KitchenWork" and kitchen_work.busy
	var reaching: bool = activity!=null and activity.name=="Screen" and activity.phase=="perform"
	var aim: Vector3 = -basis.z
	if moving:
		aim = agent.get_next_path_position()-position
		if obstacle:
			var relative := obstacle.position-position
			relative.y = 0
			var ahead := aim.normalized()
			var side := ahead.cross(Vector3.UP)
			var lateral := side.dot(relative)
			if relative.length()<1.48 and ahead.dot(relative)>0 and absf(lateral)<.68:
				var dodge := side*(-1 if lateral>0 else 1)
				var test := position+dodge*.52+ahead*.29
				if NavigationServer3D.map_get_closest_point(agent.get_navigation_map(),test).distance_to(test)<.13:
					aim = ahead+dodge*smoothstep(1.5,.54,relative.length())*1.54
	elif intent.watching>0. and intent.turning and sit<=.01:
		aim = intent.look_point-position
	elif activity and activity.facing.length_squared()>0:
		aim = activity.facing
	elif greeting>0 or listening or speaking>0:
		aim = camera.global_position-position
	aim.y = 0
	if aim.length_squared()<.0004:
		aim = -basis.z
	var yaw: float = atan2(-aim.x,-aim.z)
	var old: float = rotation.y
	var angle: float = angle_difference(old,yaw)
	var stationary: bool = standing<=0 and sit<0.01 and not reaching
	pivot_cooldown = maxf(0,pivot_cooldown-dt)
	# Commit to one side near 180 degrees even if a waypoint drifts across the centre.
	if absf(angle)>PI-.16 and absf(turning)>.25 and angle*turning<0:
		angle += signf(turning)*TAU
	if not pivoting:
		if not stationary or absf(angle)<1.42:
			braking_turn = false
		elif moving and absf(angle)>1.96 and velocity.length()>.22:
			braking_turn = true
		if stationary and pivot_cooldown<=0 and absf(angle)>.91 and velocity.length()<.12 and (absf(turning)<.9 or braking_turn):
			start_pivot(angle,old)
	if pivoting:
		advance_pivot(dt,old)
	elif standing<=0:
		var desired: float = 0 if braking_turn else clampf(angle*6.2,-3.5,3.5)
		turning = move_toward(turning,desired,dt*15)
		var delta_yaw: float = turning*dt
		if absf(delta_yaw)>=absf(angle) and delta_yaw*angle>=0:
			delta_yaw = angle
			turning = 0
		rotation.y += delta_yaw
	var error: float = absf(angle_difference(rotation.y,yaw))
	var remaining: float = position.distance_to(goal)
	var speed: float = minf(cruise,sqrt(4.7*remaining))*smoothstep(1.26,0.19,error) if moving and not pivoting else 0
	if braking_turn:
		speed = 0
	velocity = velocity.move_toward(aim.normalized()*speed,dt*(3.8 if moving and not braking_turn else 6))
	if reaching:
		velocity = ((Vector3(door.position.x-1.06,position.y,-3.385)-position)*30).limit_length(1.23)
	if working and not moving and activity.phase=="approach" and remaining>.025 and remaining<.42 and not pivoting:
		velocity = Vector3(goal.x-position.x,0,goal.z-position.z).limit_length(.04)*8.
	var last: Vector3 = position
	move_and_slide()
	var step: float = position.distance_to(last)
	distance_walked += step
	if activity and standing<=0 and not pivoting:
		activity.advance(dt,remaining,error<0.16,not moving and velocity.length()<0.05,door)
	if target_name=="ShoeTray" and activity.phase=="complete" and not shoes.changing and legs.stop_time>.92 and legs.resting and error<.05:
		activity.interruptible = false
		shoes.begin(rig,motion)
	var clip: String = "rest"
	if standing>0:
		clip = "stand"
		sit = smoothstep(0.09,0.89,standing)
	elif pivoting:
		clip = pivot_clip
	elif reaching:
		clip = "reach"
	elif moving or step>0.002:
		clip = "walk" if step>0.0002 or absf(turning)>0.5 else "rest"
		if velocity.length()>(1.52 if motion.state=="run" else 1.86):
			clip = "run"
		sit = 0
	elif activity and activity.phase in ["perform","complete"]:
		clip = activity.clip if activity.phase=="perform" else "rest"
		if activity.name in ["Sofa","Desk"]:
			sit = smoothstep(0.12,1.2,activity.elapsed)
			clip = "chair" if activity.phase=="complete" else "sit"
	if clip=="rest" and greeting>0.24:
		clip = "hello"
	elif clip=="rest" and speaking>0:
		clip = "talk"
	motion.change(clip)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(position+Vector3.UP*0.26,position-Vector3.UP*0.23,1,[get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	var ground: float = (float(hit.position.y)-position.y+0.012)/1.115 if hit else 0
	if absf(position.z)<2.12 and position.x<0.06:
		ground = 0.035
	motion.update(dt,maxf(step,absf(turning)*dt*0.14),sit,ground,false,pivot_sample,remaining,turning)
	walking_gaze.align_torso(dt,rig,motion,velocity.length(),clip in ["walk","run"])
	if pivoting:
		plant_turn()
		if pivot_time>=pivot_span:
			pivoting = false
			turning = 0
	var at_desk := target_name=="Desk" and clip=="chair" and deferred_label==""
	desk_pose.advance(dt,at_desk and desk_weight>=.999)
	var desired_desk := smoothstep(.62,1,sit) if at_desk or desk_pose.progress>0 else 0.0
	desk_weight = move_toward(desk_weight,desired_desk,dt*(1.04 if at_desk else 1.34))
	var roll := smoothstep(0,1,desk_weight)
	var chair_travel := Vector3(0,0,.49*roll)
	if desk_pose.current==1:
		chair_travel.z += .106*smoothstep(0,.8,desk_pose.progress)
	if clip=="sit":
		desk_seat = target_name=="Desk"
	elif clip not in ["chair","stand"]:
		desk_seat = false
	var center := Vector3(2-position.x,0.0 if free3 else -.009,9.18-position.z)
	seated_offset = chair_travel+center*(smoothstep(.02,.84,sit) if desk_seat else 0.0)
	rig.global_position += seated_offset
	if swivel:
		swivel.position = chair_travel
	if roll>0:
		for id: int in motion.bones:
			desk_base.append(rig.get_bone_pose_rotation(id))
		var spine := rig.find_bone("J_Bip_C_Spine")
		desk_pose.rotate_joint(rig,spine,Vector3(-.21*roll,0,0))
		if desk_pose.progress>0 and computer and computer.pressed:
			computer.reset()
	if clip in ["sit","stand","chair"]:
		var support := 1.0
		if clip=="sit":
			support = smoothstep(0,.19,motion.timer)
		elif clip=="stand":
			support = smoothstep(0,.29,standing)
		for i: int in 2:
			var side: float = -1 if i==0 else 1
			var contact := Vector3(.136*side,.122,.083+.027*side)
			seat_support(i,to_global(contact)+seated_offset*.68,support)
	if legs:
		var floor_y: float = hit.position.y if hit else position.y-.01
		legs.tray_stop = target_name=="ShoeTray"
		legs.tray_aligned = absf(angle_difference(rotation.y,0))<.055
		legs.apply(dt,motion,floor_y,global_transform,clip in ["left","right"])
		karate.apply(dt,rig,motion,legs,floor_y)
	if reaching and activity.applied:
		motion.slide_steps(position.x,activity.expected>1)
	else:
		motion.stance.clear()
	if fingers:
		fingers.reset_palms()
		var holding_cup: bool = activity!=null and activity.prop!=null and activity.phase=="perform"
		var grasp: float = 0.0
		if holding_cup:
			grasp = smoothstep(.50,.78,activity.elapsed)*smoothstep(3.70,3.40,activity.elapsed)
		elif reaching:
			grasp = smoothstep(.21,.66,activity.elapsed)*smoothstep(0,.42,activity.duration-activity.elapsed)
		if karate.guard>0:
			for i: int in 2:
				fingers.shape(i,"fist",karate.guard,dt)
		else:
			fingers.update(dt,clip,roll,grasp,holding_cup,motion)
		walking_hands.apply(dt,rig,motion,working or shoes.changing or clip not in ["walk","rest","left","right"] or karate.guard>0 or legs.exercise>=0 or fingers.blend>0 or reaching or holding_cup)
		var available: bool = clip in ["rest","wait"] and karate.guard<=0 and legs.exercise<0 and fingers.blend<=0 and not reaching and not holding_cup and not shoes.changing and not working
		var free_idle: bool = not moving and not listening and intent.watching<=0. and intent.reach_time<=0. and roll<.01
		upper_motion.update(dt,rig,motion,fingers,available,automatic_gestures and free_idle)
		hem.collar_time = upper_motion.time if upper_motion.studio else 0.
	if roll>.01 and computer:
		wrist_gap = computer.type_at(dt if desk_pose.progress<=0 else 0.0,rig,motion,roll)
		desk_pose.apply(dt,rig,motion,fingers)
	if reaching:
		var contact: float = smoothstep(0.12,0.65,activity.elapsed)*smoothstep(0,0.42,activity.duration-activity.elapsed)
		motion.reach(Vector3(door.position.x,0,0)+activity.hand_target,contact)
	if activity and activity.prop and activity.phase=="perform":
		activity.manipulate(motion,rig)
		if fingers:
			fingers.cup_palm(smoothstep(.16,.5,activity.elapsed)*smoothstep(4.04,3.72,activity.elapsed))
	if shoes.changing:
		shoes.animate(dt,rig,motion)
		if not shoes.changing:
			activity.interruptible = true
			if deferred_label=="":
				travel(shoes.pending,shoes.destination)
	motion.secondary(dt,basis.inverse()*velocity,angle_difference(old,rotation.y),quality)
	var gaze_target: Vector3 = intent.look_point if intent.watching>0. else camera.global_position
	var gaze: Vector3 = to_local(gaze_target)-Vector3.UP*(1.53-sit*0.38)
	if roll>0:
		var screen: Vector3 = computer.focus_point if computer else Vector3(2,1.17,10.05)
		gaze = gaze.lerp(to_local(screen)-Vector3.UP*1.17,roll)
	var glance: float = clampf(atan2(-gaze.x,-gaze.z),-0.45,0.45)*(0.2 if moving else 1.0)
	if moving or pivoting:
		var intention := pivot_yaw+pivot_angle if pivoting else yaw
		var anticipation: float = pivot_angle*(1-smoothstep(.055,.956,pivot_sample)) if pivoting else angle_difference(rotation.y,intention)
		lead = lerpf(lead,clampf(anticipation*.72,-.56,.56),1-exp(-dt*9))
		glance = lead
		var chest: int = rig.find_bone("J_Bip_C_Chest")
		var lean: float = clampf(turning*speed*0.028,-0.09,0.09)
		rig.set_bone_pose_rotation(chest,rig.get_bone_pose_rotation(chest)*Quaternion.from_euler(Vector3(-speed*0.032,glance*0.29,lean)))
	posture = lerpf(posture,glance,dt*4.7)
	if elapsed>=glance_due:
		glance_due = elapsed+randf_range(0.44,1.98)
		focus_shift = randf_range(-0.07,0.07)
	attention = lerpf(attention,1.0 if listening else 0.0,1-exp(-dt*5))
	voice_mix = lerpf(voice_mix,1.0 if speaking>0 else 0.0,1-exp(-dt*10))
	animate_face(dt)
	gaze_offset = lerpf(gaze_offset,focus_shift,1-exp(-dt*22))
	var head: int = rig.find_bone("J_Bip_C_Head")
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*Quaternion.from_euler(Vector3(clampf(gaze.y*0.14,-0.16,0.13)+expressions.nod,posture*0.68,expressions.tilt+attention*.065+voice_mix*.028*sin(elapsed*3.1))*(1-desk_pose.progress)))
	var walking: bool = clip in ["walk","run","left","right"] or pivoting
	walking_gaze.apply(dt,rig,motion,walking,lead,expressions.nod,expressions.tilt)
	for side: String in ["L","R"]:
		var eyes: Vector2 = Vector2(0,posture*.34).lerp(walking_gaze.eyes,walking_gaze.weight)
		pose("J_Adj_"+side+"_FaceEye",Vector3(eyes.x,eyes.y+gaze_offset,0))
	var attending: bool = intent.watching>0. or listening or speaking>0. or greeting>.1
	var free_head: bool = not working and not reaching and roll<.01 and not shoes.changing and not upper_motion.active and karate.guard<=0 and (not activity or not activity.prop or activity.phase!="perform")
	var desired_look: Vector3 = head_aim.toward(gaze)
	desired_look.z += expressions.tilt
	desired_look.x += expressions.nod
	head_aim.update(dt,rig,motion,desired_look,attending and free_head,not walking and free_head and intent.reach_time<=0. and clip in ["rest","wait","talk"])
	if working and activity.phase=="perform":
		kitchen_work.pose(self,dt)
	if hand_clearance:
		if not working and not reaching and clip in ["rest","wait"]:
			intent.reach(self)
		var prop_contact: bool = activity!=null and activity.prop!=null and activity.phase=="perform"
		hand_clearance.clasping = fingers.clasp_time>=0 and fingers.blend>.5
		var passive: bool = not upper_motion.active and fingers.blend==0. and intent.reach_time<=0. and not shoes.changing and karate.guard<=0. and legs.exercise<0. and not (working or reaching or prop_contact)
		var at_collar: bool = upper_motion.studio and upper_motion.time>2.18 and upper_motion.time<5.64 and intent.reach_time<=0.
		hand_clearance.apply(dt,rig,motion,at_collar or prop_contact or reaching or (working and activity.phase=="perform"),roll if desk_pose.progress<=0 else 0.0,passive)
		update_hair(dt)
	deformation.apply()
	hem.update(dt,rig,motion,shorts_material)

func seat_support(i: int, world: Vector3, weight: float) -> void:
	var index := 8 if i==0 else 15
	var ankle := motion.bones[index]
	motion.solve(motion.bones[index-2],motion.bones[index-1],ankle,rig.to_local(world),Vector3.FORWARD,weight)
	var parent := rig.get_bone_global_pose(motion.bones[index-1]).basis.orthonormalized()
	var flat := parent.inverse()*rig.get_bone_global_rest(ankle).basis.orthonormalized()
	rig.set_bone_pose_rotation(ankle,rig.get_bone_pose_rotation(ankle).slerp(flat.get_rotation_quaternion(),weight))

func start_pivot(angle: float, old: float) -> void:
	pivoting = true
	pivot_time = 0
	pivot_yaw = old
	pivot_angle = angle
	braking_turn = false
	pivot_span = lerpf(.59,.98,smoothstep(.9,PI,absf(angle)))
	if turn_debug:
		print("PIVOT ",elapsed," degrees ",rad_to_deg(angle)," span ",pivot_span)
	pivot_clip = "left" if angle>0 else "right"
	pivot_feet.clear()
	for id: int in [8,15]:
		pivot_feet.append(rig.global_transform*rig.get_bone_global_pose(motion.bones[id]))

func advance_pivot(dt: float, old: float) -> void:
	pivot_time += dt
	pivot_sample = clampf(pivot_time/pivot_span,0,1)
	var phase: float = smoothstep(.055,.956,pivot_sample)
	rotation.y = pivot_yaw+pivot_angle*phase
	turning = angle_difference(old,rotation.y)/dt
	if pivot_sample>=1:
		pivot_cooldown = .23

func plant_turn() -> void:
	var beat: float = 2*clampf((pivot_sample-.065)/.935,0,1)
	var first: int = 0 if pivot_angle>0 else 1
	var shift: float = sin(PI*beat)*(1 if first==0 else -1)*smoothstep(0,.19,pivot_time)
	var strength: float = smoothstep(0,0.1,pivot_time)
	var compression: float = strength*smoothstep(0.0,0.13,pivot_span-pivot_time)
	rig.global_position += basis*Vector3(shift*0.037,-0.028*compression-0.016*absf(shift),0)
	for i: int in 2:
		var slot: int = 0 if i==first else 1
		var t: float = clampf(beat-slot,0,1)
		var fraction: float = smoothstep(.06,.94,t)
		var lift: float = sin(PI*t)*sin(PI*t)
		var foot: Transform3D = pivot_feet[i]
		# The supporting heel swivels during a reversal; only the free foot steps.
		var heel_share: float = .36*smoothstep(1.55,PI,absf(pivot_angle))
		var early: float = smoothstep(.08,1,beat)
		var late: float = smoothstep(1,1.93,beat)
		var heading: float = fraction*(1-heel_share)+heel_share*(late if slot==0 else early)
		var arc: Basis = Basis(Vector3.UP,pivot_angle*heading)
		var side: float = -1 if i==0 else 1
		var neutral := Vector3(.117*side,.108,.047+.021*side)
		var foot_yaw := Basis(Vector3.UP,pivot_yaw+pivot_angle*heading)
		var destination: Vector3 = position+foot_yaw*neutral
		var goal: Vector3 = (position+arc*(foot.origin-position)).lerp(destination,fraction)
		goal.y += lerpf(.041,.067,smoothstep(.9,PI,absf(pivot_angle)))*lift
		var idx: int = 8 if i==0 else 15
		motion.solve(motion.bones[idx-2],motion.bones[idx-1],motion.bones[idx],rig.to_local(goal),Vector3.FORWARD,strength)
		var shin: Basis = (rig.global_basis*rig.get_bone_global_pose(motion.bones[idx-1]).basis).orthonormalized()
		var target: Basis = shin.inverse()*arc*foot.basis.orthonormalized()
		var flat := shin.inverse()*foot_yaw*rig.get_bone_global_rest(motion.bones[idx]).basis.orthonormalized()
		rig.set_bone_pose_rotation(motion.bones[idx],target.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(),smoothstep(0,.5,fraction)))

func stairs(dt: float) -> void:
	var destination: Vector3 = Vector3(8.56,position.y,11.62 if stair_dir==1 else 4.78)
	var toward: Vector3 = destination-position
	var heading: float = atan2(-toward.x,-toward.z)
	var yaw: float = rotation.y
	var difference := angle_difference(yaw,heading)
	if not pivoting and absf(difference)>.85 and velocity.length()<.13 and (position.z<4.99 or position.z>11.33):
		start_pivot(difference,yaw)
	if pivoting:
		advance_pivot(dt,yaw)
		motion.change(pivot_clip)
		motion.update(dt,0,0,.018,true,pivot_sample)
		plant_turn()
		if hand_clearance:
			hand_clearance.apply(dt,rig,motion,false,0)
		motion.secondary(dt,Vector3.ZERO,angle_difference(yaw,rotation.y),quality)
		hem.update(dt,rig,motion,shorts_material)
		if pivot_time>=pivot_span:
			pivoting = false
			turning = 0
		return
	rotation.y = rotate_toward(rotation.y,heading,dt*3.5)
	var speed: float = 0 if absf(angle_difference(rotation.y,heading))>0.28 else minf(0.81,toward.length()*4)
	floor_snap_length = 0.24
	velocity.y = 0
	velocity = velocity.move_toward(toward.normalized()*speed,dt*2.8)
	velocity.y = -0.15
	var prior: Vector3 = position
	move_and_slide()
	var step: float = prior.distance_to(position)
	distance_walked += step
	motion.change("walk")
	motion.update(dt,absf(position.z-prior.z)*2.267,0,0.018,true)
	motion.tread_pose(position,stair_dir)
	if legs:
		legs.clear_floor(motion,0,true)
	if hand_clearance:
		hand_clearance.apply(dt,rig,motion,false,0)
	motion.secondary(dt,basis.inverse()*velocity,angle_difference(yaw,rotation.y),quality)
	hem.update(dt,rig,motion,shorts_material)
	if toward.length()<0.052:
		velocity = Vector3.ZERO
		stair_dir = 0
		if suspended!="":
			var next: String = suspended
			suspended = ""
			travel(next,suspended_goal)


