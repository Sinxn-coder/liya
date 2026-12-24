extends RefCounted

# Free3 bind coordinates in metres. Fade out below the eyes and ahead of the ears.
static func contour(p: Vector3) -> Vector3:
	var x: float = absf(p.x)
	var mask: float = smoothstep(-.005,.039,-p.z)*(1-smoothstep(1.393,1.414,p.y))
	var chin: float = (1-smoothstep(1.340,1.366,p.y))*(1-smoothstep(.016,.049,x))
	var cheek: float = exp(-pow((p.y-1.385)/.022,2))*smoothstep(.015,.053,x)
	var jaw: float = exp(-pow((p.y-1.357)/.016,2))*smoothstep(.011,.038,x)
	var width: float = signf(p.x)*(.0036*cheek+.0018*jaw)
	var shaped: Vector3 = p+mask*Vector3(width,.0046*chin,-.0028*cheek-.0013*chin)
	# Round the narrow tip, blending back into the bridge and upper lip.
	var nose: float = smoothstep(1.383,1.394,p.y)*(1-smoothstep(1.401,1.413,p.y))
	nose *= (1-smoothstep(.003,.011,x))*smoothstep(.069,.081,-p.z)
	var projection: float = maxf(0,-p.z-.079)
	var tip: float = smoothstep(0,.010,projection)
	shaped.x += p.x*.31*nose
	shaped.y += .0011*tip*nose
	shaped.z += nose*(.32*projection-.00085*exp(-pow((p.y-1.405)/.004,2)))
	return shaped

static func sculpt(source: ArrayMesh) -> ArrayMesh:
	var result: ArrayMesh = ArrayMesh.new()
	result.blend_shape_mode = source.blend_shape_mode
	for i: int in source.get_blend_shape_count():
		result.add_blend_shape(source.get_blend_shape_name(i))
	for i: int in source.get_surface_count():
		var surface: Array = source.surface_get_arrays(i)
		var shapes: Array[Array] = source.surface_get_blend_shape_arrays(i)
		if "Face_00_SKIN" in source.surface_get_material(i).resource_name:
			var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
			for j: int in points.size():
				var p: Vector3 = points[j]
				var q: Vector3 = contour(p)
				if p==q:
					continue
				points[j] = q
				# Transform the authored smooth normals with the local deformation.
				var dx: Vector3 = contour(p+Vector3.RIGHT*.0001)-q
				var dy: Vector3 = contour(p+Vector3.UP*.0001)-q
				var dz: Vector3 = contour(p+Vector3.BACK*.0001)-q
				var jacobian: Basis = Basis(dx,dy,dz).scaled(Vector3.ONE*10000)
				var n: Vector3 = normals[j]
				normals[j] = (jacobian.inverse().transposed()*n).normalized()
				if source.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					for shape: Array in shapes:
						shape[Mesh.ARRAY_VERTEX][j] += q-p
						shape[Mesh.ARRAY_NORMAL][j] += normals[j]-n
			surface[Mesh.ARRAY_VERTEX] = points
			surface[Mesh.ARRAY_NORMAL] = normals
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface,shapes,{},source.surface_get_format(i))
		result.surface_set_material(i,source.surface_get_material(i))
	return result
