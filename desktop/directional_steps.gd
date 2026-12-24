extends RefCounted

# The captured torso and hips advance by distance. Each foot has a separate
# world-space stance and a single swing destination chosen at toe-off.
var plants: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var start: Vector3
var end: Vector3
var swing_side: int = -1
var pitch: Vector2 = Vector2.ZERO
var height: Vector2 = Vector2.ZERO
var phase: Vector2 = Vector2.ZERO
var pressure: Vector2 = Vector2.ZERO
var target: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var soles: Array[PackedVector3Array] = []
var step_count: int = 0
var stride: float = 0.

# Feet and shoes share a bind frame. With straight toes these projected
# samples locate the actual contact plane at any heel or forefoot angle.
func cache(feet: RefCounted) -> void:
	for i: int in 2:
		var samples: PackedVector3Array = PackedVector3Array()
		for v: Vector3 in feet.soles[i]:
			samples.append(feet.inverse_rest[3*i+1]*v)
		soles.append(samples)

func lowest(i: int, basis: Basis) -> float:
	var low: float = INF
	var axis: Vector3 = basis.transposed().y
	for sample: Vector3 in soles[i]:
		low = minf(low,axis.dot(sample))
	return low

func apply(dt: float, m: RefCounted, feet: RefCounted, root: Transform3D, base: float) -> void:
	var rig: Skeleton3D = m.rig
	if soles.is_empty():
		cache(feet)
	var back: bool = m.state=="backward"
	var lead: int = 1 if m.state=="right step" else 0
	var direction: Vector3 = root.basis*(Vector3.BACK if back else (Vector3.RIGHT if lead else Vector3.LEFT))
	var swing: int = lead if m.phase<.5 else 1-lead
	var progress: float = fposmod(m.phase,.5)
	stride = float(m.tracks[m.state].stride)
	if feet.prior_clip!=m.state or m.timer<=dt*1.01:
		step_count = 0
		swing_side = -1
		for i: int in 2:
			var side: float = 2.*i-1.
			plants[i] = root*Vector3(side*.091,0.,0.)
			if feet.last_points.size()==2 and feet.last_points[i].distance_to(root.origin)<.43:
				plants[i] = feet.last_points[i]
			plants[i].y = 0.
	if swing!=swing_side:
		step_count += 1
		swing_side = swing
		start = plants[swing]
		var finish_distance: float = .682 if back else (1. if lead==swing else .5)
		var stance: float = (.084 if back else .078)*(swing*2.-1.)
		end = root.origin+direction*(finish_distance-progress)*stride+root.basis.x*stance
		end.y = 0.
		m.contacts += 1
	var u: float = clampf(progress/(.424 if back else .412),0.,1.)
	var travel: float = u*u*u*(10.+u*(-15.+6.*u))
	var arc: float = sin(u*PI)
	plants[swing] = start.lerp(end,travel)
	plants[swing] += root.basis*Vector3((swing*2.-1.)*.012,0.,-.016 if not back else 0.)*arc*arc
	var correction: float = 0.
	var scale: float = rig.global_basis.get_scale().y
	var drop: float = 0.
	for i: int in 2:
		var side: float = i*2.-1.
		var slot: int = 8+i*7
		var id: int = m.bones[slot]
		var t: float = progress if i==swing else progress+.5
		phase[i] = t
		var toe: float = smoothstep(.115,.335,t)*smoothstep(.578,.397,t)
		var heel: float = smoothstep(.915,1.,t) if t>.5 else smoothstep(.145,.0,t)
		if step_count==1 and (i!=swing or t<.145):
			heel = 0.
			if i!=swing:
				toe = 0.
		pitch[i] = (.118*heel-.262*toe) if back else (.044*heel-.074*toe)
		var lift: float = (.061 if back else (.048 if i==lead else .039))*arc*arc
		height[i] = lift if i==swing else 0.
		pressure[i] = 1.-smoothstep(.0001,.018,height[i])
		var flat: Basis = Basis(Vector3.UP,-side*(.064 if back else .099))
		var rotation: Basis = flat*Basis(Vector3.RIGHT,pitch[i])
		var anchor: Vector3 = Vector3(0.,-.10,-.152 if pitch[i]<0. else .038)
		var roll: Vector3 = rig.global_basis*(flat*anchor-rotation*anchor)
		var foot: Transform3D = rig.get_bone_global_pose(id)
		foot.basis = rotation
		preload("res://joint_rotation.gd").apply(rig,id,foot)
		rig.set_bone_pose_rotation(m.bones[slot+1],Quaternion.IDENTITY)
		var point: Vector3 = plants[i]+roll
		if feet.sample_floor:
			feet.ground_sample(point,base,i,dt)
		point.y = feet.floor_at(point,base)-lowest(i,rotation)*scale+height[i]
		if feet.sample_floor:
			point.y += feet.offsets[i]
		target[i] = point
		var hip: Vector3 = rig.to_global(rig.get_bone_global_pose(m.bones[slot-2]).origin)
		var span: float = feet.reach[i]-.006
		var planar: float = (point-hip).slide(Vector3.UP).length_squared()
		drop = maxf(drop,hip.y-point.y-sqrt(maxf(.001,span*span-planar)))
	# Settle into double support before loading the next foot.
	var loading: float = sin(2.*PI*m.phase)
	if not back:
		loading = cos(2.*PI*(m.phase-.47))
	var settle: float = (.013 if back else .029)*(.5+.5*loading)
	feet.previous_drop = maxf(drop,move_toward(feet.previous_drop,maxf(settle,drop),dt*.37))
	rig.global_position -= Vector3.UP*feet.previous_drop
	feet.last_points.clear()
	for i: int in 2:
		var slot: int = 8+i*7
		var pole: Vector3 = Vector3((i*2.-1.)*(.123 if back else .205),0.,-1.)
		m.solve(m.bones[slot-2],m.bones[slot-1],m.bones[slot],rig.to_local(target[i]),pole,1.)
		var hit: Vector3 = rig.to_global(rig.get_bone_global_pose(m.bones[slot]).origin)
		feet.last_points.append(hit)
		if pressure[i]>.99:
			correction = maxf(correction,hit.distance_to(target[i]))
	m.drift = maxf(m.drift,correction)
	feet.resting = false
	feet.prior_clip = m.state
