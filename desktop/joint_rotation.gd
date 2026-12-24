extends RefCounted

# Animation targets describe directions in skeleton space. Writing the entire
# transform each tick would feed decomposition errors back into length and scale.
static func apply(rig: Skeleton3D, bone: int, target: Transform3D) -> void:
	var parent := rig.get_bone_parent(bone)
	var rotation := target.basis.orthonormalized()
	if parent>=0:
		rotation = rig.get_bone_global_pose(parent).basis.orthonormalized().transposed()*rotation
	rig.set_bone_pose_rotation(bone,rotation.get_rotation_quaternion().normalized())
