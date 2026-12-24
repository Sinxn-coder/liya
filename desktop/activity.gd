extends RefCounted

var name: String
var point: Vector3
var facing: Vector3
var clip: String
var hand_target: Vector3
var clearance: float
var duration: float
var interruptible: bool = true
var phase: String = "approach"
var elapsed: float = 0
var applied: bool = false
var expected: float = 0
var prop: Node3D
var origin: Vector3
var offset: Vector3

func bind(slot: Dictionary) -> void:
	prop = slot.object
	origin = prop.global_position
	hand_target = slot.hand
	facing = slot.facing
	clip = slot.clip
	duration = slot.duration

func manipulate(motion: RefCounted, rig: Skeleton3D) -> void:
	var lift := smoothstep(.96,1.81,elapsed)*smoothstep(3.33,2.39,elapsed)
	var weight := smoothstep(.07,.52,elapsed)*smoothstep(duration,3.72,elapsed)
	var approach: float = 1.0-smoothstep(.49,.76,elapsed)*smoothstep(3.69,3.41,elapsed)
	var target: Vector3 = hand_target+Vector3(-.104,.211,.188)*lift+Vector3(.057,.014,-.006)*approach
	# Sweep past the outside of the loop before rotating the palm.
	target += Vector3(.065,.018,.047)*approach*smoothstep(.995,.62,weight)
	var spine := rig.find_bone("J_Bip_C_Spine")
	var pose := rig.get_bone_global_pose(spine)
	pose.basis = Basis(Vector3.RIGHT,-.55*weight*(1-.87*lift))*pose.basis
	preload("res://joint_rotation.gd").apply(rig,spine,pose)
	motion.reach(target,weight,not motion.enhanced)
	var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("J_Bip_R_Hand")).origin)
	if not applied and elapsed>=.78:
		var gap := wrist.distance_to(hand_target)
		if gap>.023:
			print("MISSED ",name," gap ",gap," wrist ",wrist," target ",target," root ",rig.global_position," shoulder ",rig.to_global(rig.get_bone_global_pose(rig.find_bone("J_Bip_R_UpperArm")).origin))
			phase = "blocked"
			return
		applied = true
		interruptible = false
		offset = origin-wrist
		print("GRASP ",name," gap ",gap)
	if applied and not interruptible:
		prop.global_position = wrist+offset
		if elapsed>=3.4:
			print("RELEASE ",name," gap ",prop.global_position.distance_to(origin))
			prop.global_position = origin
			interruptible = true

func _init(label: String, goal: Vector3) -> void:
	name = label
	point = goal
	clearance = 0.18
	facing = Vector3.ZERO
	clip = "rest"
	duration = 0
	match label:
		"Sofa":
			facing = Vector3.RIGHT
			clip = "sit"
			duration = 1.3
		"Screen":
			facing = Vector3.FORWARD
			clip = "reach"
			duration = 3.68
			hand_target = Vector3(-0.85,1.15,-3.74)
		"Desk":
			facing = Vector3.BACK
			clip = "sit"
			duration = 1.3
		"Reading":
			facing = Vector3.RIGHT
		"Kitchen":
			facing = Vector3.FORWARD

func advance(dt: float, gap: float, aligned: bool, stopped: bool, door: StaticBody3D) -> void:
	if phase=="approach" and gap<clearance and stopped:
		phase = "align"
	if phase=="align" and aligned:
		phase = "perform"
		expected = 0 if door.position.x>1 else 2.4
	if phase!="perform":
		return
	elapsed += dt
	if name=="Screen" and elapsed>=0.73 and not applied:
		applied = true
		interruptible = false
	if name=="Screen" and applied:
		door.position.x = move_toward(door.position.x,expected,dt*1.02)
	if elapsed>=duration:
		interruptible = true
		phase = "complete" if name!="Screen" or absf(door.position.x-expected)<0.04 else "blocked"
