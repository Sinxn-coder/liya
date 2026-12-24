extends RefCounted

var walking_time: float = 0
var amount: float = 0
var reach: float = 0
var gesture: int = 0
var last: int = 0
var elapsed: float = 0
var active_time: float = 0
var next_time: float = 1.55
var diagnostic: bool = "--legs" in OS.get_cmdline_user_args()

func apply(dt: float, rig: Skeleton3D, motion: RefCounted, blocked: bool) -> void:
	var walking: bool = motion.state=="walk" and not blocked
	amount = move_toward(amount,1.0 if walking else 0.0,dt*3.8)
	if walking:
		walking_time += dt
	if blocked:
		reach = 0
		gesture = 0
		return
	if walking and walking_time>=next_time and gesture==0:
		last = last%3+1
		gesture = last
		elapsed = 0
		active_time = [0.0,2.48,2.12,1.77][gesture]
		# Keep the first two gestures visible in the short walking review.
		var pause: float = 3.35 if walking_time<2.0 else 5.1+2.25*sin(walking_time*1.73)
		next_time = walking_time+active_time+pause
		if diagnostic:
			print("GESTURE ",gesture," walking ",walking_time)
	if gesture>0:
		elapsed += dt
		reach = smoothstep(0,.68,elapsed)*smoothstep(active_time,active_time-.62,elapsed)
		if elapsed>=active_time:
			gesture = 0
			reach = 0
	for i: int in 2:
		var side: float = -1 if i==0 else 1
		var slot: int = 12+7*i
		var wrist: int = motion.bones[slot]
		var upper: int = motion.bones[slot-2]
		var elbow: int = motion.bones[slot-1]
		var phase: float = motion.phase*TAU+i*PI
		if amount>0:
			# Move the upper arm away from the thigh before the wrist swings by.
			var arm: Transform3D = rig.get_bone_global_pose(upper)
			var sway: float = .112+.046*cos(phase-.37)+.019*sin(walking_time*1.8)
			arm.basis = Basis(Vector3.BACK,side*sway*amount)*arm.basis
			preload("res://joint_rotation.gd").apply(rig,upper,arm)
			var flex: float = .085+.058*sin(phase+.32)
			var forearm: Transform3D = rig.get_bone_global_pose(elbow)
			forearm.basis = Basis(Vector3.RIGHT,flex*amount)*forearm.basis
			preload("res://joint_rotation.gd").apply(rig,elbow,forearm)
			var lag: Quaternion = Quaternion.from_euler(Vector3(.063*sin(phase-.56),side*.039*cos(phase),.053*side*sin(phase-.7))*amount)
			rig.set_bone_pose_rotation(wrist,rig.get_bone_pose_rotation(wrist)*lag)
		if gesture==0 or (gesture==3 and i==0):
			continue
		var t: float = elapsed/active_time
		var chest: Vector3 = rig.get_bone_global_pose(motion.bones[2]).origin
		var meet: Vector3 = chest+Vector3(.018*sin(t*PI),.004+.009*sin(phase*2),-.226)
		var target: Vector3 = meet+Vector3(.087*side,.018*side,.017*side)
		var direction: Vector3 = Vector3(-side,.15*side,-.24)
		var palm: Vector3 = Vector3(0,side,-.2)
		if gesture==2:
			# Right fingertips sweep back across the left sleeve.
			var tug: float = smoothstep(.32,.54,t)*smoothstep(.74,.54,t)
			target = meet+Vector3(-.029,.028,.027) if i==0 else meet+Vector3(.035-.048*tug,.082,-.019)
			direction = Vector3(1,.3,-.33) if i==0 else Vector3(-1,-.36,.18)
			palm = Vector3(0,side,-.18)
		elif gesture==3:
			target = chest+Vector3(.135,.137,.0)
			direction = Vector3(-.23,.96,-.16)
			palm = Vector3(0,0,1)
		var w: float = reach if i==0 else smoothstep(0,.98,reach)
		var from: Vector3 = rig.get_bone_global_pose(wrist).origin
		var arc: Vector3 = Vector3(.086*side,.0,-.081)*sin(w*PI)
		var path: Vector3 = from.lerp(target,w)+arc
		motion.solve(upper,elbow,wrist,path,Vector3(side*.68,-1,.35),smoothstep(0,.35,w))
		var hand: Transform3D = rig.get_bone_global_pose(wrist)
		var x: Vector3 = direction.normalized()*side
		var y: Vector3 = palm.slide(x).normalized()
		hand.basis = hand.basis.orthonormalized().slerp(Basis(x,y,x.cross(y)),w)
		preload("res://joint_rotation.gd").apply(rig,wrist,hand)
		for digit: int in 4:
			for joint: int in 3:
				var idx: int = motion.bones[21+i*16+digit*3+joint]
				var curl: float = (.18+.067*digit)*[.75,1.0,.64][joint]
				if gesture==2 and i==1:
					curl *= 1.36
				rig.set_bone_pose_rotation(idx,rig.get_bone_pose_rotation(idx).slerp(Quaternion(Vector3.BACK,-side*curl),w))
