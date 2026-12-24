extends RefCounted

# Angles are pitch, yaw and roll in the actor frame. Eyes lead a damped
# cervical chain. The chest only contributes when both shoulders are free.
var angles: Vector3 = Vector3.ZERO
var rate: Vector3 = Vector3.ZERO
var eyes: Vector2 = Vector2.ZERO
var engaged: float = 0.
var chest: float = 0.

func toward(local: Vector3) -> Vector3:
	if not local.is_finite() or local.length_squared()<.0001:
		return Vector3.ZERO
	var heading: float = atan2(-local.x,-local.z)
	if absf(heading)>2.86 and absf(angles.y)>.25:
		heading = signf(angles.y)*absf(heading)
	var elevation: float = atan2(local.y,Vector2(local.x,local.z).length())
	return Vector3(elevation,heading,-.043*sin(heading))

func limit(q: Vector3, free: bool) -> Vector3:
	if not q.is_finite():
		return Vector3.ZERO
	var yaw: float = clampf(q.y,-1.59 if free else -1.27,1.59 if free else 1.27)
	var side: float = smoothstep(.38,1.53,absf(yaw))
	var pitch: float = clampf(q.x,-.78,.655)*(1.-.37*side)
	var roll: float = .515*(1.-.38*side)*(1.-.35*absf(pitch))
	return Vector3(pitch,yaw,clampf(q.z,-roll,roll))

func update(dt: float, rig: Skeleton3D, m: RefCounted, goal: Vector3, active: bool, free: bool) -> void:
	var want: Vector3 = limit(goal,free) if active else Vector3.ZERO
	engaged = move_toward(engaged,1. if active else 0.,dt*(5. if active else 3.1))
	if engaged==0.:
		angles = Vector3.ZERO
		rate = Vector3.ZERO
		eyes = Vector2.ZERO
		chest = 0.
		return
	var h: float = minf(dt,.05)/3.
	for step: int in 3:
		var accel: Vector3 = (want-angles)*119.-rate*21.
		rate = (rate+accel*h).clamp(Vector3(-2.7,-3.6,-2.12),Vector3(2.7,3.6,2.12))
		angles += rate*h
	angles = limit(angles,free)
	var movement: float = smoothstep(0.,1.,engaged)
	chest = lerpf(chest,clampf((angles.y-signf(angles.y)*.62)*.37,-.314,.314) if free and absf(angles.y)>.62 else 0.,1.-exp(-dt*8.))
	if not free:
		chest = 0.
	if absf(chest)>.0001:
		for j: int in [2,3]:
			var id: int = m.bones[j]
			var part: float = .43 if j==2 else .57
			rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id)*Quaternion(Vector3.UP,chest*part*movement))
	var local_angles: Vector3 = angles-Vector3.UP*chest
	local_angles.y = clampf(local_angles.y,-1.27,1.27)
	var neck: int = m.bones[4]
	var head: int = m.bones[5]
	var neck_rotation := Quaternion.from_euler(local_angles*Vector3(.52,.42,.43))
	var target := Quaternion.from_euler(local_angles)
	var head_rotation := neck_rotation.inverse()*target
	for id: int in [neck,head]:
		var base: Quaternion = rig.get_bone_pose_rotation(id)
		var desired: Quaternion = neck_rotation if id==neck else head_rotation
		var detail: Quaternion = Quaternion.IDENTITY.slerp(base,.095)
		rig.set_bone_pose_rotation(id,base.slerp((desired*detail).normalized(),movement))
	var lead: Vector2 = Vector2(want.x-angles.x,want.y-angles.y)
	var focus: Vector2 = lead.clamp(Vector2(-.156,-.24),Vector2(.156,.24))
	eyes = eyes.lerp(focus,1.-exp(-dt*27.))
	for side: String in ["L","R"]:
		var id: int = rig.find_bone("J_Adj_"+side+"_FaceEye")
		if id>=0:
			var eye_rot: Quaternion = Quaternion.from_euler(Vector3(eyes.x,eyes.y,0.))
			rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id).slerp(eye_rot,movement))
