extends Node3D
## Chair and diary poses share the same elbow geometry and wrist limits.
const Actor = preload("res://liya.gd")
const Joint = preload("res://joint_rotation.gd")
var rig: Skeleton3D
var motion: Actor.Motion
var reach_error: float = 0.

func joint(slot: int) -> Vector3:
	return to_local(rig.to_global(rig.get_bone_global_pose(motion.bones[slot]).origin))

# Solve around the contact point. The wrist can move while the fingers retain
# their grip. The thumb side, hinge line and wrist all use the same arm frame.
func wrist_frame(shoulder: Vector3, elbow: Vector3, wrist: Vector3, hand: Basis, side: float) -> Basis:
	var arm_axis: Vector3 = (wrist-elbow).normalized()
	var upper: Vector3 = (elbow-shoulder).normalized()
	var outward: Vector3 = side*upper.cross(arm_axis).normalized()
	var finger: Vector3 = side*hand.x
	var dorsal: Vector3 = Quaternion(finger,arm_axis)*hand.y
	var twist: float = outward.signed_angle_to(dorsal,arm_axis)
	dorsal = outward.rotated(arm_axis,clampf(twist,-1.39,1.39))
	var little: Vector3 = (arm_axis*side).cross(dorsal)
	var pitch: float = atan2(finger.dot(dorsal),finger.dot(arm_axis))
	var yaw: float = asin(clampf(finger.dot(little),-1.,1.))
	var flex: float = clampf(pitch,-.535,.48)
	var spread: float = clampf(yaw,-.315,.315)
	var forward: Vector3 = (arm_axis*cos(flex)+dorsal*sin(flex))*cos(spread)+little*sin(spread)
	return Basis(Quaternion(arm_axis,forward))*Basis(side*arm_axis,dorsal,little)

func supported_hand(slot: int, goal: Transform3D, pivot: Vector3, pole: Vector3) -> Transform3D:
	var shoulder: Vector3 = joint(slot-2)
	var side: float = -1. if slot==12 else 1.
	var anchor: Vector3 = goal*pivot
	var upper: float = shoulder.distance_to(joint(slot-1))
	var lower: float = joint(slot-1).distance_to(joint(slot))
	var wrist: Vector3 = goal.origin
	var hand: Basis = goal.basis
	# Match Motion.solve's elbow circle, accounting for the offset to the pad.
	for iteration: int in 8:
		var line: Vector3 = wrist-shoulder
		var length: float = clampf(line.length(),absf(upper-lower)+.002,upper+lower-.00012)
		var axis: Vector3 = line.normalized()
		var along: float = (upper*upper-lower*lower+length*length)/(2.*length)
		var elbow: Vector3 = shoulder+axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,upper*upper-along*along))
		var allowed: Basis = wrist_frame(shoulder,elbow,wrist,goal.basis,side)
		if pivot.is_zero_approx() or hand.is_equal_approx(allowed):
			hand = allowed
			wrist = anchor-hand*pivot
			break
		hand = hand.slerp(allowed,.65)
		wrist = anchor-hand*pivot
	return Transform3D(hand,wrist)

func arm(slot: int, wrist: Vector3, palm: Basis, pole: Vector3) -> void:
	var a: int = motion.bones[slot-2]
	var b: int = motion.bones[slot-1]
	var c: int = motion.bones[slot]
	motion.solve(a,b,c,rig.to_local(to_global(wrist)),pole,1.)
	# Keep the elbow as a hinge. Assign axial rotation to the forearm rather
	# than inheriting arbitrary upper-arm twist from the seated clip.
	var u: Vector3 = (joint(slot-1)-joint(slot-2)).normalized()
	var v: Vector3 = (joint(slot)-joint(slot-1)).normalized()
	var s: float = -1. if slot==12 else 1.
	var normal: Vector3 = u.cross(v).normalized()*s
	var hinge: Basis = Basis(u*s,normal,u.cross(normal)*s)
	var lower: Transform3D = rig.get_bone_global_pose(b)
	Joint.apply(rig,a,Transform3D(hinge,Vector3.ZERO))
	Joint.apply(rig,b,lower)
	motion.align_forearm(b,c,palm,1.)
	Joint.apply(rig,c,Transform3D(palm,Vector3.ZERO))
	reach_error = maxf(reach_error,joint(slot).distance_to(wrist))
