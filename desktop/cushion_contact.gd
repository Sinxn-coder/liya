extends RefCounted
## Sample the garment itself. Each point retains its original bone bindings
## and moves in the same coordinate system as the sofa's rest vertices.
const COUNT: int = 16
var rest: PackedVector3Array = PackedVector3Array()
var indices: PackedInt32Array = PackedInt32Array()
var weights: PackedFloat32Array = PackedFloat32Array()
var bones: PackedInt32Array = PackedInt32Array()
var inverse_bind: Array[Transform3D] = []
var posed: Array[Transform3D] = []
var points: PackedVector3Array = PackedVector3Array()

func bind(rig: Skeleton3D, body: MeshInstance3D, section: int, back: bool) -> void:
	var data: Array = body.mesh.surface_get_arrays(section)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var influence: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride: int = ids.size()/vertices.size()
	for i: int in select_points(vertices,back):
		rest.append(vertices[i])
		for j: int in stride:
			var k: int = i*stride+j
			var slot: int = ids[k]
			var name: StringName = body.skin.get_bind_name(slot)
			var id: int = rig.find_bone(name) if name else body.skin.get_bind_bone(slot)
			var cache: int = bones.find(id)
			if cache<0:
				cache = bones.size()
				bones.append(id)
				inverse_bind.append(body.skin.get_bind_pose(slot))
				posed.append(Transform3D.IDENTITY)
			indices.append(cache)
			weights.append(influence[k])
	points.resize(COUNT)

func select_points(vertices: PackedVector3Array, back: bool) -> PackedInt32Array:
	# Locate four columns across the back of the garment in the bind pose.
	var selected: PackedInt32Array = PackedInt32Array()
	var distance: PackedFloat32Array = PackedFloat32Array()
	selected.resize(COUNT)
	distance.resize(COUNT)
	distance.fill(INF)
	for i: int in vertices.size():
		var v: Vector3 = vertices[i]
		if absf(v.x)>.17 or (back and (v.y<.87 or v.y>1.25 or v.z<.012)):
			continue
		var col: int = clampi(floori(v.x/.076)+2,0,3)
		for row: int in 4:
			var index: int = row*4+col
			var x: float = (col-1.5)*.076
			var target: Vector3 = Vector3(x,.775+row*.027,.123)
			if back:
				target = Vector3(x,.91+row*.095,.149)
			var score: float = v.distance_squared_to(target)
			if score<distance[index]:
				selected[index] = i
				distance[index] = score
	return selected

func measure(rig: Skeleton3D, frame: Transform3D) -> void:
	var stride: int = indices.size()/COUNT
	for j: int in bones.size():
		if bones[j]>=0:
			posed[j] = frame*rig.get_bone_global_pose(bones[j])*inverse_bind[j]
	for i: int in COUNT:
		var point: Vector3 = Vector3.ZERO
		for j: int in stride:
			var k: int = i*stride+j
			point += (posed[indices[k]]*rest[i])*weights[k]
		points[i] = point
