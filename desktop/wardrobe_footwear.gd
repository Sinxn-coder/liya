extends RefCounted
## The shelf and fitting view share one authored mesh for each shoe.
const Actor = preload("res://liya.gd")
const Room = preload("res://dressing_room.gd")
const SCALE: float = 1.115
const SOLE: Array[float] = [.020,.029,.029,.020,.020,.020]

var selected: int = -1
var original: Array[Mesh] = []
var skins: Array[Skin] = []
var thickness: float
var worn: Dictionary[int,ArrayMesh] = {}
var loose: Dictionary[int,ArrayMesh] = {}
var bindings: Array[Skin] = []
var on_rug: Array[MeshInstance3D] = []

# Capture the actual skin transform on the flat part of the step. Keep
# it in room space while the sock slides out. No second copy is visible.
func leave_on_rug(actor: Actor, studio: Room, side: int, leave: bool) -> void:
	var shoe: MeshInstance3D = actor.shoes.worn[side]
	var shadow: StringName = &"parked_left" if side==0 else &"parked_right"
	if not leave:
		if side<on_rug.size() and on_rug[side].visible:
			shoe.show()
			on_rug[side].hide()
			studio.rug.set_shader_parameter(shadow,Vector4.ZERO)
		return
	if not shoe.visible or not shoe.mesh:
		return
	var item: Mesh = actor.shoes.wardrobe_pair[side]
	if not item and side<actor.shoes.rack.size():
		item = actor.shoes.rack[side].mesh
	if not item:
		return
	while on_rug.size()<=side:
		var display: MeshInstance3D = MeshInstance3D.new()
		display.hide()
		studio.add_child(display)
		on_rug.append(display)
	var id: int = actor.motion.bones[8+7*side]
	var rig: Skeleton3D = actor.rig
	on_rug[side].mesh = item
	var ankle: Transform3D = rig.global_transform*rig.get_bone_global_pose(id)
	on_rug[side].global_transform = ankle*rig.get_bone_global_rest(id).affine_inverse()
	var toe: Vector3 = ankle*Vector3(0.,0.,-.11)
	studio.rug.set_shader_parameter(shadow,Vector4(ankle.origin.x,ankle.origin.z,toe.x,toe.z))
	on_rug[side].show()
	shoe.hide()

func bind(actor: Actor) -> void:
	var rig: Skeleton3D = actor.rig
	thickness = actor.legs.sole_thickness
	for side: int in 2:
		# The original indoor sandals live in a separate, optional local pack.
		if actor.shoes.worn.size()<=side:
			var slot: MeshInstance3D = MeshInstance3D.new()
			rig.add_child(slot)
			slot.skeleton = NodePath("..")
			slot.hide()
			actor.shoes.worn.append(slot)
		var shoe: MeshInstance3D = actor.shoes.worn[side]
		original.append(shoe.mesh)
		skins.append(shoe.skin)
		var skin: Skin = Skin.new()
		for slot: int in [8,7]:
			var joint: int = actor.motion.bones[slot+side*7]
			skin.add_bind(joint,rig.get_bone_global_rest(joint).affine_inverse())
		bindings.append(skin)

func fit(studio: Room, index: int, side: int) -> void:
	var key: int = index*2+side
	if worn.has(key):
		return
	# L and R are anatomical. The cabinet turn belongs to the display node.
	var source: MeshInstance3D = studio.shoe_on_shelf(index,side)
	var finish: ShaderMaterial = source.material_override.duplicate() as ShaderMaterial
	finish.set_shader_parameter("on_shelf",false)
	var data: Array = source.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	bones.resize(4*pts.size())
	weights.resize(4*pts.size())
	var ankle: Vector3 = bindings[side].get_bind_pose(0).affine_inverse().origin
	var center: Vector3 = Vector3(ankle.x+signf(ankle.x)*.002,-SOLE[index]/SCALE,ankle.z-.057)
	for j: int in pts.size():
		var p: Vector3 = center+pts[j]/SCALE
		pts[j] = p
		# Keep the outsole rigid. The padded rear collar yields to the shin
		# when the ankle flexes, without pulling the laces or toe cap.
		var cuff: float = smoothstep(.045,.103,p.y)*smoothstep(-.026,.008,p.z)
		bones[4*j+1] = 1
		weights[4*j] = 1.-cuff
		weights[4*j+1] = cuff
	data[Mesh.ARRAY_VERTEX] = pts
	var parked: ArrayMesh = ArrayMesh.new()
	parked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	parked.surface_set_material(0,finish)
	loose[key] = parked
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	var attached: ArrayMesh = ArrayMesh.new()
	attached.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	attached.surface_set_material(0,finish)
	worn[key] = attached

func equip(actor: Actor, studio: Room, index: int) -> void:
	if index==selected or index< -1 or index>=Room.PAIRS.size():
		return
	for side: int in 2:
		var shoe: MeshInstance3D = actor.shoes.worn[side]
		var key: int = index*2+side
		if index>=0:
			fit(studio,index,side)
		shoe.skin = skins[side] if index<0 else bindings[side]
		shoe.mesh = original[side] if index<0 else worn[key]
		shoe.visible = shoe.mesh!=null
		actor.shoes.wardrobe_pair[side] = null if index<0 else loose[key]
	actor.legs.sole_thickness = thickness if index<0 else SOLE[index]/SCALE
	studio.display_pairs(index)
	selected = index
