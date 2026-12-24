extends Node3D

# Map world-space rotations onto the Ara bind axes. Keep a single motion
# controller, navigation capsule and interaction state for both characters.
var source: Skeleton3D
var target: Skeleton3D
var face: MeshInstance3D
var origins: Array[int] = []
var indices: Array[int] = []
var offsets: Array[Basis] = []
var root: Node3D

func setup(driver: Skeleton3D) -> bool:
	source = driver
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var path: String = ProjectSettings.globalize_path("res://../.local/ara/candidate.glb")
	if not FileAccess.file_exists(path) or doc.append_from_file(path,state)!=OK:
		return false
	root = doc.generate_scene(state)
	add_child(root)
	root.rotation.y = PI
	for skeleton: Skeleton3D in root.find_children("*","Skeleton3D",true,false):
		target = skeleton
	for mesh: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if mesh.get_blend_shape_count()>0:
			face = mesh
	if not target or not face:
		return false
	var pairs: Dictionary = {"Hips":"C_Hips","Spine":"C_Spine","Spine1":"C_Chest","Spine2":"C_UpperChest","Neck":"C_Neck","Head":"C_Head"}
	for side: String in ["Left","Right"]:
		var names: Dictionary = {"Shoulder":"Shoulder","Arm":"UpperArm","ForeArm":"LowerArm","Hand":"Hand","UpLeg":"UpperLeg","Leg":"LowerLeg","Foot":"Foot","ToeBase":"ToeBase"}
		for finger: String in ["Thumb","Index","Middle","Ring","Pinky"]:
			for i: int in range(1,4):
				names["Hand"+finger+str(i)] = ("Little" if finger=="Pinky" else finger)+str(i)
		for key: String in names:
			pairs[side+key] = side.left(1)+"_"+names[key]
	var flip: Basis = Basis(Vector3.UP,PI)
	for i: int in target.get_bone_count():
		var name_id: String = target.get_bone_name(i)
		if not pairs.has(name_id):
			continue
		var src: int = source.find_bone("J_Bip_"+pairs[name_id])
		if src<0:
			return false
		var ref: Basis = flip*target.get_bone_global_rest(i).basis.orthonormalized()
		for child: int in target.get_bone_children(i):
			var label: String = target.get_bone_name(child)
			if not pairs.has(label) or (name_id.ends_with("Hand") and not label.ends_with("Middle1")):
				continue
			var tip: int = source.find_bone("J_Bip_"+pairs[label])
			var a: Vector3 = ref*target.get_bone_rest(child).origin
			var b: Vector3 = source.get_bone_rest(tip).origin
			if a.length()>0.001 and b.length()>0.001 and name_id not in ["Hips","Spine","Spine1","Spine2","Neck"]:
				ref = Basis(Quaternion(a.normalized(),b.normalized()))*ref
			break
		origins.append(src)
		indices.append(i)
		offsets.append(ref)
	print("ARA mapped ",indices.size()," bones")
	return indices.size()==52

func shape(key: String,amount: float) -> void:
	var i: int = face.find_blend_shape_by_name(key)
	if i>=0:
		face.set_blend_shape_value(i,amount)

func sync(blink: float,smile: float,speaking: float,attention: float,look: float) -> void:
	if not visible:
		return
	var flip: Basis = Basis(Vector3.UP,PI)
	root.position = source.position*1.115
	for j: int in indices.size():
		var i: int = indices[j]
		var parent: int = target.get_bone_parent(i)
		var basis_parent: Basis = target.get_bone_global_pose(parent).basis.orthonormalized() if parent>=0 else Basis.IDENTITY
		var desired: Basis = flip*source.get_bone_global_pose(origins[j]).basis.orthonormalized()*offsets[j]
		target.set_bone_pose_rotation(i,(basis_parent.inverse()*desired).orthonormalized().get_rotation_quaternion())
	for side: String in ["Left","Right"]:
		var eye: int = target.find_bone(side+"Eye")
		target.set_bone_pose_rotation(eye,target.get_bone_rest(eye).basis.get_rotation_quaternion()*Quaternion(Vector3.UP,look))
		shape("eyeBlink"+side,blink)
	shape("mouthSmile",smile*0.65)
	shape("browInnerUp",attention)
	shape("jawOpen",speaking)
