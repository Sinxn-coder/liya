extends "res://seated_rig.gd"
## World-space contact with the rocker switches and the sliding window handle.
## The walk controller owns the feet, including the sidestep along the track.
const HANDLE: Vector3 = Vector3(-2.29,1.528,.126)
const TRACK: float = 1.006
const WINDOW_START: Vector3 = Vector3(-2.04,0.,.31)
const SWITCH_STANCE: Vector3 = Vector3(.212,0.,-2.179)
const CATCH: float = 1.03
const RELEASE: float = .84
var action: String = ""
var clock: float
var grip: float
var reach: float
var effort: float
var start_fraction: float
var fraction: float
var opening: bool
var target: Vector3
var error: float
var caught: bool
var clicked: bool
var releasing: bool
var blocked: bool
var waiting: float
var motion_time: float

func active() -> bool:
	return not action.is_empty()

func begin(actor: Actor, what: String, switch_at: Vector3, slide: float) -> void:
	rig = actor.rig
	motion = actor.motion
	action = what
	clock = 0.
	grip = 0.
	reach = 0.
	effort = 0.
	start_fraction = slide
	fraction = slide
	opening = slide<.5
	target = switch_at
	error = INF
	caught = false
	clicked = false
	releasing = false
	blocked = false
	waiting = 0.
	motion_time = 0.

func release() -> void:
	releasing = true
	clock = 0.

func advance(dt: float, at: Vector3) -> void:
	clock += dt
	if releasing:
		grip = 1.-smoothstep(.065,.29,clock)
		reach = 1.-smoothstep(.18,.79,clock)
		effort = 1.-smoothstep(.14,RELEASE,clock)
		if clock>=RELEASE:
			action = ""
		return
	reach = smoothstep(.10,.84,clock)
	effort = smoothstep(.0,.78,clock)
	grip = smoothstep(.71,CATCH,clock)
	if action=="window":
		if caught:
			var current: float = clampf((WINDOW_START.z-at.z)/TRACK,0.,1.)
			var remain: float = absf(current-(1. if opening else 0.))
			fraction = current if remain>.004 else (1. if opening else 0.)
			if remain<=.004:
				release()
			elif motion_time>6.:
				blocked = true
				release()
			motion_time += dt
		target = HANDLE+Vector3.FORWARD*TRACK*fraction
	if clock>CATCH and not caught:
		waiting += dt
		if waiting>.55:
			blocked = true
			release()

func sidestep(at: Vector3) -> float:
	if action!="window" or not caught or releasing:
		return 0.
	var delta: float = at.z-WINDOW_START.z+(TRACK if opening else 0.)
	return clampf(delta*6.4,-.47,.47)*smoothstep(.0,.39,motion_time)

func torso(actor: Actor) -> void:
	var window: bool = action=="window"
	var lean: float = -.068 if window else -.105
	var twist: float = .14 if window else -.088
	for i: int in [1,2,3]:
		var part: float = [.51,.30,.19][i-1]
		actor.desk_pose.rotate_joint(rig,motion.bones[i],Vector3(lean,twist,.013)*part*effort)
	for i: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,motion.bones[i],Vector3(.137 if window else -.176,-twist*.7,0.)*effort)

func pose_hand(actor: Actor) -> void:
	if reach<=0.:
		return
	var window: bool = action=="window"
	var i: int = 1 if window else 0
	var s: float = 1. if window else -1.
	var slot: int = 12+i*7
	var saved: Array[Quaternion] = []
	for j: int in range(slot-2,slot+1):
		saved.append(rig.get_bone_pose_rotation(motion.bones[j]))
	for d: int in 5:
		var curl: Vector4 = Vector4(9.+d,15.+d,7.,(d-1.5)*2.)
		if window:
			curl = curl.lerp(Vector4(35.+d,63.+d,32.,0.),smoothstep(.04*d,1.,grip))
		elif d==0:
			curl = Vector4(2.,5.,3.,0.)
		else:
			curl = Vector4(35.+d*4.,58.,31.,1.)
		if d==4:
			curl = Vector4(12.,10.,6.,6.).lerp(Vector4(25.,22.,11.,26.),grip)
		actor.fingers.set_digit(i,d,curl,reach,0.)
	var wrist: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[slot])
	var id: int = actor.fingers.bones[19 if window else 2]
	var pad: Vector3 = Vector3.ZERO if window else Vector3(-.020,0.,0.)
	var point: Vector3 = rig.to_global(rig.get_bone_global_pose(id)*pad)
	var pivot: Vector3 = wrist.affine_inverse()*point*rig.global_basis.get_scale()
	var finger: Vector3 = Vector3(-.39,.53,-.75).normalized() if window else Vector3(.04,-.12,-1.).normalized()
	var normal: Vector3 = (Vector3.RIGHT if window else Vector3(-.46,1.,.03)).slide(finger).normalized()
	var palm: Basis = Basis(s*finger,normal,(s*finger).cross(normal))
	# The brass bar sits inside the curl. The index pad touches the
	# protruding edge of the selected rocker before the circuit changes.
	var contact: Vector3 = to_local(target)+(Vector3(.017,0.,.003) if window else Vector3.ZERO)
	var aim: Vector3 = contact+Vector3(.018*s,-.012,.053)*(1.-grip)
	var pole: Vector3 = Vector3(.70*s,-.96,.14)
	var goal: Transform3D = supported_hand(slot,Transform3D(palm,aim-palm*pivot),pivot,pole)
	arm(slot,goal.origin,goal.basis,pole)
	for j: int in 3:
		var bone: int = motion.bones[slot-2+j]
		rig.set_bone_pose_rotation(bone,saved[j].slerp(rig.get_bone_pose_rotation(bone),reach))
	error = rig.to_global(rig.get_bone_global_pose(id)*pad).distance_to(to_global(contact))
	if not releasing and grip>=.999 and error<.005:
		caught = true
