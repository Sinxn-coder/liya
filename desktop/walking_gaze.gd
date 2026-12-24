extends RefCounted

var weight: float = 0
var eyes: Vector2 = Vector2.ZERO
var focus: Vector2 = Vector2.ZERO
var look: Vector2 = Vector2.ZERO
var remaining: float = 1.1
var scanning: bool = false
var random: RandomNumberGenerator = RandomNumberGenerator.new()
var review: bool = "--hair-review" in OS.get_cmdline_user_args()
var lean_weight: float = 0

func align_torso(dt: float, rig: Skeleton3D, motion: RefCounted, speed: float, stride: bool) -> void:
	lean_weight = move_toward(lean_weight,1.0 if stride else 0.0,dt*3.8)
	if lean_weight<=0:
		return
	var pelvis: Vector3 = rig.get_bone_global_pose(motion.bones[0]).origin
	var base: Vector3 = rig.get_bone_global_pose(motion.bones[1]).origin
	var neck: Vector3 = rig.get_bone_global_pose(motion.bones[4]).origin
	var lean: float = atan2(neck.z-pelvis.z,neck.y-pelvis.y)
	var desired: float = -.043-.051*smoothstep(.5,2.7,speed)
	var change: float = clampf((desired-lean)*(neck.y-pelvis.y)/maxf(.1,neck.y-base.y),-.53,.35)
	var amount: float = smoothstep(0,1,lean_weight)
	for j: int in 3:
		var joint: int = motion.bones[j+1]
		var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.get_rotation_quaternion()
		var share: float = [.65,.25,.1][j]
		var turn: Quaternion = Quaternion(Vector3.RIGHT,change*share*amount)
		rig.set_bone_pose_rotation(joint,(parent.inverse()*turn*parent*rig.get_bone_pose_rotation(joint)).normalized())
	if review and Engine.get_physics_frames()%30==0:
		var after: Vector3 = rig.get_bone_global_pose(motion.bones[4]).origin-pelvis
		print("TORSO ",rad_to_deg(lean)," to ",rad_to_deg(atan2(after.z,after.y)))

func _init() -> void:
	random.seed = 82741

func apply(dt: float, rig: Skeleton3D, motion: RefCounted, walking: bool, turn: float, nod: float, tilt: float) -> void:
	weight = move_toward(weight,1.0 if walking else 0.0,dt*3.7)
	if weight<=0:
		eyes = Vector2.ZERO
		look = Vector2.ZERO
		return
	remaining -= dt
	if remaining<=0:
		scanning = not scanning
		if scanning:
			var side: float = -1.0 if random.randf()<.5 else 1.0
			focus = Vector2(random.randf_range(-.085,.12),side*random.randf_range(.19,.44))
			remaining = random.randf_range(.81,1.63)
		else:
			focus = Vector2(random.randf_range(-.03,.035),0)
			remaining = random.randf_range(1.32,3.14)
	var intent: Vector2 = focus*(1-smoothstep(.06,.34,absf(turn)))
	intent.y += turn
	look = look.lerp(intent,1-exp(-dt*5.2))
	eyes = eyes.lerp((intent-look*.8).limit_length(.24),1-exp(-dt*19))
	# Correct the accumulated spine and clip pitch in rig space, keeping
	# a little of the original step motion. Split the effort across both joints.
	var head: int = motion.bones[5]
	var rest: Quaternion = rig.get_bone_global_rest(head).basis.get_rotation_quaternion()
	var animated: Quaternion = rig.get_bone_global_pose(head).basis.get_rotation_quaternion()
	var desired: Quaternion = Quaternion.from_euler(Vector3(.014+look.x+nod,look.y,tilt-.09*look.y))*rest
	var amount: float = smoothstep(0,1,weight)*.95
	var neck: Vector3 = rig.get_bone_global_pose(motion.bones[4]).origin
	var cervical: Vector3 = (rig.get_bone_global_pose(head).origin-neck).normalized()
	var neck_goal: Vector3 = Vector3(-.14*sin(look.y),1,-.18+.32*(look.x+nod)).normalized()
	var upright: Quaternion = Quaternion(cervical,neck_goal)
	var twist: Quaternion = Quaternion(neck_goal,look.y*.42)
	var neck_delta: Quaternion = Quaternion.IDENTITY.slerp((twist*upright).normalized(),amount)
	var head_goal: Quaternion = animated.slerp(desired,amount)
	for j: int in [4,5]:
		var id: int = motion.bones[j]
		var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(id)).basis.get_rotation_quaternion()
		var goal: Quaternion = neck_delta*parent*rig.get_bone_pose_rotation(id) if j==4 else head_goal
		rig.set_bone_pose_rotation(id,(parent.inverse()*goal).normalized())
	if review and Engine.get_physics_frames()%30==0:
		var direction: Vector3 = rig.get_bone_global_pose(head).basis*Vector3.FORWARD
		print("LOOK pitch ",rad_to_deg(asin(clampf(direction.y,-1,1)))," yaw ",rad_to_deg(look.y))
