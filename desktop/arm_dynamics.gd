extends RefCounted

# Partial ragdoll. The shoulders stay attached to the animated torso.
# Integrate elbows and wrists in world space so they retain momentum in a turn.
var points: PackedVector3Array = PackedVector3Array()
var velocity: PackedVector3Array = PackedVector3Array()

var remaining: float = 0.
var elapsed: float = 0.
var peak_displacement: float = 0.

func impulse(rig: Skeleton3D, motion: RefCounted, kick: Vector3) -> void:
	if not kick.is_finite():
		return
	points.clear()
	velocity.clear()
	for side: int in 2:
		for slot: int in [11,12]:
			points.append(rig.to_global(rig.get_bone_global_pose(motion.bones[slot+side*7]).origin))
			velocity.append(kick.limit_length(2.2)*(.48 if slot==11 else 1.)*(1. if side else .76))
	remaining = 1.72
	elapsed = 0.
	peak_displacement = 0.

func cancel() -> void:
	remaining = 0.

func update(dt: float, rig: Skeleton3D, m: RefCounted, floor_height: float) -> void:
	if remaining<=0. or dt<=0.:
		return
	dt = minf(.05,dt)
	remaining = maxf(0.,remaining-dt)
	elapsed += dt
	var blend: float = smoothstep(0.,.084,elapsed)*smoothstep(0.,.82,remaining)
	var iterations: int = ceili(dt*120.)
	var h: float = dt/iterations
	for side: int in 2:
		var i: int = 2*side
		var a: int = m.bones[10+7*side]
		var b: int = m.bones[11+7*side]
		var c: int = m.bones[12+7*side]
		var root: Vector3 = rig.to_global(rig.get_bone_global_pose(a).origin)
		var elbow: Vector3 = rig.to_global(rig.get_bone_global_pose(b).origin)
		var wrist: Vector3 = rig.to_global(rig.get_bone_global_pose(c).origin)
		var upper: float = root.distance_to(elbow)
		var lower: float = elbow.distance_to(wrist)
		if points[i].distance_to(root)>upper+.3:
			cancel()
			return
		for step: int in iterations:
			var before: Vector3 = points[i]
			var tip: Vector3 = points[i+1]
			for k: int in [i,i+1]:
				var target: Vector3 = elbow if k==i else wrist
				var drive: float = lerpf(135.,27.,blend)
				velocity[k] += ((target-points[k])*drive+Vector3.DOWN*6.2-velocity[k]*4.8)*h
				points[k] += velocity[k]*h
			for pass_id: int in 4:
				# Project the two links, preserve a slight elbow bend and keep
				# the wrist within the recovery cone of the authored pose.
				points[i] = root+root.direction_to(points[i])*upper
				var link: Vector3 = points[i+1]-points[i]
				var error: Vector3 = link-link.normalized()*lower
				points[i] += error*.33
				points[i+1] -= error*.67
				var distance: float = clampf(root.distance_to(points[i+1]),.15,upper+lower-.005)
				points[i+1] = root+root.direction_to(points[i+1])*distance
				points[i+1] = wrist+(points[i+1]-wrist).limit_length(.24)
				points[i+1].y = maxf(floor_height+.091,points[i+1].y)
			velocity[i] = ((points[i]-before)/h).limit_length(3.)
			velocity[i+1] = ((points[i+1]-tip)/h).limit_length(3.)
		if not points[i].is_finite() or not points[i+1].is_finite():
			cancel()
			return
		peak_displacement = maxf(peak_displacement,points[i+1].distance_to(wrist))
		var hint: Vector3 = rig.to_local(points[i])-rig.to_local(root)
		hint += Vector3(.052 if side else -.052,0,.085)
		m.solve(a,b,c,rig.to_local(points[i+1]),hint,blend)
