extends RefCounted

const LABELS: Array[String] = ["Typing","Desk nap","Chin rest","Overhead stretch","Reach left","Reach right","Look left","Look right"]
var requested: int = 0
var current: int = 0
var progress: float = 0
var clock: float = 0
var eyes: float = 0

func advance(dt: float, seated: bool) -> void:
	clock += dt
	if progress<=0 and seated:
		current = requested
	var active: bool = seated and current==requested and current!=0
	progress = move_toward(progress,1.0 if active else 0.0,dt/(1.82 if current==1 else 1.24))
	eyes = smoothstep(.58,.93,progress) if current==1 else 0.0

func rotate_joint(rig: Skeleton3D, id: int, angles: Vector3) -> void:
	# Apply rotation only. Decomposing a global transform every frame accumulates scale.
	var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(id)).basis.orthonormalized().get_rotation_quaternion()
	var delta: Quaternion = parent.inverse()*Quaternion.from_euler(angles)*parent
	rig.set_bone_pose_rotation(id,(delta*rig.get_bone_pose_rotation(id)).normalized())

func apply(dt: float, rig: Skeleton3D, motion: RefCounted, fingers: RefCounted) -> void:
	if progress<=0:
		return
	var breath: float = sin(clock*1.55)
	var arms: float = smoothstep(0,.72,progress)
	var torso: float = smoothstep(.16,.98,progress)
	var neck: float = smoothstep(.39,1,progress)
	var sign_side: float = -1 if current in [4,6] else 1
	var bend: Vector3
	var look: Vector3
	match current:
		1:
			bend = Vector3(-.605+.009*breath,.035,.04)
			look = Vector3(-.18,.86,.06)
		2:
			bend = Vector3(-.39+.012*breath,-.07,-.12)
			look = Vector3(-.13,.15,-.12)
		3,4,5:
			bend = Vector3(.19+.026*breath,0,0 if current==3 else -.34*sign_side)
			look = Vector3(.15,.06*sign_side,0)
		6,7:
			bend = Vector3(.11,-.53*sign_side,.05*sign_side)
			look = Vector3(.02,-.62*sign_side,.04*sign_side)
	# Keep pelvis and feet planted. Distribute the hinge and thoracic twist separately.
	for j: int in 3:
		var pitch: float = [.72,.21,.07][j]
		var twist: float = [.21,.39,.40][j]
		rotate_joint(rig,motion.bones[1+j],bend*Vector3(pitch,twist,twist)*torso)
	for j: int in 2:
		rotate_joint(rig,motion.bones[4+j],look*neck*(.55 if j==0 else .45))
	for i: int in 2:
		var s: float = 1 if i==0 else -1
		var slot: int = 12+7*i
		var wrist: int = motion.bones[slot]
		var shoulder: int = motion.bones[slot-2]
		var high: bool = current in [3,4,5]
		var clavicle: int = rig.get_bone_parent(shoulder)
		if clavicle==motion.bones[20+16*i]:
			rotate_joint(rig,clavicle,Vector3(0,-s*.18 if not high else 0,-s*.34 if high else 0)*arms)
		var target: Vector3 = Vector3(2+.115*s,.902,9.56)
		var pole: Vector3 = Vector3(-s*.75,-1,0)
		var direction: Vector3 = Vector3(0,-.2,1)
		var normal: Vector3 = Vector3.UP
		if current==1:
			target = Vector3(2-.05*s,.908+.036*s,9.587+.044*s)
			pole = Vector3(-s,-.44,-.68)
			direction = Vector3(-s,-.13,.1)
		elif current==2 and i==1:
			target = rig.to_global(rig.get_bone_global_pose(motion.bones[5]).origin)+Vector3(-.035,-.112,.132)
			direction = Vector3(.35,.91,-.18)
			normal = Vector3.BACK
			pole = Vector3(.34,-1,-.86)
		elif high:
			var start: Vector3 = rig.to_global(rig.get_bone_global_pose(shoulder).origin)
			var tilt: float = 0 if current==3 else .32*sign_side*torso
			target = start+Vector3(.136*s+tilt*.34,.422-.045*absf(tilt),.08)
			direction = Vector3(tilt-.096*s,1,.14)
			normal = Vector3.FORWARD
			pole = Vector3(-s,.05,.35)
		var from: Vector3 = rig.to_global(rig.get_bone_global_pose(wrist).origin)
		var arc: Vector3 = Vector3(.23*s,.09,.12) if high else Vector3(.025*s,.088,0)
		var path: Vector3 = from.lerp(target,arms)+arc*sin(PI*arms)
		motion.solve(shoulder,motion.bones[slot-1],wrist,rig.to_local(path),pole,smoothstep(0,.54,arms))
		var hand: Transform3D = rig.get_bone_global_pose(wrist)
		var x: Vector3 = direction.normalized()*-s
		var y: Vector3 = normal.slide(x).normalized()
		var goal: Basis = rig.global_basis.orthonormalized().inverse()*Basis(x,y,x.cross(y))
		hand.basis = hand.basis.orthonormalized().slerp(goal,arms)
		var parent: Basis = rig.get_bone_global_pose(motion.bones[slot-1]).basis.orthonormalized()
		rig.set_bone_pose_rotation(wrist,(parent.inverse()*hand.basis).get_rotation_quaternion().normalized())
		if fingers:
			fingers.shape(i,"open" if high else "relax",arms,dt)
