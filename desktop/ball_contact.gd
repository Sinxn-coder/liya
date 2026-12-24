extends RefCounted

# Distances in metres. Each wrist has a socket in its own palm frame.
const RADIUS: float = .098
const START := Vector3(.006,RADIUS,-.424)
var acquired: bool = false
var released: bool = false
var missed: bool = false
var release_gap: float = 0.
var highest: float = 0.
var pickup: Vector3
var max_gap: float = 0.
var peak_time: float = 0.
var probe: bool = "--take=probe" in OS.get_cmdline_user_args()
var next: float = 1.75
var max_pad: float = 0.
var max_intrusion: float = 0.

# Evaluate in the hand frame. This makes contact independent of root rotation
# and avoids chasing a rendered mesh one frame behind the simulation.
func pad_gap(rig: Skeleton3D, id: int, end: Vector3, center: Vector3, radius: float) -> float:
	var p: Transform3D = rig.global_transform*rig.get_bone_global_pose(id)
	return center.distance_to(Geometry3D.get_closest_point_to_segment(center,p.origin,p*end))-RADIUS-radius

# Match the thumb web and both tip joints against the sphere in the actual
# oblique thumb direction. A thumb tip is not parallel to an index finger.
func oppose(a: CharacterBody3D, side: int, center: Vector3, grip: float) -> void:
	var rig: Skeleton3D = a.rig
	var s: float = 2.*side-1.
	var palm: Basis = rig.get_bone_global_pose(a.motion.bones[12+side*7]).basis
	var local: Vector3 = rig.to_local(center)
	var size: float = rig.global_basis.get_scale().x
	var ids: Array[int] = a.fingers.bones
	var base: int = 12+15*side
	for j: int in 3:
		var id: int = ids[base+j]
		var p: Transform3D = rig.get_bone_global_pose(id)
		var end: Vector3 = rig.get_bone_rest(ids[base+j+1]).origin if j<2 else rig.get_bone_rest(id).origin.normalized()*.019
		var desired: Vector3 = [Vector3(s*.034,-.004,-.029),Vector3(s*.026,-.009,-.012),Vector3(s*.018,-.004,.003)][j]
		var delta: Vector3 = local-p.origin
		var length: float = end.length()
		var axis: Vector3 = delta.normalized()
		var radius: float = [RADIUS+.016,RADIUS+.012,RADIUS+.00986][j]/size
		var d: float = clampf((delta.length_squared()+length*length-radius*radius)/maxf(.001,2.*delta.length()),-length,length)
		var arc: Vector3 = (palm*desired).slide(axis).normalized()
		var line: Vector3 = axis*d+arc*sqrt(maxf(0.,length*length-d*d))
		a.motion.orient(id,p.basis*end,line,smoothstep(.18,.93,grip))
		if grip>.999:
			var thickness: float = [.012,.0105,.0095][j]
			var gap: float = pad_gap(rig,id,end,center,thickness)
			max_intrusion = maxf(-gap,max_intrusion)
			if j==2:
				max_pad = maxf(max_pad,gap)

func conform_digits(a: CharacterBody3D, side: int, pos: Vector3, grip: float) -> void:
	if grip<.12:
		return
	var rig: Skeleton3D = a.rig
	var ids: Array[int] = a.fingers.bones
	var s: float = 2.*side-1.
	oppose(a,side,pos,grip)
	for digit: int in 4:
		var base: int = (5*side+digit)*3
		for j: int in 3:
			var id: int = ids[base+j]
			var end: Vector3 = rig.get_bone_rest(ids[base+j+1]).origin if j<2 else Vector3(s*.016,0,0)
			var thickness: float = [.010,.0085,.0075][j]
			var q: Quaternion = rig.get_bone_pose_rotation(id)
			var axis: Vector3 = Vector3.BACK
			var low: float = -.422 if j==0 else (-.44 if j==1 else -.25)
			var margin: float = [.0043,.0016,.00015][j]

			var high: float = .232 if j==0 else .347
			# Stop each joint independently when its pad meets the cover.
			for iteration: int in 6:
				var mid: float = .5*(low+high)
				rig.set_bone_pose_rotation(id,q*Quaternion(axis,-s*mid))
				if pad_gap(rig,id,end,pos,thickness)<margin:
					high = mid
				else:
					low = mid
			var delta: float = low*smoothstep(.12,.94,grip)
			rig.set_bone_pose_rotation(id,q*Quaternion(axis,-s*delta))
			if grip>.999:
				var gap: float = pad_gap(rig,id,end,pos,thickness)
				if probe and -gap>max_intrusion+.0002:
					print("PAD intrusion ",digit," ",j," ",-gap*1000.)
				max_intrusion = maxf(-gap,max_intrusion)
				if j==2:
					max_pad = maxf(max_pad,gap)

func joint(rig: Skeleton3D, m: RefCounted, slot: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(m.bones[slot]).origin)

# Shift the pelvis toward the prop while the planted ankles stay at their
# original world positions. Keep a small bend in each elbow on contact.
func settle(a: CharacterBody3D, amount: float) -> void:
	var rig: Skeleton3D = a.rig
	var m: RefCounted = a.motion
	var shift: Vector3 = a.basis*Vector3(0.,-.028,-.064)*amount
	rig.global_position += shift
	for slot: int in [8,15]:
		var foot: Vector3 = joint(rig,m,slot)-shift
		var pole: Vector3 = Vector3(-.53 if slot==8 else .53,0,-1)
		m.solve(m.bones[slot-2],m.bones[slot-1],m.bones[slot],rig.to_local(foot),pole,1.)
	a.legs.clear_floor(m,0.,false)

func cup(a: CharacterBody3D, side: int, weight: float, curl: float) -> void:
	var hands: RefCounted = a.fingers
	hands.grip_arch(side,.59*curl,false)
	for i: int in 5:
		var folded: Vector4 = [Vector4(19,27,16,9),Vector4(20,31,18,2),Vector4(21,30,16,-5),Vector4(27,27,15,-11),Vector4(15,13,9,11)][i]
		var relaxed: Vector4 = Vector4(4,7,3,8.-i*4.)
		var grip: float = smoothstep(.043*(4-i),1.,curl)
		hands.set_digit(side,i,relaxed.lerp(folded,grip),weight,5.*curl)

func update(a: CharacterBody3D, prop: Node3D, t: float, _dt: float, floor_pick: bool) -> void:
	var rig: Skeleton3D = a.rig
	var m: RefCounted = a.motion
	var reach: float = smoothstep(.31,1.74,t)*smoothstep(8.09,6.95,t) if floor_pick else smoothstep(.05,1.04,t)
	var grip: float = smoothstep(1.62,2.14,t)*smoothstep(6.94,6.47,t) if floor_pick else smoothstep(.72,1.19,t)
	var lift: float = smoothstep(2.39,3.99,t)*smoothstep(6.21,4.66,t) if floor_pick else 1.
	var fold: float = smoothstep(2.22,3.71,t)*smoothstep(6.27,4.89,t) if floor_pick else 1.
	if not acquired:
		pickup = prop.global_position
	var carry: Vector3 = a.to_global(Vector3(-.008,1.233,-.34))
	var pos: Vector3 = pickup.lerp(carry,lift if floor_pick else smoothstep(1.35,2.24,t))
	var approach: float = smoothstep(1.88,1.23,t)+smoothstep(6.87,7.63,t)
	if floor_pick:
		var low: float = smoothstep(.88,1.83,t)*smoothstep(3.52,2.47,t)+smoothstep(5.17,6.16,t)*smoothstep(7.62,6.84,t)
		if low>0.:
			settle(a,low)
		pos += a.basis*Vector3(0.,.22,.035)*approach
		pos.z -= .102*sin(PI*lift)
		pos.y += .10*sin(PI*lift)
	var cradle: Vector3 = Vector3.ZERO
	var gap: float = 0.
	for side: int in 2:
		var s: float = side*2.-1.
		var slot: int = 12+side*7
		# Thumb edge above the equator, fingers roll down and around.
		var basis: Basis = Basis(Vector3.FORWARD*s,Vector3.RIGHT*s,Vector3.DOWN)
		var angle: float = lerpf(-.926,.318,fold)
		var palm: Basis = Basis(Vector3.RIGHT,angle)*basis
		palm = palm*Basis(Vector3.RIGHT,-s*lerpf(.084,.36,fold))
		var socket: Vector3 = Vector3(s*.078,-(RADIUS+.016),0.)
		var wrist: Vector3 = pos-a.basis*(palm*socket)
		wrist += a.basis*Vector3(s*.047,.015,0.)*(1.-grip)
		var path: Vector3 = joint(rig,m,slot).lerp(wrist,reach)
		var pole: Vector3 = Vector3(.35*s,.01,.89).lerp(Vector3(.51*s,-1.,.26),fold)
		m.solve(m.bones[slot-2],m.bones[slot-1],m.bones[slot],rig.to_local(path),pole,reach)
		var frame: Transform3D = rig.get_bone_global_pose(m.bones[slot])
		frame.basis = frame.basis.orthonormalized().slerp(palm,reach)
		m.align_forearm(m.bones[slot-1],m.bones[slot],frame.basis,reach)
		preload("res://joint_rotation.gd").apply(rig,m.bones[slot],frame)
		cup(a,side,reach,grip)
		conform_digits(a,side,pos,grip)
		var actual: Transform3D = rig.global_transform*rig.get_bone_global_pose(m.bones[slot])
		actual.basis = actual.basis.orthonormalized()
		cradle += .5*(actual*socket)
		gap = maxf(gap,(actual*socket).distance_to(pos))
		if probe and t>=next and side==1:
			print("PROBE ",snappedf(t,.01)," gap ",snappedf(gap,.001)," center ",pos," shoulder ",joint(rig,m,17)," elbow ",joint(rig,m,18)," wrist ",actual.origin," target ",wrist)
			next += .25
	if not acquired and not missed and grip>.975:
		if gap<.009:
			acquired = true
			print("LAB grasp ",m.state," gap mm ",gap*1000.)
		elif t>2.35 or not floor_pick and t>1.42:
			missed = true
			print("LAB contact missed ",gap)
	if acquired and not released:
		prop.visible = true
		prop.rotation = Vector3(.36*fold,-.19*lift,.119*lift)
		prop.global_position = cradle
		highest = maxf(highest,cradle.y)
		if gap>max_gap:
			max_gap = gap
			peak_time = t
		if floor_pick and t>6.43:
			release_gap = cradle.distance_to(pickup)
			released = true
			print("LAB pads largest positive gap mm ",max_pad*1000.," deepest mm ",max_intrusion*1000.)
			print("LAB release mm ",release_gap*1000.," peak m ",highest," max grip target mm ",max_gap*1000.," at ",peak_time)
			if release_gap<.012:
				prop.global_position = pickup
	elif not floor_pick:
		prop.visible = true

