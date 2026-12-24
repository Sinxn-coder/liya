extends RefCounted

const COUNT: int = 4096
const SAMPLES: int = 25
var material: ShaderMaterial
var tips: PackedVector3Array = PackedVector3Array()
var stiffness: PackedFloat32Array = PackedFloat32Array()
var offset: PackedVector3Array = PackedVector3Array()
var speed: PackedVector3Array = PackedVector3Array()
var filtered: PackedVector3Array = PackedVector3Array()
var field: Image = Image.create(64,192,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var chains: RefCounted
var contact: RefCounted
var last: Transform3D
var velocity: Vector3
var ready: bool = false
var review: bool = "--hair-review" in OS.get_cmdline_user_args()

func _init(rig: Skeleton3D, original: MeshInstance3D, body: MeshInstance3D) -> void:
	var path: String = ProjectSettings.globalize_path("res://../.local/world/Chestnut.bin")
	if not FileAccess.file_exists(path) or not original:
		return
	var file: FileAccess = FileAccess.open(path,FileAccess.READ)
	var n: int = COUNT*SAMPLES*2
	if file.get_length()!=n*36+COUNT*(SAMPLES-1)*24+COUNT*48:
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	# The shader expands the centre lines toward the camera at render time.
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var coords: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var p: PackedFloat32Array = file.get_buffer(n*12).to_float32_array()
	var tangent: PackedFloat32Array = file.get_buffer(n*12).to_float32_array()
	var uv: PackedFloat32Array = file.get_buffer(n*8).to_float32_array()
	var tint: PackedByteArray = file.get_buffer(n*4)
	for i: int in n:
		vertices.append(Vector3(p[3*i],p[3*i+1],p[3*i+2]))
		normals.append(Vector3(tangent[3*i],tangent[3*i+1],tangent[3*i+2]))
		coords.append(Vector2(uv[2*i],uv[2*i+1]))
		colors.append(Color8(tint[4*i],tint[4*i+1],tint[4*i+2]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(COUNT*(SAMPLES-1)*24).to_int32_array()
	for i: int in COUNT*3:
		tips.append(Vector3(file.get_float(),file.get_float(),file.get_float())-Vector3(0,1.371563,.024711))
		stiffness.append(file.get_float())
	offset.resize(COUNT*3)
	filtered.resize(COUNT*3)
	speed.resize(COUNT*3)
	var mesh: ArrayMesh = ArrayMesh.new()
	# Retain every root and tip. Only decimate along the ribbons at distance.
	var lods: Dictionary = {}
	for step: int in [2,4]:
		var indices: PackedInt32Array = PackedInt32Array()
		indices.resize(COUNT*(SAMPLES-1)*6/step)
		var j: int = 0
		for line: int in COUNT:
			for sample: int in range(0,SAMPLES-1,step):
				var v: int = (line*SAMPLES+sample)*2
				indices[j] = v
				indices[j+1] = v+step*2
				indices[j+2] = v+1
				indices[j+3] = v+1
				indices[j+4] = v+step*2
				indices[j+5] = v+step*2+1
				j += 6
		lods[.006 if step==2 else .012] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	var strands: MeshInstance3D = MeshInstance3D.new()
	strands.name = "Chestnut"
	strands.mesh = mesh
	strands.extra_cull_margin = 1.2
	rig.add_child(strands)
	material = ShaderMaterial.new()
	material.shader = preload("res://strands.gdshader")
	texture = ImageTexture.create_from_image(field)
	material.set_shader_parameter("motion",texture)
	contact = preload("res://hair_contact.gd").new(rig,body)
	material.set_shader_parameter("sweater",contact.texture)
	chains = preload("res://hair_chains.gd").new(vertices)
	material.set_shader_parameter("curves",chains.texture)
	strands.material_override = material
	var main: StandardMaterial3D = original.mesh.surface_get_material(0)
	material.set_shader_parameter("chestnut",main.albedo_texture)
	# Keep the separate pink ribbon and ornaments from the source character.
	var decor: ArrayMesh = ArrayMesh.new()
	for j: int in range(1,original.mesh.get_surface_count()):
		decor.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,original.mesh.surface_get_arrays(j),[],{},original.mesh.surface_get_format(j))
		decor.surface_set_material(j-1,original.mesh.surface_get_material(j))
	var band: MeshInstance3D = MeshInstance3D.new()
	original.get_parent().add_child(band)
	band.transform = original.transform
	band.mesh = decor
	band.skin = original.skin
	band.skeleton = original.skeleton
	original.hide()
	print("STRANDS ",COUNT," control points ",n/2)

func update(dt: float, rig: Skeleton3D, motion: RefCounted) -> void:
	if not material:
		return
	var head: Transform3D = rig.get_bone_global_pose(motion.bones[5])
	var world: Transform3D = rig.global_transform*head
	var step: float = clampf(dt,.001,.025)
	if not ready or last.origin.distance_to(world.origin)>.25:
		last = world
		velocity = Vector3.ZERO
	contact.update(rig)
	chains.update(step,world,rig,motion)
	var change: Vector3 = (world.origin-last.origin)/step
	var force: Vector3 = (velocity-change).limit_length(.9)
	var rotation: Basis = Basis(last.basis.x-world.basis.x,last.basis.y-world.basis.y,last.basis.z-world.basis.z)
	var inverse: Basis = rig.global_basis.inverse()
	var forward: Vector3 = -world.basis.z.normalized()
	var up: Vector3 = world.basis.y.normalized()
	var gravity_base: Vector3 = Vector3.DOWN+up
	var peak: float = 0
	var variation: float = 0
	for i: int in COUNT:
		var back: bool = i<2814
		var fringe: bool = i>=3250
		var gravity: Vector3 = gravity_base*(.021 if back else .003)
		# Only the long rear layers are free to trail straight back. The framing
		# strands slide along their own curl and settle against the sweater.
		var radial: Vector3 = (world.basis*tips[3*i+2]).slide(up).normalized()
		var impulse: Vector3 = force.lerp(force.slide(radial),.22 if back else .88)
		if not back:
			impulse -= forward*minf(0,impulse.dot(forward))*.86
		var parent: Vector3 = Vector3.ZERO
		for k: int in 3:
			var j: int = i*3+k
			var flex: float = stiffness[j]
			var fraction: float = (k+1)/3.0
			var limit: float = (.108 if back else .006 if fringe else .027)*flex*fraction
			var spring: float = (84 if back else 226 if fringe else 138)*flex*(1.68-.26*k)
			var drag: float = (16.5-2*k)*flex
			var drift: Vector3 = rotation*tips[j]
			var equilibrium: Vector3 = gravity*fraction*.48+parent*.78
			var acceleration: Vector3 = (equilibrium-offset[j])*spring-speed[j]*drag
			speed[j] += acceleration*step+impulse*fraction*(.21 if back else .035 if fringe else .088)
			offset[j] = (offset[j]+speed[j]*step+drift*fraction*(.69 if back else .17)).limit_length(limit)
			parent = offset[j]
			filtered[j] = filtered[j].lerp(inverse*parent,1-exp(-step*(6.0+2.5*flex)))
			var d: Vector3 = filtered[j]
			field.set_pixel(i%64,i/64+64*k,Color(d.x,d.y,d.z,1))
			if review and k==2:
				peak = maxf(peak,d.length())
				if i>=14 and back:
					variation += parent.distance_to(offset[j-42])
	texture.update(field)
	sync_pose(rig,motion)
	if review and Engine.get_physics_frames()%60==0:
		print("STRAND offset ",peak," neighbor difference ",variation/2800.0)
	last = world
	velocity = change
	ready = true

func sync_pose(rig: Skeleton3D, motion: RefCounted) -> void:
	if not material:
		return
	var head: Transform3D = rig.get_bone_global_pose(motion.bones[5])
	var arms: PackedVector3Array = PackedVector3Array()
	for slot: int in [10,11,12,17,18,19]:
		arms.append(rig.get_bone_global_pose(motion.bones[slot]).origin)
	material.set_shader_parameter("arm",arms)
	material.set_shader_parameter("head",head)
	material.set_shader_parameter("waist",rig.get_bone_global_pose(motion.bones[1]).origin)
	material.set_shader_parameter("neck",rig.get_bone_global_pose(motion.bones[4]).origin)
	var chest: Transform3D = rig.get_bone_global_pose(motion.bones[3])
	material.set_shader_parameter("chest",chest.origin)
	material.set_shader_parameter("rear",chest.basis.z.normalized())

