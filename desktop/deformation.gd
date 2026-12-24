extends RefCounted

# The correction bones have no animated descendants. Place them in the same
# rest frame as their driver so they never change a contact or a pole vector.
var rig: Skeleton3D
var drivers: Array[int] = []
var rolls: Array[int] = []
var bends: Array[int] = []
var axes: Array[Vector3] = []
var last: Array[Quaternion] = []
var recoveries: int = 0

func install(target: Skeleton3D, source: Skeleton3D, skin: Skin) -> void:
	rig = target
	var ends: Dictionary = {"UpperArm":"LowerArm","LowerArm":"Hand","UpperLeg":"LowerLeg","LowerLeg":"Foot"}
	for side: String in ["L","R"]:
		for segment: String in ends:
			var prefix: String = "J_Bip_"+side+"_"
			var name: String = "DEF_"+side+"_"+segment+"_"
			if source.find_bone(name+"Roll")<0:
				continue
			var driver: int = rig.find_bone(prefix+segment)
			var endpoint: int = rig.find_bone(prefix+ends[segment])
			var bind: Transform3D = rig.get_bone_global_rest(driver)
			axes.append((bind.affine_inverse()*rig.get_bone_global_rest(endpoint).origin).normalized())
			drivers.append(driver)
			rolls.append(helper(name+"Roll",driver,bind,skin))
			bends.append(helper(name+"Hinge",rig.get_bone_parent(driver),bind,skin) if segment.begins_with("Lower") else -1)
			last.append(Quaternion.IDENTITY)

func helper(name: String, parent: int, bind: Transform3D, skin: Skin) -> int:
	var bone: int = rig.add_bone(name)
	rig.set_bone_parent(bone,parent)
	rig.set_bone_rest(bone,rig.get_bone_global_rest(parent).affine_inverse()*bind)
	rig.reset_bone_pose(bone)
	skin.add_named_bind(name,bind.affine_inverse())
	return bone

func apply() -> void:
	for i: int in drivers.size():
		var id: int = drivers[i]
		var q: Quaternion = rig.get_bone_pose_rotation(id)
		if not q.is_finite() or absf(q.length_squared()-1.)>.002:
			q = last[i]
			rig.set_bone_pose_rotation(id,q)
			recoveries += 1
		last[i] = q
		var bind: Quaternion = rig.get_bone_rest(id).basis.get_rotation_quaternion()
		var relative: Quaternion = bind.inverse()*q
		var axial: float = Vector3(relative.x,relative.y,relative.z).dot(axes[i])
		var roll: float = wrapf(2.*atan2(axial,relative.w),-PI,PI)
		rig.set_bone_pose_rotation(rolls[i],Quaternion(axes[i],-.72*roll))
		if bends[i]>=0:
			rig.set_bone_pose_rotation(bends[i],bind.slerp(q,.5).normalized())
