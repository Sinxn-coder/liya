extends RefCounted

# Local practice choreography. Clock in seconds, distances in metres.
const NAMES: Array[String] = ["Front kick","Roundhouse","Side kick"]
const BEAT: float = 2.15
var elapsed: float = -1
var sequence: Array[int] = []
var leading: int = 1
var feet: Array[Transform3D] = []
var guard: float = 0
var previous: int = -1

func start(index: int) -> void:
	if elapsed>=0:
		return
	sequence.clear()
	if index==3:
		sequence.assign([0,1,2,0,1,2])
	else:
		sequence.append(index)
	leading = 1-leading
	elapsed = 0
	previous = -1
	feet.clear()

func stop() -> void:
	elapsed = -1
	guard = 0
	feet.clear()

func apply(dt: float, rig: Skeleton3D, motion: RefCounted, legs: RefCounted, base: float) -> void:
	if elapsed<0:
		return
	if motion.state not in ["rest","wait"]:
		stop()
		return
	elapsed += dt
	var end: float = .48+BEAT*sequence.size()+.4
	if elapsed>=end:
		stop()
		return
	if feet.is_empty():
		for slot: int in [8,15]:
			feet.append(rig.global_transform*rig.get_bone_global_pose(motion.bones[slot]))
	guard = smoothstep(0,.42,elapsed)*smoothstep(end,end-.4,elapsed)
	var beat: int = clampi(floori((elapsed-.48)/BEAT),0,sequence.size()-1)
	var t: float = elapsed-.48-BEAT*beat
	var style: int = sequence[beat]
	var kicking: int = (leading+beat)%2
	var sign_x: float = 1 if kicking==1 else -1
	var support: int = 1-kicking
	var load_leg: float = smoothstep(.0,.48,t)*smoothstep(2.05,1.55,t)
	var chamber: float = smoothstep(.26,.76,t)*smoothstep(1.76,1.24,t)
	var snap: float = smoothstep(.75,.99,t)*smoothstep(1.34,1.025,t)
	var turn: float = smoothstep(.29,.87,t)*smoothstep(1.74,1.13,t)
	var wind: float = smoothstep(.05,.36,t)*smoothstep(.75,.36,t)
	var yaw: float = sign_x*([.23,1.07,1.39][style]*turn-.14*wind)
	var tilt: float = [.13,.27,.34][style]
	var base_rot: Basis = rig.global_basis.orthonormalized()
	var scale: float = rig.global_basis.get_scale().x
	var stance: Transform3D = feet[support]
	var foot_basis: Basis = stance.basis.orthonormalized()
	var pivot: float = sign_x*float([.29,1.59,2.08][style])*turn
	var heel_lift: float = float([.055,.23,.16][style])*turn
	var planted: Basis = Basis(Vector3.UP,pivot)*foot_basis*Basis(Vector3.RIGHT,-heel_lift)
	var ball: Vector3 = Vector3(0,-.086,-.084)*scale
	var plant: Vector3 = stance.origin+foot_basis*ball-planted*ball
	var hips: int = motion.bones[0]
	var pelvis: Transform3D = rig.get_bone_global_pose(hips)
	var world_hip: Vector3 = rig.to_global(pelvis.origin)
	var center: Vector3 = stance.origin+foot_basis*ball-world_hip
	center.y = 0
	rig.global_position += center*load_leg*.84+base_rot*Vector3(-sign_x*.026*snap,-.055*guard-.043*wind+.049*chamber,.059*snap)
	pelvis.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,sign_x*.115*chamber)*pelvis.basis
	preload("res://joint_rotation.gd").apply(rig,hips,pelvis)
	# Counterbalance the extending leg while keeping the eyes on the target.
	var chest: Transform3D = rig.get_bone_global_pose(motion.bones[1])
	chest.basis = Basis(Vector3.RIGHT,tilt*chamber+.11*snap-.12*guard)*Basis(Vector3.UP,-yaw*.54)*chest.basis
	preload("res://joint_rotation.gd").apply(rig,motion.bones[1],chest)
	var neck: Transform3D = rig.get_bone_global_pose(motion.bones[4])
	neck.basis = Basis(Vector3.UP,-yaw*.42)*Basis(Vector3.RIGHT,-tilt*chamber)*neck.basis
	preload("res://joint_rotation.gd").apply(rig,motion.bones[4],neck)
	for i: int in 2:
		var slot: int = 8+7*i
		var ankle: int = motion.bones[slot]
		var initial: Transform3D = rig.get_bone_global_pose(ankle)
		var target: Vector3 = plant if i==support else feet[i].origin
		var facing: Basis = planted if i==support else feet[i].basis.orthonormalized()
		var pole: Vector3 = base_rot.inverse()*(-facing.z)
		motion.solve(motion.bones[slot-2],motion.bones[slot-1],ankle,rig.to_local(target),pole,guard)
		var placed: Transform3D = rig.get_bone_global_pose(ankle)
		placed.basis = initial.basis.orthonormalized().slerp(base_rot.inverse()*facing,guard)
		preload("res://joint_rotation.gd").apply(rig,ankle,placed)
		if i==support:
			rig.set_bone_pose_rotation(motion.bones[slot+1],Quaternion(Vector3.RIGHT,heel_lift))
		elif chamber>0:
			kick(rig,motion,slot,style,sign_x,chamber,snap,turn)
		guard_arm(rig,motion,i,sign_x,turn,snap)
	legs.clear_floor(motion,base,false)
	if beat!=previous and snap>.97:
		previous = beat
		var foot: Vector3 = rig.to_global(rig.get_bone_global_pose(motion.bones[8+7*kicking]).origin)
		if "--karate" in OS.get_cmdline_user_args():
			print("KICK ",NAMES[style]," side ",kicking," ankle ",foot.y," support ",legs.sole_gap(motion.bones[8+7*support],base))

func kick(rig: Skeleton3D, motion: RefCounted, slot: int, style: int, side: float, chamber: float, snap: float, turn: float) -> void:
	# The bent knee leads. Rotate its plane before uncoiling the shin.
	var roll: float = side*float([.06,1.27,1.51][style])*turn
	var arc: float = float([.04,.61,.25][style])
	var sweep: float = -side*arc*(1-snap)
	var flex: float = lerpf(1.39,float([1.94,1.78,1.7][style]),snap)
	var bend: float = lerpf(float([1.88,2.08,2.21][style]),.21,snap)
	var kick_frame: Basis = Basis(Vector3.UP,sweep)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,flex)
	var thigh: int = motion.bones[slot-2]
	var shin: int = motion.bones[slot-1]
	var foot: int = motion.bones[slot]
	var upper: Transform3D = rig.get_bone_global_pose(thigh)
	upper.basis = upper.basis.orthonormalized().slerp(kick_frame,chamber)
	preload("res://joint_rotation.gd").apply(rig,thigh,upper)
	rig.set_bone_pose_rotation(shin,rig.get_bone_pose_rotation(shin).slerp(Quaternion(Vector3.RIGHT,-bend),chamber))
	var point: float = lerpf(-.31,float([-.49,-.81,.035][style]),snap)
	rig.set_bone_pose_rotation(foot,rig.get_bone_pose_rotation(foot).slerp(Quaternion(Vector3.RIGHT,point),chamber))
	rig.set_bone_pose_rotation(motion.bones[slot+1],Quaternion(Vector3.RIGHT,float([.36,-.12,.08][style])*snap))

func guard_arm(rig: Skeleton3D, motion: RefCounted, side: int, attack: float, turn: float, snap: float) -> void:
	var slot: int = 12 if side==0 else 19
	var sign_x: float = -1 if side==0 else 1
	var sweep: float = turn if sign_x==attack else 0
	var chest: Vector3 = rig.get_bone_global_pose(motion.bones[3]).origin
	var goal: Vector3 = chest+Vector3(sign_x*(.136+.245*sweep),.109-.184*sweep,-.194+.24*sweep-.044*snap)
	motion.solve(motion.bones[slot-2],motion.bones[slot-1],motion.bones[slot],goal,Vector3(sign_x*.31,-1,.28),guard)
	var hand: Transform3D = rig.get_bone_global_pose(motion.bones[slot])
	var elbow: Vector3 = rig.get_bone_global_pose(motion.bones[slot-1]).origin
	var axis: Vector3 = (hand.origin-elbow).normalized()*sign_x
	var normal: Vector3 = Vector3(sign_x*.66,0,-.73).slide(axis).normalized()
	var grip: Basis = Basis(axis,normal,axis.cross(normal))
	hand.basis = hand.basis.orthonormalized().slerp(grip,guard)
	preload("res://joint_rotation.gd").apply(rig,motion.bones[slot],hand)
