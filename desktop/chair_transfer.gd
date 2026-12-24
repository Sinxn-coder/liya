extends RefCounted
## Keep one skeleton in world space while the chair or the standing rig takes over.
const Writer = preload("res://diary_writer.gd")
enum Phase { IDLE, SIT, TURN_IN, WORK, RELEASE, TURN_OUT, RISE }
const ANGLE: float = -1.69
var phase: Phase = Phase.IDLE
var elapsed: float
var duration: float
var origin: Transform3D
var joints: Array[Quaternion] = []
var target_joints: Array[Quaternion] = []
var target_local: Transform3D
var feet: Array[Transform3D] = []
var hips: Vector3
var parked: Vector3
var first_angle: float
var first_position: Vector3
var work: String

func busy() -> bool:
	return phase!=Phase.IDLE

# Pose interpolation is a display layer. Feed the unblended target back
# to the seated or standing solver so a bend never builds up over time.
func restore(w: Writer) -> void:
	if target_joints.is_empty():
		return
	var rig: Skeleton3D = w.rig
	rig.transform = target_local
	for id: int in target_joints.size():
		rig.set_bone_pose_rotation(id,target_joints[id])
	target_joints.clear()

func capture(w: Writer, next: Phase, seconds: float) -> void:
	phase = next
	elapsed = 0.
	duration = seconds
	var rig: Skeleton3D = w.rig
	origin = rig.global_transform
	hips = rig.to_global(rig.get_bone_global_pose(w.motion.bones[0]).origin)
	first_angle = w.corner.chair.angle
	first_position = w.corner.chair.position
	joints.clear()
	feet.clear()
	for id: int in rig.get_bone_count():
		joints.append(rig.get_bone_pose_rotation(id))
	for slot: int in [8,15]:
		feet.append(origin*rig.get_bone_global_pose(w.motion.bones[slot]))

func advance(w: Writer, dt: float) -> bool:
	elapsed = minf(elapsed+dt,duration)
	var t: float = elapsed/duration
	var ease: float = smoothstep(0.,1.,t)
	if phase in [Phase.TURN_IN,Phase.TURN_OUT]:
		var inward: bool = phase==Phase.TURN_IN
		var end: Vector3 = Writer.DESK_OFFSET+Vector3.FORWARD*.473 if inward else parked
		var swivel: float = smoothstep(.0,.75,t) if inward else smoothstep(.25,1.,t)
		var roll: float = smoothstep(.52,1.,t) if inward else smoothstep(.0,.48,t)
		var chair: Writer.GamingCorner.RollingChair = w.corner.chair
		var point: Vector3 = first_position.lerp(end,roll)
		var delta: Vector3 = point-chair.position
		chair.position = point
		if not delta.is_zero_approx():
			chair.roll(delta)
		chair.angle = lerp_angle(first_angle,0. if inward else ANGLE,swivel)
		chair.want_angle = chair.angle
		chair.turned = inward
		chair.apply_pose()
		return t>=1.
	if t>=1.:
		return true
	var rig: Skeleton3D = w.rig
	var sitting: bool = phase==Phase.SIT
	var stand: bool = phase==Phase.RISE
	var shift: float = smoothstep(.15,.93,t) if sitting else (smoothstep(.12,.88,t) if stand else ease)
	var end_hips: Vector3 = rig.to_global(rig.get_bone_global_pose(w.motion.bones[0]).origin)
	var goals: Array[Transform3D] = []
	for slot: int in [8,15]:
		goals.append(rig.global_transform*rig.get_bone_global_pose(w.motion.bones[slot]))
	var target: Transform3D = origin.interpolate_with(rig.global_transform,shift)
	target_local = rig.transform
	for id: int in joints.size():
		var pose: Quaternion = rig.get_bone_pose_rotation(id)
		target_joints.append(pose)
		rig.set_bone_pose_rotation(id,joints[id].slerp(pose,ease).normalized())
	rig.global_transform = target
	var root: Vector3 = hips.lerp(end_hips,shift)
	var turn: Vector3 = target.basis.orthonormalized()*Vector3.FORWARD
	if sitting or stand:
		# Shift over the toes before rising. Flex the spine while transferring
		# weight. Stagger the short steps that bring the feet under the knees.
		var bend: float = sin(PI*smoothstep(.0,.92,t))
		root += turn*.065*bend
		if stand:
			root.y = lerpf(hips.y,end_hips.y,smoothstep(.24,.91,t))
		else:
			root.y = lerpf(hips.y,end_hips.y,smoothstep(.18,.84,t))
		for j: int in [1,2,3]:
			w.actor.desk_pose.rotate_joint(rig,w.motion.bones[j],Vector3(-.132*bend,0.,0.))
	rig.global_position += root-rig.to_global(rig.get_bone_global_pose(w.motion.bones[0]).origin)
	for i: int in 2:
		var slot: int = 8+7*i
		var step: float = ease
		if stand:
			step = smoothstep(.01+.36*i,.42+.36*i,t)
		elif sitting:
			step = smoothstep(.22+.36*(1-i),.64+.36*(1-i),t)
		var foot: Transform3D = feet[i].interpolate_with(goals[i],step)
		if sitting or stand:
			foot.origin.y += .026*sin(PI*step)
		var pole: Vector3 = Vector3(-.11 if i==0 else .11,0.,-1.)
		w.motion.solve(w.motion.bones[slot-2],w.motion.bones[slot-1],w.motion.bones[slot],rig.to_local(foot.origin),pole,1.)
		var sole: Basis = (rig.global_basis.inverse()*foot.basis).orthonormalized()
		Writer.Joint.apply(rig,w.motion.bones[slot],Transform3D(sole,Vector3.ZERO))
	return false
