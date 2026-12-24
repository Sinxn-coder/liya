extends RefCounted

# Tray meshes share the worn pair's rest pose at zero weight.
static func flexible(part: MeshInstance3D, sandal: bool, sign_x: float) -> void:
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("Entry")
	mesh.add_blend_shape("Heel")
	for i: int in part.mesh.get_surface_count():
		var surface: Array = part.mesh.surface_get_arrays(i)
		var base: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var shapes: Array[Array] = []
		for index: int in 2:
			var shape: Array = []
			shape.resize(Mesh.ARRAY_MAX)
			var delta: PackedVector3Array = PackedVector3Array()
			for p: Vector3 in base:
				var x: float = p.x-.079*sign_x
				var high: float = smoothstep(.006,.058,p.y)
				var move: Vector3 = Vector3.ZERO
				if not sandal:
					var heel: float = smoothstep(.035,.076,p.z)
					var strap: float = smoothstep(.061,.077,p.y)*smoothstep(-.042,-.029,p.z)
					var throat: float = smoothstep(-.085,-.045,p.z)
					if index==0:
						move = Vector3(x*.14*throat,.018*strap-.009*heel,-.019*strap+.01*heel)*high
					else:
						move = Vector3(x*.043,-.012,.006)*heel*high
				delta.append(move)
			shape[Mesh.ARRAY_VERTEX] = delta
			if surface[Mesh.ARRAY_NORMAL]!=null:
				var normal: PackedVector3Array = PackedVector3Array()
				normal.resize(base.size())
				shape[Mesh.ARRAY_NORMAL] = normal
			if surface[Mesh.ARRAY_TANGENT]!=null:
				var tangent: PackedFloat32Array = PackedFloat32Array()
				tangent.resize(base.size()*4)
				shape[Mesh.ARRAY_TANGENT] = tangent
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface,shapes)
		mesh.surface_set_material(i,part.mesh.surface_get_material(i))
	part.mesh = mesh

# Progress is zero with the sole seated and one when the toes are clear.
# Pitch about the forefoot before moving the ankle toward the wearer.
static func passage(progress: float, sandal: bool) -> Vector3:
	var rock: float = smoothstep(0,.46,progress)
	var slide: float = smoothstep(.045,.67,progress) if sandal else smoothstep(.18,.91,progress)
	var up: float = smoothstep(.64,1,progress)
	var pitch: float = (.062 if sandal else .595)*rock
	# World-space ball of the sock at the avatar's 1.115 scale.
	var base: Vector3 = Vector3(0,-.091,-.155)
	var roll: Vector3 = base-Basis(Vector3.RIGHT,-pitch)*base
	var height: float = roll.y+(.001 if sandal else .012)*slide
	var depth: float = roll.z+(.133 if sandal else .084)*slide
	return Vector3(lerpf(-pitch,-.14,up),lerpf(height,.147,up),lerpf(depth,.105,up))

static func flex(part: MeshInstance3D, progress: float) -> void:
	part.set_blend_shape_value(0,smoothstep(.01,.23,progress)*smoothstep(.99,.74,progress))
	part.set_blend_shape_value(1,smoothstep(.015,.12,progress)*smoothstep(.46,.17,progress))
