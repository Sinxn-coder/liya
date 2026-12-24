extends RefCounted

# Capsule clearance in rig space. Each fingertip is extended past its last bone.
var offset: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var fingertips: Array[PackedInt32Array] = []
var diagnostic: bool = "--legs" in OS.get_cmdline_user_args()
var count: int = 0
var clasping: bool = false

func _init(rig: Skeleton3D) -> void:
	for side: String in ["L","R"]:
		var ids: PackedInt32Array = PackedInt32Array()
		for digit: String in ["Thumb","Index","Middle","Ring","Little"]:
			for segment: int in [1,3]:
				ids.append(rig.find_bone("J_Bip_"+side+"_"+digit+str(segment)))
		fingertips.append(ids)

func probe(rig: Skeleton3D, motion: RefCounted, side: int) -> Vector3:
	var wrist: int = motion.bones[12+7*side]
	var hand: Transform3D = rig.get_bone_global_pose(wrist)
	var sign_x: float = -1 if side==0 else 1
	var points: PackedVector3Array = PackedVector3Array([hand.origin,hand*Vector3(.036*sign_x,0,0)])
	var radii: PackedFloat32Array = PackedFloat32Array([.031,.032])
	for j: int in fingertips[side].size():
		var pose: Transform3D = rig.get_bone_global_pose(fingertips[side][j])
		points.append(pose.origin)
		radii.append(.012)
		if j%2==1:
			points.append(pose*Vector3(.018*sign_x,0,0))
			radii.append(.009)
	var push: Vector3 = Vector3.ZERO
	for slot: int in [6,13]:
		var hip: Vector3 = rig.get_bone_global_pose(motion.bones[slot]).origin
		var knee: Vector3 = rig.get_bone_global_pose(motion.bones[slot+1]).origin
		var axis: Vector3 = knee-hip
		if hand.origin.distance_squared_to(hip)>.47:
			continue
		for j: int in points.size():
			var p: Vector3 = points[j]+push
			var t: float = clampf(axis.dot(p-hip)/axis.length_squared(),0,1)
			var diff: Vector3 = p-(hip+t*axis)
			var radius: float = lerpf(.101,.048,smoothstep(.32,.95,t))+radii[j]
			var gap: float = radius-diff.length()
			if gap>0:
				var normal: Vector3 = diff.normalized()
				if slot==6+7*side and absf(normal.z)<.88 and absf(axis.normalized().x)<.45:
					var lateral: float = sqrt(maxf(0,radius*radius-diff.y*diff.y-diff.z*diff.z))
					push.x += sign_x*maxf(0,lateral-sign_x*diff.x)
				else:
					push += normal*gap
	var head: Transform3D = rig.get_bone_global_pose(motion.bones[5])
	var other: Transform3D = rig.get_bone_global_pose(motion.bones[19-7*side])
	var elbow: Vector3 = rig.get_bone_global_pose(motion.bones[11+7*side]).origin
	points.append(hand.origin.lerp(elbow,.45))
	radii.append(.044)
	for slot: int in [0,1,2,3,4,5,6,7]:
		if clasping and slot==6:
			continue
		var a: Vector3
		var b: Vector3
		var radius: float
		match slot:
			0,1:
				var shin: int = 7+slot*7
				a = rig.get_bone_global_pose(motion.bones[shin]).origin
				b = rig.get_bone_global_pose(motion.bones[shin+1]).origin
				radius = .047
			2,3:
				a = rig.get_bone_global_pose(motion.bones[slot-2]).origin
				b = rig.get_bone_global_pose(motion.bones[slot]).origin
				radius = .119 if slot==2 else .126
			4:
				a = rig.get_bone_global_pose(motion.bones[3]).origin
				b = head.origin
				radius = .074
			5:
				a = head*Vector3(0,.027,-.025)
				b = head*Vector3(0,.111,-.018)
				radius = .097
			6:
				a = other.origin
				b = other*Vector3(-.072*sign_x,0,0)
				radius = .026
			7:
				a = rig.get_bone_global_pose(motion.bones[18-7*side]).origin
				b = other.origin
				radius = .039
		if Geometry3D.get_closest_point_to_segment(hand.origin,a,b).distance_squared_to(hand.origin)>.11:
			continue
		for j: int in points.size():
			var p: Vector3 = points[j]+push
			var diff: Vector3 = p-Geometry3D.get_closest_point_to_segment(p,a,b)
			var gap: float = radius+radii[j]-diff.length()
			if gap>0:
				push += diff.normalized()*gap
	return push

func apply(dt: float, rig: Skeleton3D, motion: RefCounted, protect_right: bool, desk: float, allow_contact: bool = true) -> void:
	count += 1
	# The other sleeve is the intended support in Wait. A generic avoidance
	# correction can push a folded wrist over 10 cm away from its support.
	if allow_contact and (motion.palm_support or motion.folded or (motion.previous_state=="wait" and motion.timer<.27)):
		offset.fill(Vector3.ZERO)
		return
	for side: int in 2:
		if desk>.35 or (protect_right and side==1):
			offset[side] = Vector3.ZERO
			continue
		var slot: int = 12+side*7
		var hand: int = motion.bones[slot]
		# Preserve the swing arc by releasing the arm gradually after contact.
		var correction: Vector3 = probe(rig,motion,side).limit_length(.14)
		var previous: Vector3 = offset[side]
		var blend: float = 1-exp(-dt*9)
		offset[side] = previous.lerp(correction,blend)
		var missing: Vector3 = correction-offset[side]
		if missing.dot(correction)>0:
			offset[side] += missing
		var wrist: Vector3 = rig.get_bone_global_pose(hand).origin
		if offset[side].length()>.0003:
			var elbow: Vector3 = rig.get_bone_global_pose(motion.bones[slot-1]).origin
			var shoulder: Vector3 = rig.get_bone_global_pose(motion.bones[slot-2]).origin
			var pole: Vector3 = (elbow-shoulder).slide((wrist-shoulder).normalized())
			if pole.length()<.015:
				pole = Vector3(-.5 if side==0 else .5,-.4,1)
			var goal: Vector3 = wrist+offset[side]
			for pass_id: int in 4:
				# A straightened elbow cannot supply any more reach. Move
				# the target on the arm's reach sphere instead of stretching.
				var span: float = shoulder.distance_to(elbow)+elbow.distance_to(wrist)-.002
				var horizontal: float = Vector2(goal.x-shoulder.x,goal.z-shoulder.z).length_squared()
				var drop: float = sqrt(maxf(.001,span*span-horizontal))
				goal.y = maxf(goal.y,shoulder.y-drop)
				motion.solve(motion.bones[slot-2],motion.bones[slot-1],hand,goal,pole.normalized(),1)
				var residual: Vector3 = probe(rig,motion,side)
				if residual.length()<.0004:
					break
				goal += residual
			offset[side] = (rig.get_bone_global_pose(hand).origin-wrist).limit_length(.155)
		if diagnostic and count%4==0:
			print("PALM ",motion.state," ",side," ",correction.length()," ",probe(rig,motion,side).length())
