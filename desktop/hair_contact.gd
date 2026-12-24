extends RefCounted

# Follow a patch of the actual skinned sweater from lower back to collar.
const W: int = 9
const H: int = 15
var patch: Image = Image.create(W,H,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var samples: PackedVector3Array = PackedVector3Array()
var ids: PackedInt32Array = PackedInt32Array()
var weights: PackedFloat32Array = PackedFloat32Array()
var transforms: Array[Transform3D] = []
var joints: PackedInt32Array = PackedInt32Array()
var bind: Array[Transform3D] = []

func _init(rig: Skeleton3D, body: MeshInstance3D) -> void:
	var surface: Array = body.mesh.surface_get_arrays(2)
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = surface[Mesh.ARRAY_BONES]
	var influence: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
	var stride: int = bones.size()/points.size()
	var chosen: PackedInt32Array = PackedInt32Array()
	var scores: PackedFloat32Array = PackedFloat32Array()
	chosen.resize(W*H)
	scores.resize(W*H)
	scores.fill(-INF)
	for i: int in points.size():
		var p: Vector3 = points[i]
		if p.z<0 or absf(p.x)>.154 or p.y<.91:
			continue
		var col: int = clampi(roundi(p.x/.033)+4,0,W-1)
		var row: int = clampi(roundi((p.y-.94)/.026),0,H-1)
		for y: int in range(maxi(0,row-2),mini(H,row+3)):
			for x: int in range(maxi(0,col-2),mini(W,col+3)):
				var score: float = p.z-48*(pow(p.x-(x-4)*.033,2)+pow(p.y-.94-y*.026,2))
				if score>scores[y*W+x]:
					scores[y*W+x] = score
					chosen[y*W+x] = i
	for i: int in chosen:
		samples.append(points[i])
		for j: int in 4:
			var index: int = i*stride+j
			var slot: int = bones[index]
			var name: String = body.skin.get_bind_name(slot)
			var id: int = rig.find_bone(name) if name else body.skin.get_bind_bone(slot)
			var cache: int = joints.find(id)
			if cache<0:
				cache = joints.size()
				joints.append(id)
				bind.append(body.skin.get_bind_pose(slot))
				transforms.append(Transform3D.IDENTITY)
			ids.append(cache)
			weights.append(influence[index])
	texture = ImageTexture.create_from_image(patch)

func update(rig: Skeleton3D) -> void:
	for j: int in joints.size():
		if joints[j]>=0:
			transforms[j] = rig.get_bone_global_pose(joints[j])*bind[j]
	for i: int in samples.size():
		var point: Vector3 = Vector3.ZERO
		for j: int in 4:
			var slot: int = 4*i+j
			point += (transforms[ids[slot]]*samples[i])*weights[slot]
		patch.set_pixel(i%W,i/W,Color(point.x,point.y,point.z,1))
	texture.update(patch)
