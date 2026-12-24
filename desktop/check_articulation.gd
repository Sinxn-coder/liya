extends SceneTree

const Agent = preload("res://liya.gd")
var errors: int = 0
var count: int = 0
var actor: Agent = Agent.new()
var rig: Skeleton3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		if errors<8:
			push_error(reason)

func skin() -> void:
	var body: MeshInstance3D = actor.avatar.find_child("Body",true,false)
	var used: Dictionary = {}
	var worst: float = 0.
	var cuff_errors: int = 0
	var cuffs: int = 0
	var sweater_sides: Array[int] = [0,0]
	var n: int = 0
	for section: int in 3:
		var data: Array = body.mesh.surface_get_arrays(section)
		var ids: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var stride: int = ids.size()/data[Mesh.ARRAY_VERTEX].size()
		for i: int in data[Mesh.ARRAY_VERTEX].size():
			var sum: float = 0.
			var influences: int = 0
			for j: int in stride:
				var k: int = i*stride+j
				if weights[k]>.00001:
					sum += weights[k]
					influences += 1
					var name: String = body.skin.get_bind_name(ids[k])
					if name.is_empty():
						name = rig.get_bone_name(body.skin.get_bind_bone(ids[k]))
					used[name] = true
					if section==2 and weights[k]>.1 and name.begins_with("J_Sec_") and "_Bust" in name:
						sweater_sides[int("_R_" in name)] += 1
					if section==2 and absf(data[Mesh.ARRAY_VERTEX][i].x)>.425:
						if "LowerArm" not in name:
							cuff_errors += 1
						cuffs += 1
			worst = maxf(worst,absf(sum-1.))
			n += 1
			check(influences<=4 and absf(sum-1.)<.001,"Invalid normalized skin")
	var helpers: int = 0
	for key: StringName in used:
		if str(key).begins_with("DEF_"):
			helpers += 1
	check(helpers==12,"Corrective bind missing")
	check(cuffs>0 and cuff_errors==0,"Cuff not bound to forearm")
	check(mini(sweater_sides[0],sweater_sides[1])>0,"Original sweater missing secondary weights")
	print("SLEEVES ",cuffs," active outer sleeve weights, ",cuff_errors," mismatches")
	print("SKIN ",n," rendered vertices, ",helpers," correctives, peak normalization error ",worst)

func check_chest() -> void:
	var response: Agent.Hem.ChestResponse = actor.hem.chest
	var ribs: int = actor.motion.bones[3]
	var bind: Quaternion = rig.get_bone_pose_rotation(ribs)
	var prior: Vector3 = rig.position
	var step: float = 1./60.
	response.update(step,rig,0.,0.)
	check(response.ready and response.roots.size()==2,"Missing torso chains")
	if not response.ready:
		return
	var anchor: Vector3 = rig.get_bone_pose_position(response.roots[0])
	var hand: Transform3D = rig.get_bone_global_pose(actor.motion.bones[12])
	for frame: int in 60:
		response.update(step,rig,PI,0.)
	check(rig.get_bone_pose_position(response.roots[0]).distance_to(anchor)>.0008,"Breathing did not reach sweater")
	check(hand.is_equal_approx(rig.get_bone_global_pose(actor.motion.bones[12])),"Chest correction moved hand")
	var peak: float = 0.
	var independent: float = 0.
	var follow_through: float = 0.
	for frame: int in 210:
		var yaw: float = .48*sin(TAU*frame/90.) if frame<90 else 0.
		rig.set_bone_pose_rotation(ribs,bind*Quaternion(Vector3.UP,yaw))
		response.update(step,rig,0.,0.)
		for delta: Vector3 in response.offset:
			check(delta.is_finite() and delta.length()<=response.MAX_SHIFT+.00001,"Chest movement out of bounds")
			peak = maxf(peak,delta.length())
		independent = maxf(independent,absf(response.offset[0].z-response.offset[1].z))
		if frame>91 and frame<108:
			follow_through = maxf(follow_through,response.velocity[0].length())
	check(independent>.0004,"Turn did not affect each side independently")
	check(follow_through>.001,"Secondary motion stopped abruptly with the torso")
	check(response.velocity[0].length()<.00001 and response.velocity[1].length()<.00001,"Movement did not settle")
	var stationary: Vector3 = response.offset[0]
	# Perturb one side in isolation, with the skeleton completely still.
	# The other side should stay at equilibrium throughout the rebound.
	for side: int in 2:
		var other: int = 1-side
		var start: Vector3 = response.offset[side]
		var fixed: Vector3 = response.offset[other]
		response.velocity[side] += Vector3.UP*.10
		var rebound: float = 0.
		var drift: float = 0.
		for frame: int in 90:
			response.update(step,rig,0.,0.)
			rebound = minf(rebound,response.offset[side].y-start.y)
			drift = maxf(drift,response.offset[other].distance_to(fixed))
		check(rebound<-.0002 and drift<.00001,"Torso springs are coupled or overdamped")
		check(response.velocity[side].length()<.00001,"Unstable secondary motion")
	rig.position += Vector3.RIGHT*1.3
	response.update(step,rig,0.,0.)
	check(response.offset[0].distance_to(stationary)<.00001,"Teleport produced an impulse")
	rig.position = prior
	rig.set_bone_pose_rotation(ribs,bind)
	response.reset(rig)
	for bone: int in response.roots+response.tips:
		check(rig.get_bone_pose_position(bone).is_equal_approx(rig.get_bone_rest(bone).origin),"Chest reset failed")
	print("Torso turn peak mm ",peak*1000.," left/right difference mm ",independent*1000.)

func sweep() -> void:
	var motion: RefCounted = actor.motion
	var reached: Dictionary = {}
	for label: String in motion.tracks:
		motion.change(label)
		motion.prior.clear()
		var rows: Array = motion.tracks[label].samples
		for f: int in rows.size():
			var row: Array = rows[f]
			for j: int in motion.bones.size():
				var k: int = 3+4*j
				var q := Quaternion(row[k],row[k+1],row[k+2],row[k+3])
				check(q.is_finite() and q.is_normalized(),label+" bad key")
				rig.set_bone_pose_rotation(motion.bones[j],q)
				if absf(q.w)<.99998:
					reached[j] = true
			rig.position = Vector3(row[0],row[1],row[2])
			actor.deformation.apply()
			actor.hem.chest.update(1./30.,rig,motion.breathing,motion.exertion)
			for j: int in rig.get_bone_count():
				var p: Transform3D = rig.get_bone_global_pose(j)
				check(p.is_finite() and absf(p.basis.determinant()-1.)<.002 and p.origin.length()<3.,label+" invalid transform")
			count += 1
	print("POSES ",count," frames, ",reached.size()," varying channels, ",actor.deformation.recoveries," recoveries")
	check(actor.deformation.recoveries==0,"Bad clip corrections")
	rig.reset_bone_poses()
	for slot: int in [8,12,15,19]:
		var a: int = motion.bones[slot-2]
		var b: int = motion.bones[slot-1]
		var c: int = motion.bones[slot]
		var start: Vector3 = rig.get_bone_global_pose(a).origin
		var length: float = rig.get_bone_rest(b).origin.length()+rig.get_bone_rest(c).origin.length()
		for direction: Vector3 in [Vector3.LEFT,Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT,Vector3.UP]:
			var dest: Vector3 = start+direction*length*.81
			motion.solve(a,b,c,dest,Vector3.FORWARD,1.)
			check(rig.get_bone_global_pose(c).origin.distance_to(dest)<.001,"Pole or target error")
		motion.solve(a,b,c,start+Vector3.BACK*50.,Vector3.BACK,1.)
		var end: Transform3D = rig.get_bone_global_pose(c)
		check(end.origin.distance_to(start)<=length+.00001,"Stretched limb")
		motion.solve(a,b,c,Vector3(NAN,0,0),Vector3.UP,1.)
		check(end.is_equal_approx(rig.get_bone_global_pose(c)),"Invalid target changed pose")
	rig.reset_bone_poses()
	for digit: int in 10:
		for flex: float in [0.,.3,.6,1.]:
			actor.fingers.set_digit(digit/5,digit%5,Vector4(62,95,68,13)*flex,1.,0.)
			for j: int in 30:
				var id: int = actor.fingers.bones[j]
				var angle: float = rig.get_bone_pose_rotation(id).angle_to(rig.get_bone_rest(id).basis.get_rotation_quaternion())
				check((angle>.015)==(j/3==digit and flex>0.),"Finger cross-talk")
		rig.reset_bone_poses()
	print("JOINTS 4 IK chains, 10 digits, 30 phalanges")

func test_recovery() -> void:
	var response := preload("res://arm_dynamics.gd").new()
	var m: RefCounted = actor.motion
	m.change("rest")
	m.prior.clear()
	m.update(.016,0.,0.,0.)
	response.impulse(rig,m,Vector3(.53,.7,-1.73))
	for i: int in 125:
		m.update(1./60.,0.,0.,0.)
		var initial: Transform3D = rig.get_bone_global_pose(m.bones[19])
		response.update(1./60.,rig,m,0.)
		var after: Transform3D = rig.get_bone_global_pose(m.bones[19])
		check(after.is_finite() and initial.origin.distance_to(after.origin)<.26,"Arm response exceeded bound")
		if i==124:
			check(initial.is_equal_approx(after),"Failed recovery")
	check(response.peak_displacement>.02 and response.remaining<=0.,"Arm impulse failed")
	print("RECOVERY max wrist response ",response.peak_displacement)

func test_gestures() -> void:
	actor.position = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	actor.legs.house_mats = false
	var m: RefCounted = actor.motion
	m.change("hello")
	m.prior.clear()
	var limits := Vector2(1.,-1.)
	for i: int in 154:
		m.update(1./60.,0.,0.,0.)
		actor.fingers.update(1./60.,"hello",0.,0.,false,m)
		if i>=41 and i<108:
			var palm: Transform3D = rig.get_bone_global_pose(m.bones[19])
			var head: Vector3 = rig.get_bone_global_pose(m.bones[5]).origin
			var tip: Vector3 = rig.get_bone_global_pose(m.bones[42]).origin
			check(palm.basis.y.z>.82 and palm.origin.x-head.x>.18,"Palm reversed or crossed head")
			limits.x = minf(limits.x,tip.x)
			limits.y = maxf(limits.y,tip.x)
	print("WAVE fingertip span m ",(limits.y-limits.x)*1.115)
	check(limits.y-limits.x>.11,"Static wave")
	var ball := preload("res://ball_contact.gd").new()
	ball.probe = true
	ball.next = 99.
	var prop := Node3D.new()
	root.add_child(prop)
	prop.position = ball.START
	m.change("retrieve")
	m.prior.clear()
	for frame: int in 255:
		m.update(1./30.,0.,0.,0.)
		actor.fingers.reset_palms()
		actor.fingers.update(1./30.,"retrieve",0.,0.,false,m)
		actor.legs.clear_floor(m,0.,false)
		ball.update(actor,prop,m.timer,1./30.,true)
	check(ball.acquired and ball.released and ball.highest>1.16 and ball.release_gap<.003 and ball.max_gap<.003,"Two-hand contact failed")
	check(ball.max_intrusion<.0015 and ball.max_pad<.002,"Fingertip contact failed")
	prop.queue_free()

func test_head() -> void:
	actor.motion.change("rest")
	actor.motion.prior.clear()
	var peak: Vector3 = Vector3.ZERO
	var before: Quaternion = Quaternion.IDENTITY
	var fastest: float = 0.
	for goal: Vector3 in [Vector3.ZERO,Vector3(0,10,0),Vector3(0,-10,0),Vector3(9,0,0),Vector3(-9,0,0),Vector3(0,0,10),Vector3(-3,-5,-7),Vector3.ZERO]:
		for f: int in 90:
			actor.motion.update(1./60.,0.,0.,0.)
			actor.head_aim.update(1./60.,rig,actor.motion,goal,true,true)
			var dir: Basis = rig.get_bone_global_pose(actor.motion.bones[5]).basis
			var relative: Basis = rig.get_bone_global_pose(actor.motion.bones[3]).basis.inverse()*dir
			var angle: Vector3 = relative.get_euler().abs()
			peak = peak.max(angle)
			var q: Quaternion = dir.get_rotation_quaternion()
			fastest = maxf(fastest,before.angle_to(q))
			before = q
			check(q.is_finite() and angle.x<.82 and angle.y<1.31 and angle.z<.55,"Head range exceeded")
	check(fastest<.13 and peak.y>1.2 and peak.x>.7 and peak.z>.45,"Head tracking snap or restricted range")
	print("NECK relative pitch yaw roll degrees ",peak*(180./PI)," fastest step ",rad_to_deg(fastest))

func run() -> void:
	var eye := Camera3D.new()
	var door := StaticBody3D.new()
	root.add_child(eye)
	root.add_child(door)
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.setup(eye,door)
	rig = actor.rig
	if not actor.free3 or not actor.motion.tracks.has("retrieve"):
		push_error("Rebuild Free3 first")
		quit(1)
		return
	skin()
	check_chest()
	sweep()
	test_recovery()
	test_gestures()
	test_head()
	check(not actor.request_intent("reach",{"point":Vector3.UP*10.}),"Out of range reach")
	check(not actor.request_intent("move",{"point":Vector3(NAN,0,0)}),"Non-finite goal")
	check(not actor.request_intent("pickup",{"name":"Unknown"}),"Unknown object")
	check(not actor.request_intent("speak",{"events":[[0,87,2]]}),"Missing voice")
	check(actor.request_intent("emotion",{"name":"Curious"}),"Valid mood refused")
	check(actor.request_intent("look",{"point":Vector3.UP}),"Valid gaze refused")
	actor.expressions.sync_voice([[0.,2,.2]],.08)
	actor.expressions.articulate(.05,1.)
	check(actor.expressions.speech>.3,"Voiced event failed")
	actor.expressions.sync_voice([[0.,21,.2]],.08)
	actor.expressions.articulate(.1,1.)
	check(actor.expressions.speech<.02,"Closed consonant failed")
	print("ARTICULATION errors ",errors)
	actor.queue_free()
	await process_frame
	quit(1 if errors else 0)
