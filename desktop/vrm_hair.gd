extends RefCounted

# Spring chains on the original authored locks. Each entry follows the
# corresponding J_Sec_Hair1 chain in the reviewed Free3 VRM.
const STIFFNESS: Array[float] = [.833,.838,.699,.75,.748,.517,.775,.517,.817,.813,.8,.8,.8,.504,.504]
var ids: Array[int] = []
var chain: Array[int] = []
var link: Array[int] = []
var angles: Array[Vector3] = []
var rates: Array[Vector3] = []
var last: Transform3D
var velocity: Vector3 = Vector3.ZERO
var ready: bool = false
var writing: bool = false
var forward_fold: float = 0.
var material: ShaderMaterial

func _init(rig: Skeleton3D, mesh: MeshInstance3D) -> void:
	material = mesh.get_surface_override_material(0) as ShaderMaterial
	for i: int in STIFFNESS.size():
		for j: int in 5:
			var id: int = rig.find_bone("J_Sec_Hair%d_%02d"%[j+1,i+1])
			if id<0:
				break
			ids.append(id)
			chain.append(i)
			link.append(j)
			angles.append(Vector3.ZERO)
			rates.append(Vector3.ZERO)

func update(dt: float, rig: Skeleton3D, motion: RefCounted) -> void:
	var head: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[5])
	var basis: Basis = head.basis.orthonormalized()
	if not ready or head.origin.distance_to(last.origin)>.235:
		last = head
		velocity = Vector3.ZERO
		ready = true
	dt = clampf(dt,.001,.05)
	var speed: Vector3 = (head.origin-last.origin)/dt
	var accel: Vector3 = basis.transposed()*((speed-velocity)/dt).limit_length(18.)
	var axis: Quaternion = (basis.transposed()*last.basis.orthonormalized()).get_rotation_quaternion()
	var turn: Vector3 = (axis.get_euler()/dt).limit_length(4.5)
	var drop: Vector3 = basis.transposed()*Vector3.DOWN
	var gravity: Vector3 = Vector3.DOWN.cross(drop)
	var torso: Transform3D = rig.get_bone_global_pose(motion.bones[3])
	var deflect: Vector2 = Vector2.ZERO
	for side: int in 2:
		var wrist: Transform3D = rig.get_bone_global_pose(motion.bones[12+side*7])
		var palm: Vector3 = torso.affine_inverse()*(wrist*Vector3((2.*side-1.)*.055,0.,0.))
		# Let the near lock slide sideways as a hand approaches the collar.
		var shoulder: Vector3 = torso.affine_inverse()*rig.get_bone_global_pose(motion.bones[10+side*7]).origin
		var contact: Vector3 = Vector3(shoulder.x*.64,shoulder.y,-.121)
		deflect[side] = smoothstep(.21,.086,palm.distance_to(contact))
	var chest: Basis = torso.basis
	var bend: Vector3 = (chest.inverse()*rig.get_bone_global_pose(motion.bones[5]).basis).get_euler()
	for i: int in ids.size():
		var group: int = chain[i]
		var j: int = link[i]
		var back: bool = group in [10,11,12]
		var front: bool = group>=13
		var freedom: float = (1.04-STIFFNESS[group])*(1. if back else (.54 if front else .21))
		var target: Vector3 = (gravity*.93+Vector3(accel.z,0.,-accel.x)*.042+turn*.17)*freedom
		if back:
			# Keep the lower part behind the shoulders as the neck turns.
			target -= Vector3(bend.x*.13,bend.y*.27,bend.z*.095)
			# Long locks settle down the back during a sustained forward lean.
			var limit: float = .16 if writing else .043
			# Keep the roots outside the collar. Only the trailing lengths
			# get the extra freedom to settle as the torso folds forward.
			limit += forward_fold*smoothstep(.0,2.,float(j))*.133
			target.x = minf(target.x,limit-.15*maxf(0.,bend.x))
		if motion.state=="studio" and (back or front):
			var phase: float = TAU*fmod(motion.timer,motion.duration())/motion.duration()
			var wave: float = sin(phase*4.-1.03-.12*j+.079*(group-11))
			var tilt: float = clampf(bend.z,-.32,.32)
			target.z += (.126*wave+.53*tilt) if back else .023*wave
		if front:
			var direction: float = 1. if group==13 else -1.
			target += Vector3(-.052,-.115*direction,.163*direction)*deflect[int(group==13)]
		if j>0:
			target = target*.32+angles[i-1]*.50
		var hz: float = (11.+10.*STIFFNESS[group]-j*1.05)*(1.+.029*(group%3))
		var n: int = ceili(dt*120.)
		var step: float = dt/n
		for substep: int in n:
			rates[i] += ((target-angles[i])*hz*hz-rates[i]*1.39*hz)*step
			angles[i] = (angles[i]+rates[i]*step).limit_length(.23 if back or front else .054)
	velocity = speed
	last = head
	sync_pose(rig,motion)

func sync_pose(rig: Skeleton3D, _motion: RefCounted) -> void:
	for i: int in ids.size():
		var base: Quaternion = rig.get_bone_rest(ids[i]).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(ids[i],base*Quaternion.from_euler(angles[i]))
