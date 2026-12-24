extends RefCounted
## Fit the exposed waist to the original white shorts in the skeleton's
## rest pose. The two pieces then use the same pelvic and spine weights.
const COUNT: int = 128
const CENTER: Vector3 = Vector3(0.,0.,-.014)
const LOW: float = .922
const HIGH: float = .957
const ROLL: Array[Vector2] = [
	Vector2(-.002,-.002),Vector2(0.,.001),Vector2(.002,.0021),
	Vector2(.006,.0016),Vector2(.012,.0013),Vector2(.020,.0016),
	Vector2(.028,.0017),Vector2(.033,.002),Vector2(.035,.0011),
	Vector2(.036,-.001),Vector2(.035,-.004),Vector2(.032,-.007)
]
var profile: PackedVector3Array = PackedVector3Array()

func measure(shorts: Array) -> void:
	var points: PackedVector3Array = shorts[Mesh.ARRAY_VERTEX]
	var faces: PackedVector3Array = PackedVector3Array()
	for j: int in shorts[Mesh.ARRAY_INDEX]:
		faces.append(points[j]*1000.)
	var shell: TriangleMesh = TriangleMesh.new()
	shell.create_from_faces(faces)
	for i: int in COUNT:
		var a: float = TAU*i/COUNT
		var ray: Vector3 = Vector3(sin(a),0.,-cos(a))
		var radii: Vector3 = Vector3.ZERO
		for k: int in 3:
			var level: float = [.902,LOW,.940][k]
			var pivot: Vector3 = (CENTER+Vector3.UP*level)*1000.
			var hit: Dictionary = shell.intersect_segment(pivot+ray*220.,pivot)
			if hit.is_empty():
				# A seam can fall exactly on a split UV edge.
				hit = shell.intersect_segment(pivot+ray.rotated(Vector3.UP,.001)*220.,pivot)
			if hit.is_empty():
				push_error("Missing white shorts seam at "+str(i))
				return
			radii[k] = pivot.distance_to(hit.position)*.001
		profile.append(radii)

func radius(a: float, y: float) -> float:
	var u: float = fposmod(a,TAU)*COUNT/TAU
	var j: int = floori(u)%COUNT
	var r: Vector3 = profile[j].lerp(profile[(j+1)%COUNT],u-floorf(u))
	if y<LOW:
		return lerpf(r.x,r.y,(y-.902)/(LOW-.902))
	if y<.94:
		return lerpf(r.y,r.z,(y-LOW)/(.94-LOW))
	# Ease out the upward taper at the rolled edge.
	return r.z+clampf(r.z-r.y,-.012,.002)*.58*smoothstep(.936,HIGH,y)

static func spine(a: float,y: float) -> float:
	var forward: float = smoothstep(-.70,.98,cos(a))
	return lerpf(.045,.38,forward)+.18*smoothstep(.919,.973,y)

func tucked(p: Vector3) -> Vector3:
	var ray: Vector3 = Vector3(p.x,0.,p.z-CENTER.z)
	var a: float = atan2(ray.x,-ray.z)
	var contact: float = radius(a,p.y)-.0045
	var distance: float = lerpf(contact,ray.length(),smoothstep(.954,1.014,p.y))
	return CENTER+Vector3.UP*p.y+ray.normalized()*distance

func tuck_skin(data: Array) -> void:
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	for j: int in vertices.size():
		var p: Vector3 = vertices[j]
		if p.y>=1.014:
			continue
		var a: float = atan2(p.x,CENTER.z-p.z)
		var along: Vector3 = Vector3(cos(a),0.,sin(a))*.0006
		var tangent: Vector3 = tucked(p+along)-tucked(p-along)
		var up: Vector3 = tucked(p+Vector3.UP*.0006)-tucked(p-Vector3.UP*.0006)
		var retain: float = smoothstep(.954,1.014,p.y)
		normals[j] = up.cross(tangent).normalized().lerp(normals[j],retain).normalized()
		vertices[j] = tucked(p)
		if p.y<.995:
			var k: int = j*4
			var blend: float = lerpf(spine(a,p.y),weights[k+1],smoothstep(.96,.995,p.y))
			bones[k+1] = 1
			weights[k] = 1.-blend
			weights[k+1] = blend
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights

func rolled_edge() -> Array:
	var points: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	var bones: PackedInt32Array = PackedInt32Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for row: int in ROLL.size():
		var edge: Vector2 = ROLL[row]
		for i: int in COUNT+1:
			var a: float = TAU*i/COUNT
			var y: float = LOW+edge.x-.002*cos(a)
			var r: float = radius(a,y)+edge.y
			var blend: float = spine(a,y)
			points.append(CENTER+Vector3(sin(a)*r,y,-cos(a)*r))
			uvs.append(Vector2(a,edge.x))
			bones.append_array(PackedInt32Array([0,1,0,0]))
			weights.append_array(PackedFloat32Array([1.-blend,blend,0.,0.]))
			if row>0 and i>0:
				var b: int = points.size()-1
				var t: int = b-COUNT-1
				indices.append_array(PackedInt32Array([t-1,t,b,b,b-1,t-1]))
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_INDEX] = indices
	return data

func fit(base: ArrayMesh, shorts: Array) -> ArrayMesh:
	measure(shorts)
	if profile.size()!=COUNT:
		return base
	var cut: ArrayMesh = ArrayMesh.new()
	for i: int in base.get_surface_count():
		var fabric: ShaderMaterial = base.surface_get_material(i) as ShaderMaterial
		var data: Array = base.surface_get_arrays(i)
		if fabric.get_shader_parameter("finish")==35:
			tuck_skin(data)
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		cut.surface_set_material(i,fabric)
	var elastic: ShaderMaterial = ShaderMaterial.new()
	elastic.shader = preload("res://waistband.gdshader")
	cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rolled_edge())
	cut.surface_set_material(base.get_surface_count(),elastic)
	return cut
