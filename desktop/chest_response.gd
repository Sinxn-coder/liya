extends RefCounted
## The Free3 body, sweater and fitted garments share two chains under UpperChest.
## Only their local translations change. The shoulder, head and hand
## constraints keep their original parents and world-space targets.
const MAX_SHIFT: float = .012
const MAX_TRAVEL: float = .17
# Lateral, vertical and depth components in the support frame on each side.
# Depth is firmer than sideways motion. The outer joint can settle after
# the torso stops without pulling the shoulders or neck along with it.
const STIFFNESS: Vector3 = Vector3(246.,298.,386.)
const DAMPING: Vector3 = Vector3(14.6,16.2,21.)
const INERTIA: Vector3 = Vector3(.215,.315,.275)
var roots: Array[int] = []
var tips: Array[int] = []
var supports: Array[Basis] = []
var previous_axes: Basis = Basis.IDENTITY
var offset: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var velocity: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var previous: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var speed: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var acceleration: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var bound: int = 0
var ready: bool = false
var supported: bool = false

func bind(rig: Skeleton3D) -> void:
	if bound==rig.get_instance_id():
		return
	bound = rig.get_instance_id()
	ready = false
	roots.clear()
	tips.clear()
	supports.clear()
	for side: String in ["L","R"]:
		var prefix: String = "J_Sec_"+side+"_Bust"
		var root: int = rig.find_bone(prefix+"1")
		var tip: int = rig.find_bone(prefix+"2")
		if root<0 or tip<0 or rig.get_bone_parent(tip)!=root:
			return
		roots.append(root)
		tips.append(tip)
		supports.append(Basis(Vector3.BACK,.22 if side=="L" else -.22)*Basis(Vector3.RIGHT,-.14))

func reset(rig: Skeleton3D) -> void:
	if bound==rig.get_instance_id() and ready:
		for id: int in roots+tips:
			rig.set_bone_pose_position(id,rig.get_bone_rest(id).origin)
	ready = false

func integrate(side: int, dt: float, transport: Basis, rest: Vector3, force: Vector3, jump_flex: float) -> void:
	# Preserve the world direction of the previous displacement and
	# momentum when the torso turns. Each tip has its own velocity.
	var frame: Basis = supports[side]
	var local: Basis = frame.transposed()
	var displacement: Vector3 = local*(transport*offset[side])
	var speed_local: Vector3 = local*(transport*velocity[side])
	var equilibrium: Vector3 = local*rest
	var load_accel: Vector3 = INERTIA*(local*force)
	# A wide elastic band resists travel and absorbs some of the rebound.
	# Switching garments never resets either side's velocity.
	var tension: float = 1.13 if supported else 1.
	var damping: float = 1.18 if supported else 1.
	# A vertical jump can load both anchors almost identically. Give each
	# spring a slightly different natural frequency and let the measured
	# acceleration drive the rebound. No phase offsets or pose corrections.
	var frequency: float = 1.+jump_flex*(-.06 if side==0 else .06)
	tension *= frequency*frequency
	damping *= frequency*(1.-.42*jump_flex)
	var steps: int = maxi(1,ceili(dt*120.))
	var h: float = dt/steps
	for step: int in steps:
		var restoring: Vector3 = (equilibrium-displacement)*STIFFNESS*tension-speed_local*DAMPING*damping
		if jump_flex>0.:
			# Progressively resist stretch before the fabric travel limit.
			var radius: float = displacement.length()
			var stretch: float = smoothstep(.58*MAX_SHIFT,MAX_SHIFT,radius)
			if stretch>0.:
				var normal: Vector3 = displacement/radius
				var outward: float = maxf(0.,speed_local.dot(normal))
				restoring -= normal*(4.2*stretch+21.*outward)*stretch*jump_flex
		speed_local += (restoring-load_accel)*h
		displacement += speed_local*h
		if displacement.length_squared()>MAX_SHIFT*MAX_SHIFT:
			var normal: Vector3 = displacement.normalized()
			displacement = normal*MAX_SHIFT
			speed_local -= normal*maxf(0.,speed_local.dot(normal))
	offset[side] = frame*displacement
	velocity[side] = frame*speed_local

func update(dt: float, rig: Skeleton3D, breath: float, effort: float, jump_flex: float = 0.) -> void:
	if dt<=0.:
		return
	if bound!=rig.get_instance_id():
		bind(rig)
	if roots.size()!=2:
		return
	# Use the unmodified attachment points to measure acceleration. Sampling
	# the simulated bones themselves would feed their motion back into the solver.
	var rib: Transform3D = rig.global_transform*rig.get_bone_global_pose(rig.get_bone_parent(roots[0]))
	var axes: Basis = rib.basis.orthonormalized()
	var local: Basis = axes.transposed()
	var transport: Basis = local*previous_axes
	previous_axes = axes
	var to_rig: Basis = rib.basis.inverse()*axes
	var gravity: Vector3 = local*Vector3.DOWN
	var restart: bool = not ready or dt>.10
	var anchors: Array[Vector3] = []
	for i: int in 2:
		var point: Vector3 = rib*(rig.get_bone_rest(roots[i])*rig.get_bone_rest(tips[i]).origin)
		anchors.append(point)
		restart = restart or previous[i].distance_to(point)>MAX_TRAVEL
	var inhale: float = .5-.5*cos(breath+.19*sin(breath))
	var expansion: Vector3 = Vector3(0.,.0014,-.0021)*inhale*(1.+.48*effort)
	for i: int in 2:
		var v: Vector3 = (anchors[i]-previous[i])/dt
		var a: Vector3 = ((v-speed[i])/dt).limit_length(12.)
		previous[i] = anchors[i]
		speed[i] = Vector3.ZERO if restart else v
		acceleration[i] = Vector3.ZERO if restart else acceleration[i].lerp(a,1.-exp(-dt*19.))
		# The authored upright shape already includes the load of gravity.
		# Redistribute it as the rib cage tips back or rolls to one side.
		var support: Vector3 = (gravity-Vector3.DOWN)*Vector3(.005,.0055,.008)
		support.x += (-1. if i==0 else 1.)*.0018*maxf(0.,gravity.z)
		var target: Vector3 = (support+expansion).limit_length(MAX_SHIFT)
		if restart:
			offset[i] = target
			velocity[i] = Vector3.ZERO
		else:
			integrate(i,dt,transport,target,local*acceleration[i],jump_flex)
		var delta: Vector3 = to_rig*offset[i]
		var base: Transform3D = rig.get_bone_rest(roots[i])
		rig.set_bone_pose_position(roots[i],base.origin+.62*delta)
		rig.set_bone_pose_position(tips[i],rig.get_bone_rest(tips[i]).origin+base.basis.inverse()*(.38*delta))
	ready = true
