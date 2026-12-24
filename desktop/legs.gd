extends RefCounted

# Free3 rest-space contact samples in metres, before the avatar scale.
const HEEL: Vector3 = Vector3(0,-.083,.008)
const BALL: Vector3 = Vector3(0,-.086,-.084)
const TIP: Vector3 = Vector3(0,-.017,-.032)
var rig: Skeleton3D
var sole_thickness: float = 0
var slippers: bool = false
var tray_stop: bool = false
var tray_aligned: bool = false
var anchors: Array[Vector3] = []
var resting: bool = false
var steps := preload("res://directional_steps.gd").new()
var last_points: Array[Vector3] = []
var arrival: Array[Vector3] = []
var landing_first: int = 0
var stop_time: float = 0.0
var stance_forward: Vector3 = Vector3.FORWARD
var correcting: bool = false
var prior_clip: String = ""
var exercise: float = -1
var previous_drop: float = 0
var sample_floor: bool = false
var house_mats: bool = true
var bedroom_rug: bool = false
var excluded: Array[RID] = []
var offsets: Vector2 = Vector2.ZERO
var normals: Array[Vector3] = [Vector3.UP,Vector3.UP]

func ground_sample(point: Vector3, base: float, side: int, dt: float) -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(point.x,base+.193,point.z),Vector3(point.x,base-.174,point.z),1)
	query.exclude = excluded
	var contact: Dictionary = rig.get_world_3d().direct_space_state.intersect_ray(query)
	var normal: Vector3 = Vector3.UP
	var rise: float = 0.
	if not contact.is_empty() and contact.normal.y>.82:
		normal = contact.normal
		rise = clampf(contact.position.y-floor_at(point,base),0.,.148)
	normals[side] = normals[side].lerp(normal,1.-exp(-dt*19.)).normalized()
	offsets[side] = move_toward(offsets[side],rise,dt*1.15)
var sway_time: float = 0
var reach: Array[float] = []
var soles: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
var influences: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
var inverse_rest: Array[Transform3D] = []

func cache_soles(body: MeshInstance3D) -> void:
	var skin: Skin = body.skin
	var data: Array = body.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride: int = ids.size()/pos.size()
	var channels: Dictionary = {}
	for i: int in skin.get_bind_count():
		var label: String = skin.get_bind_name(i)
		if label.is_empty():
			label = rig.get_bone_name(skin.get_bind_bone(i))
		for channel: int in 3:
			if label.ends_with(["LowerLeg","Foot","ToeBase"][channel]):
				channels[i] = channel
	for i: int in pos.size():
		if pos[i].y>.037:
			continue
		var side: int = 0 if pos[i].x<0 else 1
		var mix: Vector3 = Vector3.ZERO
		for j: int in stride:
			var k: int = i*stride+j
			if channels.has(ids[k]):
				mix[channels[ids[k]]] += weights[k]
		var total: float = mix.x+mix.y+mix.z
		if total>.99:
			soles[side].append(pos[i])
			influences[side].append(mix/total)
	print("Sole samples ",soles[0].size()," ",soles[1].size())

func clear_floor(motion: RefCounted, base: float, stairs: bool) -> void:
	for i: int in 2:
		var slot: int = 8+7*i
		var transforms: Array[Transform3D] = []
		for j: int in 3:
			var id: int = motion.bones[slot-1+j]
			transforms.append(rig.global_transform*rig.get_bone_global_pose(id)*inverse_rest[i*3+j])
		var needed: float = 0
		for j: int in soles[i].size():
			var v: Vector3 = soles[i][j]
			var w: Vector3 = influences[i][j]
			var p: Vector3 = (transforms[1]*v)*w.y
			if w.x>0:
				p += (transforms[0]*v)*w.x
			if w.z>0:
				p += (transforms[2]*v)*w.z
			var floor_y: float = floor_at(p,base)
			if stairs:
				floor_y = clampf((floorf((p.z-5.237)/.29)+1)*.18,0,3.24)+.001
			needed = maxf(needed,floor_y-p.y)
		if needed>.00025:
			var ankle: int = motion.bones[slot]
			var goal: Vector3 = rig.to_global(rig.get_bone_global_pose(ankle).origin)+Vector3.UP*needed
			var hip: int = motion.bones[slot-2]
			var knee: int = motion.bones[slot-1]
			var pole: Vector3 = rig.get_bone_global_pose(knee).origin-rig.get_bone_global_pose(hip).origin
			motion.solve(hip,knee,ankle,rig.to_local(goal),pole,1.0)

func _init(skeleton: Skeleton3D) -> void:
	rig = skeleton
	for side: String in ["L","R"]:
		var prefix: String = "J_Bip_"+side+"_"
		for segment: String in ["LowerLeg","Foot","ToeBase"]:
			inverse_rest.append(rig.get_bone_global_rest(rig.find_bone(prefix+segment)).affine_inverse())
		var thigh: float = rig.get_bone_rest(rig.find_bone(prefix+"LowerLeg")).origin.length()
		var shin: float = rig.get_bone_rest(rig.find_bone(prefix+"Foot")).origin.length()
		reach.append((thigh+shin-.002)*rig.global_basis.get_scale().y)

func start() -> void:
	if exercise<0:
		exercise = 0

func floor_at(point: Vector3, base: float) -> float:
	if bedroom_rug:
		return .003+preload("res://bedroom_rug.gd").elevation(point)
	# The woven mats sit 40 mm above the boards and have no separate collider.
	if house_mats and absf(base)<.12 and point.x> -4.05 and point.x<.05 and absf(point.z)<2.1:
		return .042
	if point.z> -4 and absf(base)<.12:
		return .003
	return base+.003

func sole_gap(idx: int, base: float) -> float:
	var foot: Transform3D = rig.global_transform*rig.get_bone_global_pose(idx)
	var toe: Transform3D = rig.global_transform*rig.get_bone_global_pose(rig.find_bone(rig.get_bone_name(idx).replace("Foot","ToeBase")))
	var gap: float = INF
	for point: Vector3 in [foot*HEEL,foot*BALL,toe*TIP]:
		gap = minf(gap,point.y-floor_at(point,base))
	return gap-sole_thickness*rig.global_basis.get_scale().y

func apply(dt: float, motion: RefCounted, base: float, root: Transform3D, pivot: bool) -> void:
	var state: String = motion.state
	if state in motion.DIRECTIONAL and motion.support_lock:
		exercise = -1
		steps.apply(dt,motion,self,root,base)
		return
	var idle: bool = state in ["rest","wait","hello","talk"] and not pivot
	if tray_stop and not tray_aligned:
		idle = false
	var seated: bool = state in ["sit","stand","chair"]
	var walk: bool = state=="walk"
	var weight: float = smoothstep(0,.28,motion.timer)
	var goals: Array[Vector3] = []
	var shift: Vector3 = Vector3.ZERO
	sway_time += dt
	if resting and not anchors.is_empty() and root.origin.distance_to(anchors[0])>.48:
		resting = false
	# A sequence of small turns can rotate the hips past both planted feet.
	# Replant one foot at a time before the trailing foot crosses the midline.
	var adjust: bool = idle and resting and not tray_stop and exercise<0 and stop_time>.48 and stance_forward.dot(-root.basis.z)<.92
	if idle and (not resting or adjust):
		correcting = adjust
		stance_forward = -root.basis.z
		anchors.clear()
		arrival.clear()
		stop_time = 0.0
		if (adjust or tray_stop or prior_clip in ["walk","run"] or prior_clip in motion.DIRECTIONAL) and last_points.size()==2:
			arrival.assign(last_points)
			landing_first = 0 if arrival[0].y>arrival[1].y else 1
			if adjust:
				var left: Vector3 = root.affine_inverse()*arrival[0]
				var right: Vector3 = root.affine_inverse()*arrival[1]
				landing_first = 0 if -left.x<right.x else 1
		for i: int in 2:
			var ankle: Vector3 = rig.to_global(rig.get_bone_global_pose(motion.bones[8+7*i]).origin)
			var rel: Vector3 = root.affine_inverse()*ankle
			var side: float = -1 if i==0 else 1
			rel.x = side*clampf(side*rel.x,.096,.133)
			rel.z = clampf(rel.z,-.024,.062)
			if adjust:
				rel.x = side*.11
				rel.z = .018+side*.016
			elif arrival.size()==2:
				var landed: Vector3 = root.affine_inverse()*arrival[i]
				rel.x = side*clampf(side*landed.x,.094,.15)
				if i!=landing_first:
					rel.z = clampf(landed.z,-.135,.146)
				else:
					var support: Vector3 = root.affine_inverse()*arrival[1-i]
					rel.z = clampf(-support.z*.24+.02,-.042,.076)
					if absf(rel.z-landed.z)<.055:
						rel.z = landed.z
			var anchor: Vector3 = root*rel
			if tray_stop:
				# Keep the toe clear of the near rim until its own exchange.
				anchor.x = root.origin.x+side*.108
				anchor.z = maxf(anchor.z,-3.206)
			anchors.append(anchor)
	resting = idle
	prior_clip = state
	stop_time += dt
	var squat: float = 0
	var raise: float = 0
	var transfer: float = 0
	var knee_lift: float = 0
	var raised_leg: int = 0
	if not idle:
		exercise = -1
	elif exercise>=0:
		exercise += dt
		squat = smoothstep(.2,1.54,exercise)*smoothstep(3.22,1.98,exercise)
		raise = smoothstep(3.62,4.53,exercise)*smoothstep(5.74,4.85,exercise)
		if exercise>5.9:
			raised_leg = 0 if exercise<8.45 else 1
			var cycle: float = exercise-(5.9 if raised_leg==0 else 8.45)
			transfer = smoothstep(0,.58,cycle)*smoothstep(2.53,1.92,cycle)
			knee_lift = smoothstep(.41,1.08,cycle)*smoothstep(2.09,1.43,cycle)
		if exercise>11.05:
			exercise = -1
	if idle:
		shift = root.basis*Vector3(.015*sin(sway_time*1.17)*(1-squat),-.212*squat+.037*raise,.115*squat-.046*raise)*weight
		var balance: float = transfer*(1.0 if raised_leg==0 else -1.0)
		shift += root.basis*Vector3(.112*balance,-.016*transfer,.018*transfer)
		var pelvis: int = motion.bones[0]
		rig.set_bone_pose_rotation(pelvis,rig.get_bone_pose_rotation(pelvis)*Quaternion(Vector3.BACK,-.06*balance))
		for id: int in [1,2,4]:
			var bone: int = motion.bones[id]
			var tilt: float = .22 if id!=4 else -.26
			rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone)*Quaternion.from_euler(Vector3(-tilt*squat,0,.036*balance)))
		for id: int in [10,17]:
			var arm: int = motion.bones[id]
			var q: Quaternion = rig.get_bone_pose_rotation(arm)
			rig.set_bone_pose_rotation(arm,Quaternion(Vector3.BACK,(.19 if id==17 else -.19)*transfer)*Quaternion(Vector3.RIGHT,.93*squat)*q)
	var drop: float = -.039*weight*(1-squat)*(1-transfer)*(1-raise) if idle else 0.0
	for i: int in 2:
		var side: float = -1.0 if i==0 else 1.0
		var slot: int = 8+7*i
		var idx: int = motion.bones[slot]
		var toe: int = motion.bones[slot+1]
		var foot: Transform3D = rig.get_bone_global_pose(idx)
		var point: Vector3 = rig.to_global(foot.origin)
		var planted: float = 0
		var flat: float = 0
		var toe_bend: float = 0
		var pitch: float = 0
		var lift: float = knee_lift if i==raised_leg else 0.0
		var settle_arc: float = 0.0
		if idle:
			planted = weight
			flat = weight
			pitch = -.46*raise
			toe_bend = .46*raise
			point = point.lerp(anchors[i],weight)
			if arrival.size()==2 and stop_time<.91:
				var stride: float = Vector2(arrival[i].x-anchors[i].x,arrival[i].z-anchors[i].z).length()
				var delay: float = 0.0 if i==landing_first else (.23 if correcting else .43)
				var duration: float = .235 if correcting else clampf(.24+stride*.66,.25,.46)
				var progress: float = clampf((stop_time-delay)/duration,0,1)
				var step: float = smoothstep(.05,.95,progress)
				point = arrival[i].lerp(anchors[i],step)
				settle_arc = pow(sin(PI*progress),2)*minf(.044,stride*.23)
				planted = smoothstep(0,.65,progress) if i==landing_first else 1.0
			if exercise<0:
				var local_foot: Vector3 = root.affine_inverse()*point
				local_foot.x = side*clampf(side*local_foot.x,.078,.165)
				point = root*local_foot
			pitch -= .33*lift
		elif seated:
			planted = 1 if state=="chair" else weight if state=="sit" else smoothstep(.97,.65,motion.timer)
			flat = planted
		elif pivot:
			var arc: float = maxf(0,point.y-root.origin.y-.122)
			planted = 1-smoothstep(.001,.04,arc)
			pitch = -.16*sin(clampf(arc/.054,0,1)*PI)
			toe_bend = -.5*pitch
		elif walk:
			var gait: float = fposmod(motion.phase+.5*i+.26,1.0)
			planted = (1-smoothstep(.49,.59,gait))*smoothstep(0,.045,gait)
			flat = smoothstep(.02,.14,gait)*smoothstep(.46,.34,gait)
			toe_bend = .32*smoothstep(.35,.51,gait)*smoothstep(.68,.51,gait)
		if flat>0:
			var yaw: float = atan2(foot.basis.z.x,foot.basis.z.z)
			var neutral: Basis = Basis(Vector3.UP,lerp_angle(yaw,-side*.09,flat if idle else .0))
			foot.basis = foot.basis.orthonormalized().slerp(neutral,flat)
		if sample_floor and (walk or idle):
			ground_sample(point,base,i,dt)
			var up: Vector3 = rig.global_basis.orthonormalized().inverse()*normals[i]
			foot.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP,up),flat))*foot.basis
		if pitch!=0:
			var pivot_point: Vector3 = foot.basis*BALL
			foot.basis = foot.basis*Basis(Vector3.RIGHT,pitch)
			point += rig.global_basis*(pivot_point-foot.basis*BALL)
		preload("res://joint_rotation.gd").apply(rig,idx,foot)
		var toe_pose: Quaternion = rig.get_bone_pose_rotation(toe)
		rig.set_bone_pose_rotation(toe,Quaternion.IDENTITY if slippers else toe_pose.slerp(Quaternion.IDENTITY,flat)*Quaternion(Vector3.RIGHT,toe_bend))
		var gap: float = sole_gap(idx,base)+point.y-rig.to_global(foot.origin).y
		point.y -= gap if gap<0 else gap*planted
		if sample_floor and (walk or idle):
			point.y += offsets[i]*maxf(planted,1.-smoothstep(.0,.13,gap))
		point.y += .0016*raise+settle_arc
		point += root.basis*Vector3(-side*.037,.274,-.22)*lift
		goals.append(point)
		var hip: Vector3 = rig.to_global(rig.get_bone_global_pose(motion.bones[slot-2]).origin)+shift
		var horizontal: float = Vector2(hip.x-point.x,hip.z-point.z).length_squared()
		drop = maxf(drop,hip.y-point.y-sqrt(maxf(0,reach[i]*reach[i]-horizontal)))
	# Allow the pelvis to yield before a knee reaches its extension limit.
	if seated or state=="reach":
		drop = 0
	previous_drop = move_toward(previous_drop,minf(drop,.067),dt*(.90 if drop>previous_drop else .40))
	rig.global_position += shift-Vector3.UP*previous_drop
	for i: int in 2:
		var slot: int = 8+7*i
		var side: float = -1 if i==0 else 1
		var hip: Vector3 = rig.get_bone_global_pose(motion.bones[slot-2]).origin
		var knee: Vector3 = rig.get_bone_global_pose(motion.bones[slot-1]).origin
		var shin: Vector3 = rig.get_bone_global_pose(motion.bones[slot]).origin-hip
		var natural: Vector3 = (knee-hip).slide(shin.normalized())
		var pole: Vector3 = Vector3(side*(.075+.15*squat),0,-1).normalized()
		if natural.z<-.012 and not idle and not seated:
			pole = pole.lerp(natural.normalized(),.62*smoothstep(.012,.11,natural.length())).normalized()
		motion.solve(motion.bones[slot-2],motion.bones[slot-1],motion.bones[slot],rig.to_local(goals[i]),pole,1)
	clear_floor(motion,base,false)
	last_points.clear()
	for slot: int in [8,15]:
		last_points.append(rig.to_global(rig.get_bone_global_pose(motion.bones[slot]).origin))
