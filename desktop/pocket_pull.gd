extends "res://seated_rig.gd"
## The two mortises share a centreline on PocketLeaf (tools/bedroom.py).
## All contact targets are in world metres, including the recessed lip.
signal dragged(progress: float)
const HALF_WIDTH: float = .40
const HANDLE_Z: float = HALF_WIDTH-.039
const TRAVEL: float = 2.*HALF_WIDTH-.11
const GRIP: float = .80
const SLIDE: float = 1.12
const RELEASE: float = GRIP+SLIDE
const END: float = RELEASE+.72
const PAD: Vector3 = Vector3(.013,-.002,0.)

var active: bool = false
var planted: bool = false
var opening: bool
var side: float
var stance: Vector3
var mortise: Vector3
var elapsed: float
var start: float
var progress: float
var reach: float
var grip: float
var weight: float
var slide: float
var error: float
var contact: bool
var wait: float
var blocked: bool
var interrupted: bool

static func approach(closed: Vector3, from_x: float) -> Vector3:
	return Vector3(closed.x+(.354 if from_x>=closed.x else -.354),0.,closed.z+.027)

func begin(actor: Actor, closed: Vector3, from_x: float, fraction: float, open: bool) -> void:
	reset()
	rig = actor.rig
	motion = actor.motion
	active = true
	side = 1. if from_x>=closed.x else -1.
	stance = approach(closed,from_x)
	mortise = closed+Vector3(.015*side,.006,HANDLE_Z)
	start = fraction
	progress = fraction
	slide = smoothstep(0.,1.,fraction)
	opening = open

func reset() -> void:
	active = false
	planted = false
	contact = false
	blocked = false
	interrupted = false
	wait = 0.
	elapsed = 0.
	reach = 0.
	grip = 0.
	weight = 0.
	error = 0.

func handle() -> Vector3:
	return mortise+Vector3.FORWARD*TRAVEL*slide

func release_at(fraction: float, obstruction: bool = true) -> void:
	# A stopped leaf is the new anchor. Never chase the original target
	# with the arm if the closing edge has met an obstruction.
	blocked = obstruction
	interrupted = not obstruction
	contact = false
	progress = fraction
	slide = smoothstep(0.,1.,fraction)
	elapsed = RELEASE+.001

func advance(dt: float) -> void:
	if not planted:
		return
	# Hold the track at the grasp until the posed finger has caught the lip.
	if elapsed<GRIP or elapsed>RELEASE or contact:
		var limit: float = GRIP if elapsed<GRIP else (RELEASE if elapsed<RELEASE else END)
		elapsed = minf(limit,elapsed+dt)
	else:
		wait += dt
		if wait>.48:
			release_at(progress)
	weight = smoothstep(0.,.57,elapsed)*(1.-smoothstep(RELEASE+.07,END,elapsed))
	reach = smoothstep(.09,GRIP-.09,elapsed)*(1.-smoothstep(RELEASE+.12,END-.02,elapsed))
	grip = smoothstep(GRIP-.21,GRIP,elapsed)*(1.-smoothstep(RELEASE,RELEASE+.15,elapsed))
	if not blocked and not interrupted:
		progress = lerpf(start,1. if opening else 0.,clampf((elapsed-GRIP)/SLIDE,0.,1.))
		slide = smoothstep(0.,1.,progress)
	if elapsed>=END:
		active = false
		planted = false
		contact = false

func balance() -> Vector3:
	return Vector3(side*lerpf(-.081,.052,slide),-.041-.034*(1.-slide),-.012)*weight

func torso(actor: Actor) -> void:
	# Shift from the near foot to the far foot as the leading stile travels.
	var turn: float = side*lerpf(.34,-.15,slide)
	var lean: float = lerpf(-.19,-.144,slide)
	for slot: int in [1,2]:
		var part: float = .54 if slot==1 else .46
		actor.desk_pose.rotate_joint(rig,motion.bones[slot],Vector3(lean,turn,.07*side*(1.-slide))*part*weight)
	var look: float = side*lerpf(.27,-.41,slide)
	for slot: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,motion.bones[slot],Vector3(-.185,look*.5,0.)*weight)

func fingertip(actor: Actor, index: int) -> Vector3:
	var id: int = actor.fingers.bones[index*15+5]
	return rig.to_global(rig.get_bone_global_pose(id)*(PAD*Vector3(side,1.,1.)))

func pose_hand(actor: Actor) -> void:
	if reach<=0.:
		return
	var i: int = 1 if side>0. else 0
	var slot: int = 12+7*i
	var rotations: Array[Quaternion] = []
	for j: int in range(slot-2,slot+1):
		rotations.append(rig.get_bone_pose_rotation(motion.bones[j]))
	# Line up the middle finger first. The other fingers close successively
	# against the vertical brass edge, with the thumb outside the recess.
	for d: int in 5:
		var close: float = smoothstep(.07*d,.95,grip)
		var fingers: Vector4 = Vector4(4.+d,7.+d,4.,(d-1.5)*1.65)
		fingers += close*Vector4(5.,11.+d,6.,0.)
		if d==4:
			fingers = Vector4(12.,14.,7.,11.-5.*close)
		actor.fingers.set_digit(i,d,fingers,reach,3.*close)
	var wrist: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[slot])
	var pad: Vector3 = wrist.affine_inverse()*fingertip(actor,i)*rig.global_basis.get_scale()
	var finger: Vector3 = Vector3(side*lerpf(-.68,.35,slide),-.41,-1.).normalized()
	var dorsal: Vector3 = Vector3(side,.17,0.).slide(finger).normalized()
	var palm: Basis = Basis(finger*side,dorsal,(finger*side).cross(dorsal))
	# Bring the elbow forward around the waist before crossing the body.
	# Once the stile has passed the centre, let it settle near her side.
	var cross_body: float = 1.-smoothstep(.22,.93,slide)
	var pole: Vector3 = Vector3(side,-.85+.64*cross_body,.30-.99*cross_body)
	var aim: Vector3 = to_local(handle())+Vector3(side*.036,.012,.039)*(1.-grip)
	var desired: Transform3D = supported_hand(slot,Transform3D(palm,aim-palm*pad),pad,pole)
	arm(slot,desired.origin,desired.basis,pole)
	for j: int in 3:
		var id: int = motion.bones[slot-2+j]
		rig.set_bone_pose_rotation(id,rotations[j].slerp(rig.get_bone_pose_rotation(id),reach))
	error = fingertip(actor,i).distance_to(handle())
	contact = not blocked and not interrupted and grip>.999 and error<.004
	if contact:
		wait = 0.
		dragged.emit(progress)
