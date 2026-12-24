extends RefCounted

# Angles are proximal, middle, distal and lateral in degrees.
# The thumb uses opposition at its base and flexion at the other joints.
const DIGITS: Array[String] = ["Index","Middle","Ring","Little","Thumb"]
const PRESETS: Array[String] = ["open","fan","fist","point","pinch","peace","relax"]
var rig: Skeleton3D
var poses: Dictionary
var bones: Array[int] = []
var angles: Array[Vector4] = []
var cup: Vector2 = Vector2.ZERO
var selection: int = -1
var blend: float = 0.0
var hold: float = 0.0
var time: float = 0.0
var palms: Array[int] = []
var metacarpals: Array[int] = []
var clench: float = -1.0
var clasp_time: float = -1.0

func _init(skeleton: Skeleton3D) -> void:
	rig = skeleton
	poses = JSON.parse_string(FileAccess.get_file_as_string("res://finger_poses.json"))
	for side: String in ["L","R"]:
		palms.append(rig.find_bone("J_Bip_"+side+"_Midcarpal"))
		for digit: String in DIGITS:
			if digit!="Thumb":
				metacarpals.append(rig.find_bone("J_Bip_"+side+"_"+digit+"Metacarpal"))
			for joint: int in range(1,4):
				var idx: int = rig.find_bone("J_Bip_"+side+"_"+digit+str(joint))
				assert(idx>=0)
				bones.append(idx)
			angles.append(Vector4.ZERO)

func next_pose() -> String:
	clasp_time = -1
	clench = -1
	selection = (selection+1)%PRESETS.size()
	hold = 3.2
	return PRESETS[selection]

func reset_palms() -> void:
	for bone: int in metacarpals:
		if bone>=0:
			rig.reset_bone_pose(bone)
	for palm: int in palms:
		if palm>=0:
			rig.reset_bone_pose(palm)

func grip_arch(side: int, strength: float, narrow: bool) -> void:
	var s: float = 1 if side==0 else -1
	for d: int in 4:
		var joint := metacarpals[side*4+d]
		if joint<0:
			continue
		var angle: float = [.016,.038,.095,.157][d]*strength
		var fan: float = [.035,.01,-.02,-.051][d]*strength
		rig.set_bone_pose_rotation(joint,Quaternion.from_euler(Vector3(-angle*.37,fan,angle*(1. if narrow else .74))*s))
	flex_palm(side,.044,-.034,strength)

func exercise() -> void:
	clasp_time = -1
	selection = PRESETS.find("open")
	clench = 0
	hold = 5.4

func clasp() -> void:
	clench = -1
	selection = PRESETS.find("open")
	clasp_time = 0
	hold = 7.7

func interlace(side: int, motion: RefCounted, weight: float) -> void:
	var s: float = -1 if side==0 else 1
	var t: float = clasp_time
	var join: float = smoothstep(.6,1.68,t)*smoothstep(7.1,6.02,t)
	var wrap: float = smoothstep(1.6,2.24,t)*smoothstep(6.1,5.46,t)
	var stretch: float = smoothstep(2.45,3.58,t)*smoothstep(5.34,4.31,t)
	var roll := Basis(Vector3.RIGHT,-.96*stretch)
	var slot: int = 12+7*side
	var wrist: int = motion.bones[slot]
	var center: Vector3 = (rig.get_bone_global_pose(motion.bones[10]).origin+rig.get_bone_global_pose(motion.bones[17]).origin)*.5
	var shoulder := rig.get_bone_global_pose(motion.bones[slot-2]).origin
	var elbow := rig.get_bone_global_pose(motion.bones[slot-1]).origin
	var span := shoulder.distance_to(elbow)+elbow.distance_to(rig.get_bone_global_pose(wrist).origin)
	center += Vector3(.003*sin(t*2),-.108+.089*stretch+.004*cos(t*2.5),lerpf(-.252,-span*.94,stretch))
	var dest := center+roll*Vector3(s*lerpf(.171,.082,join),s*.0085,0)
	var start := rig.get_bone_global_pose(wrist)
	motion.solve(motion.bones[slot-2],motion.bones[slot-1],wrist,start.origin.lerp(dest,weight),Vector3(s*.56,-1,.18),weight)
	var yaw: float = lerpf(.41,.78,join)
	var palm := roll*Basis(Vector3(-sin(yaw),0,-s*cos(yaw)),Vector3(s*cos(yaw),0,-sin(yaw)),Vector3.DOWN)
	motion.align_forearm(motion.bones[slot-1],wrist,palm,weight)
	var hand := rig.get_bone_global_pose(wrist)
	hand.basis = start.basis.orthonormalized().slerp(palm,weight)
	preload("res://joint_rotation.gd").apply(rig,wrist,hand)
	for digit: int in 4:
		var fan: float = [24.,8.,-10.,-25.][digit]
		var bend: float = smoothstep(.035*digit,1.,wrap)
		var angles_now := Vector4(-6+2*bend,6+[16,17,19,23][digit]*bend,4+[14,17,22,26][digit]*bend,fan)
		set_digit(side,digit,angles_now,weight,0)
		# Ease the lateral spread back toward parallel beyond the knuckles.
		var middle: int = bones[(side*5+digit)*3+1]
		var correction := Quaternion(Vector3.UP,-s*deg_to_rad(fan)*.2*weight)
		rig.set_bone_pose_rotation(middle,correction*rig.get_bone_pose_rotation(middle))
	set_digit(side,4,Vector4(5+13*wrap,6+12*wrap,4+10*wrap,1+wrap*(4-9*side)),weight,0)

func flex_palm(side: int, flex: float, deviation: float, weight: float) -> void:
	var bone: int = palms[side]
	if bone<0:
		return
	var sign_x: float = 1 if side==0 else -1
	var tilt := Vector3(0,clampf(deviation,-.18,.18),clampf(flex,-.34,.42))
	var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone,rest*Quaternion.from_euler(tilt*sign_x*weight))

func squeeze(side: int, amount: float) -> void:
	var t: float = clench-.16*side
	var cycle: float = t if t<2.62 else t-2.0
	var pressure: float = smoothstep(.65,1.26,cycle)*smoothstep(2.27,1.68,cycle)
	flex_palm(side,-.14*pressure+.07*sin(t*3),.08*sin(t*2.4),amount)
	for digit: int in 5:
		var start: Array = poses.open[digit]
		var end: Array = poses.fist[digit]
		var pose := Vector4.ZERO
		for joint: int in 4:
			var delay: float = .32 if digit==4 else .037*(3-digit)
			var close: float = .65+delay+[.052,0,.08,0][joint]
			var release: float = 1.51+(.0 if digit==4 else .16+.032*digit)+.025*joint
			var w := smoothstep(close,close+.42,cycle)*smoothstep(release+.44,release,cycle)
			pose[joint] = lerpf(start[joint],end[joint],w)
		angles[side*5+digit] = pose
		set_digit(side,digit,pose,amount,pressure*16)

func set_digit(side: int, digit: int, values: Vector4, weight: float, palm: float) -> void:
	var sign_x: float = 1.0 if side==0 else -1.0
	var thumb: bool = digit==4
	var slot: int = side*5+digit
	var target: Vector4 = values.clamp(Vector4(-10,0,0,-25),Vector4(86,105,75,55 if thumb else 24))
	for joint: int in 3:
		var idx: int = bones[slot*3+joint]
		var curl: float = deg_to_rad(target[joint])*sign_x
		var rotation: Quaternion = Quaternion(Vector3.BACK,curl)
		if thumb:
			rotation = Quaternion(Vector3.UP,curl)*Quaternion(Vector3.BACK,curl*(1.35 if joint==0 else .33))
		if joint==0:
			var cup_angle: float = palm*float([0.0,.08,.48,1.0,0.0][digit])
			var twist: float = -target.x*.48 if thumb else -cup_angle
			rotation = Quaternion(Vector3.RIGHT,deg_to_rad(twist)*sign_x)*Quaternion(Vector3.UP,-deg_to_rad(target.w)*sign_x)*rotation
		var base: Quaternion = rig.get_bone_rest(idx).basis.get_rotation_quaternion()
		var result := (base*rotation).normalized()
		if thumb and target.x>20:
			# Swing the thumb pad around the index knuckle before crossing the fingers.
			var opposition: float = smoothstep(20,33,target.x)
			result = result.slerp(thumb_fold(side,joint),opposition)
		rig.set_bone_pose_rotation(idx,rig.get_bone_pose_rotation(idx).slerp(result,weight))

func thumb_fold(side: int, segment: int) -> Quaternion:
	var mirror: float = -1 if side==0 else 1
	var path: Array[Vector3] = [Vector3(.040*mirror,-.019,-.016),Vector3(.019*mirror,-.012,.018),Vector3(.004*mirror,.002,.020)]
	var parent := Quaternion.IDENTITY
	for j: int in range(segment+1):
		var idx: int = bones[(side*5+4)*3+j]
		var axis: Vector3 = rig.get_bone_rest(idx).origin
		if j<2:
			axis = rig.get_bone_rest(bones[(side*5+4)*3+j+1]).origin
		var local := Quaternion(axis.normalized(),parent.inverse()*path[j].normalized())
		if j==segment:
			return local
		parent = parent*local
	return Quaternion.IDENTITY

func shape(side: int, label: String, weight: float, dt: float, ripple: float = 0.0) -> void:
	var data: Array = poses[label]
	cup[side] = lerpf(cup[side],float(data[5]),1-exp(-dt*15))
	if label=="fist":
		flex_palm(side,-.12,0,weight)
	elif label in ["fan","point","peace"]:
		flex_palm(side,-.065,.045*sin(time*1.9+side),weight)
	for digit: int in 5:
		var row: Array = data[digit]
		var goal: Vector4 = Vector4(row[0],row[1],row[2],row[3])
		var slot: int = side*5+digit
		var pulse: float = ripple*sin(time*5.2-.54*digit+side*.48)
		goal += Vector4(pulse,pulse*.8,pulse*.44,pulse*.35)
		var speed: float = 22.0-digit*1.6
		if label=="fist":
			speed = 9 if digit==4 else 14+digit*2
		angles[slot] = angles[slot].lerp(goal,1-exp(-dt*speed))
		var strength: float = weight
		if label in ["pull","cup"]:
			strength = smoothstep(.12+absf(digit-3)*.08,.91,weight)
		set_digit(side,digit,angles[slot],strength,cup[side])

# Keep the wrist target separate from the palm rotation. Roll around the
# elbow-wrist line so pronation doesn't move the wrist out of contact.
func present(side: int, motion: RefCounted, weight: float) -> void:
	var sign_x: float = 1.0 if side==0 else -1.0
	var prefix: String = "J_Bip_"+("L" if side==0 else "R")+"_"
	var arm: int = rig.find_bone(prefix+"UpperArm")
	var forearm: int = rig.find_bone(prefix+"LowerArm")
	var hand: int = rig.find_bone(prefix+"Hand")
	var shoulder: Vector3 = rig.get_bone_global_pose(arm).origin
	var phase: float = time*2.15+side*.58
	var dest: Vector3 = shoulder+Vector3(-sign_x*(.052+.009*sin(phase)),.012+.013*cos(phase),-.283)
	motion.solve(arm,forearm,hand,dest,Vector3(-sign_x*.4,-1,.12),weight)
	var elbow: Transform3D = rig.get_bone_global_pose(forearm)
	var wrist: Transform3D = rig.get_bone_global_pose(hand)
	var axis: Vector3 = (wrist.origin-elbow.origin).normalized()
	var start: Quaternion = wrist.basis.orthonormalized().get_rotation_quaternion()
	var palm: Basis = Basis(Vector3.DOWN*sign_x,Vector3.BACK,Vector3.LEFT*sign_x)
	var sweep: float = .19*sin(phase)+(.22 if selection==4 else .0)
	palm = Basis(Vector3.UP,sign_x*sweep)*Basis(Vector3.RIGHT,-.1+.09*cos(phase))*Basis(Vector3.BACK,sign_x*.08*sin(phase))*palm
	var goal: Quaternion = palm.get_rotation_quaternion()
	var delta: Quaternion = goal*start.inverse()
	var twist: float = wrapf(2*atan2(Vector3(delta.x,delta.y,delta.z).dot(axis),delta.w),-PI,PI)
	elbow.basis = Basis(axis,clampf(twist*.65,-1.1,1.1)*weight)*elbow.basis
	preload("res://joint_rotation.gd").apply(rig,forearm,elbow)
	wrist.basis = Basis(start.slerp(goal,weight))
	preload("res://joint_rotation.gd").apply(rig,hand,wrist)

func cup_palm(weight: float) -> void:
	var hand: int = rig.find_bone("J_Bip_R_Hand")
	var pose: Transform3D = rig.get_bone_global_pose(hand)
	var target: Basis = Basis(Vector3.FORWARD,Vector3.RIGHT,Vector3.DOWN)
	pose.basis = pose.basis.orthonormalized().slerp(target,smoothstep(0,.8,weight))
	preload("res://joint_rotation.gd").apply(rig,hand,pose)

func update(dt: float, clip: String, desk: float, grasp: float, holding_cup: bool, motion: RefCounted) -> void:
	time += dt
	hold = maxf(0,hold-dt)
	if clench>=0:
		clench = clench+dt if hold>0 else -1
	var manual_pose: bool = hold>0 and desk<.01 and grasp==0 and clip in ["rest","wait","talk"]
	if clasp_time>=0:
		clasp_time += dt
		if not manual_pose:
			hold = 0
	blend = move_toward(blend,1.0 if manual_pose else 0.0,dt*(2.2 if manual_pose else 3.0))
	if blend==0 and not manual_pose:
		clasp_time = -1
	for side: int in 2:
		if side==1 and grasp>0:

			shape(side,"cup" if holding_cup else "pull",grasp,dt)
		elif blend>0 and selection>=0:
			var amount: float = smoothstep(0,1,blend)*(1-desk)
			if clasp_time>=0:
				interlace(side,motion,amount)
				continue
			present(side,motion,amount)
			if clench>=0:
				squeeze(side,amount)
			else:
				shape(side,PRESETS[selection],amount,dt)
		elif clip=="hello" and side==1:
			var wave: float = smoothstep(.18,.71,motion.timer)*smoothstep(2.4,1.77,motion.timer)
			shape(side,"open",.92,dt,.48)
			for digit: int in 5:
				var fan: Vector4 = [Vector4(1,6,2,10),Vector4(2,4,2,3),Vector4(3,8,4,-4),Vector4(6,11,5,-12),Vector4(10,8,5,12)][digit]
				fan.y += 2.5*sin(8.*motion.timer-.34*digit)
				set_digit(1,digit,fan,wave,2.)
		else:
			var rest: float = .45 if clip in ["wait","rest"] and not motion.folded else .0
			shape(side,"relax",rest*(1-desk),dt,3.6)
