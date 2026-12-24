extends "res://seated_rig.gd"
## Operate the horizontal lever from a planted stance outside the swing.
## The two handles share the spindle in tools/bedroom.py.
const INSIDE: Vector3 = Vector3(.398,0.,-2.328)
const OUTSIDE: Vector3 = Vector3(.886,0.,-3.026)
const GRIP: float = .74
const PRESS: float = .23
const SWING: float = 1.98
const PULL_ARC: float = .14
const PUSH_ARC: float = .072
const PAD: Vector3 = Vector3(.012,0.,0.)
var active: bool
var outside: bool
var lever: MeshInstance3D
var elapsed: float
var waiting: float
var reach: float
var curl: float
var pressure: float
var caught: bool
var failed: bool
var error: float
var target: Vector3
var released: bool
var release_time: float
var normal: Vector3
var grip_pose: Array[Quaternion] = []
var clear_edge: bool

func begin(actor: Actor, handle: MeshInstance3D, from_hall: bool) -> void:
	rig = actor.rig
	motion = actor.motion
	lever = handle
	outside = from_hall
	elapsed = 0.
	waiting = 0.
	pressure = 0.
	caught = false
	clear_edge = false
	grip_pose.clear()
	failed = false
	released = false
	release_time = 0.
	error = INF
	active = true
	track_handle()

func track_handle() -> void:
	# Centre the middle finger pad on the upper surface, following both
	# the lever's local rotation and the parent hinge's world rotation.
	var side: float = -1. if outside else 1.
	normal = lever.global_basis.z*side
	target = lever.to_global(Vector3(.045,.017,.073*side))

func release(swing_step: float = 0.) -> void:
	if not released:
		released = true
		clear_edge = not outside and caught and swing_step>0.
		release_time = swing_step

func swing_angle(time: float, stop: float) -> float:
	# Integrate a short push followed by friction. Peak speed is at
	# release, so the leaf can only lose speed after leaving her hand.
	var arc: float = PUSH_ARC if outside else PULL_ARC
	# Match the speed of the accelerating grip to a coast that slows
	# gently at first, then comes to rest at the stop.
	var let_go: float = 3.*arc/(2.*stop+arc)
	var t: float = minf(time/SWING,1.)
	if t<let_go:
		return arc*(t/let_go)*(t/let_go)
	var u: float = (t-let_go)/(1.-let_go)
	return lerpf(arc,stop,u*(4.-u*u*u)/3.)

func advance(dt: float) -> void:
	if not released:
		if elapsed<GRIP:
			elapsed = minf(GRIP,elapsed+dt)
		elif caught:
			elapsed += dt
		else:
			waiting += dt
			if waiting>.40:
				failed = true
				release()
	if released:
		release_time += dt
		if release_time>=.65:
			active = false
	reach = smoothstep(.04,.60,elapsed)*(1.-smoothstep(0.,.62,release_time))
	curl = smoothstep(.47,GRIP,elapsed)*(1.-smoothstep(0.,.17,release_time))
	pressure = smoothstep(GRIP,GRIP+PRESS,elapsed)*(1.-smoothstep(.0,.21,release_time))

func torso(actor: Actor) -> void:
	var effort: float = smoothstep(.0,.56,elapsed)*(1.-smoothstep(.07,.65,release_time))
	var pull: float = smoothstep(GRIP+PRESS,GRIP+PRESS+.78,elapsed)
	var turn: float = .16 if outside else lerpf(.18,-.31,pull)
	var lean: float = -.265 if outside else lerpf(-.253,-.122,pull)
	for i: int in [1,2,3]:
		var share: float = [.47,.34,.19][i-1]
		actor.desk_pose.rotate_joint(rig,motion.bones[i],Vector3(lean,turn,-.084)*share*effort)
	for i: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,motion.bones[i],Vector3(-.17,.19*turn,.012)*effort)

func pose_hand(actor: Actor) -> void:
	if reach<=0.:
		return
	var saved: Array[Quaternion] = []
	for slot: int in [17,18,19]:
		saved.append(rig.get_bone_pose_rotation(motion.bones[slot]))
	for d: int in 5:
		var fold: float = smoothstep(.05*d,1.,curl)
		var angles: Vector4 = Vector4(6.+d,10.,6.,(d-1.5)*2.)
		angles = angles.lerp(Vector4(21.+d*2.,64.+d,37.,0.),fold)
		if d==4:
			angles = Vector4(11.,13.,7.,7.).lerp(Vector4(24.,27.,15.,29.),fold)
		actor.fingers.set_digit(1,d,angles,reach,2.*fold)
	if released and not grip_pose.is_empty():
		# Keep the last solved bend plane when the lever leaves the hand.
		# A fresh solve here can flip the elbow as the door swings past.
		var relax: float = smoothstep(0.,.62,release_time)
		for i: int in 3:
			rig.set_bone_pose_rotation(motion.bones[17+i],grip_pose[i].slerp(saved[i],relax))
		if clear_edge:
			# Guide the whole arm clear of the latch edge, then settle it
			# at her side. The fingers are no longer tied to the door.
			var t: float = clampf(release_time/.22,0.,1.)
			var sweep: float = .363*t*(2.-t)*(1.-smoothstep(.14,.46,release_time))
			var tuck: float = .392*smoothstep(0.,.20,release_time)*(1.-smoothstep(.224,.54,release_time))
			var axes: Basis = rig.global_basis.orthonormalized().transposed()
			var lift: Basis = Basis(axes*Vector3.RIGHT,-sweep)*Basis(axes*Vector3.BACK,-tuck)
			var upper: int = motion.bones[17]
			Joint.apply(rig,upper,Transform3D(lift*rig.get_bone_global_pose(upper).basis,Vector3.ZERO))
		return
	track_handle()
	var middle: int = actor.fingers.bones[18]
	var point: Vector3 = rig.to_global(rig.get_bone_global_pose(middle)*PAD)
	var wrist: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[19])
	var pad: Vector3 = wrist.affine_inverse()*point*rig.global_basis.get_scale()
	var forward: Vector3 = global_basis.inverse()*(-normal)
	var finger: Vector3 = (forward+Vector3(0.,-.12,-.71)).normalized()
	var dorsal: Vector3 = Vector3.UP.slide(finger).normalized()
	var palm: Basis = Basis(finger,dorsal,finger.cross(dorsal))
	var pole: Vector3 = Vector3(.62,-.92,.56)
	var offset: Vector3 = normal*.041+Vector3.UP*.036
	var anchor: Vector3 = to_local(target+offset*(1.-curl))
	var goal: Transform3D = supported_hand(19,Transform3D(palm,anchor-palm*pad),pad,pole)
	arm(19,goal.origin,goal.basis,pole)
	grip_pose.clear()
	for i: int in 3:
		var bone: int = motion.bones[17+i]
		grip_pose.append(saved[i].slerp(rig.get_bone_pose_rotation(bone),reach))
		rig.set_bone_pose_rotation(bone,grip_pose[i])
	error = rig.to_global(rig.get_bone_global_pose(middle)*PAD).distance_to(target)
	if not released and curl>.999 and error<.005:
		caught = true
