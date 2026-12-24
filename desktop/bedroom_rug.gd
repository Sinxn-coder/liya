extends MeshInstance3D
## Low-pile rug. Mesh and walking surfaces share a scalloped outline.
const CENTER: Vector2 = Vector2(-.295,.601)
const RADII: Vector2 = Vector2(1.32,.814)
const HEIGHT: float = .008
const LOBES: int = 18
const RIPPLE: float = .022
const SEGMENTS: int = LOBES*24

static func rim(angle: float) -> float:
	return 1.+RIPPLE*cos(LOBES*angle)

static func inside_edge(inset: float) -> float:
	return .0008+(HEIGHT-.0008)*smoothstep(0.,.047,inset)

static func elevation(at: Vector3) -> float:
	var p: Vector2 = (Vector2(at.x,at.z)-CENTER)/RADII
	var radius: float = p.length()
	if radius>1.+RIPPLE:
		return 0.
	if radius<.92:
		return HEIGHT
	var inset: float = rim(atan2(p.y,p.x))-radius
	return inside_edge(inset) if inset>=0. else 0.

static func near_rug(at: Vector3) -> bool:
	# Allow space for a shoe whose ankle has not crossed the edge yet.
	return absf(at.x-CENTER.x)<RADII.x+.27 and absf(at.z-CENTER.y)<RADII.y+.27

func build(floor_finish: ShaderMaterial) -> void:
	name = "KittenRug"
	position = Vector3(CENTER.x,0.,CENTER.y)
	floor_finish.set_shader_parameter("rug_area",Vector4(CENTER.x,CENTER.y,RADII.x,RADII.y))
	floor_finish.set_shader_parameter("rug_scallop",Vector2(LOBES,RIPPLE))
	floor_finish.set_shader_parameter("kitten",preload("res://surfaces/kitten_rug.svg"))
	floor_finish.set_shader_parameter("rug_wool",preload("res://surfaces/rough_linen_diff_1k.jpg"))
	floor_finish.set_shader_parameter("rug_loops",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
	var points: PackedVector3Array = PackedVector3Array([Vector3.UP*HEIGHT])
	var normals: PackedVector3Array = PackedVector3Array([Vector3.UP])
	var art: PackedVector2Array = PackedVector2Array([Vector2(.5,.5)])
	var trim: PackedVector2Array = PackedVector2Array([Vector2(1.,-1.)])
	var faces: PackedInt32Array = PackedInt32Array()
	# UV2 holds the inset and negative perimeter coordinate for the binding.
	var arc: float = 0.
	var from: Vector2 = Vector2(RADII.x*rim(0.),0.)
	var profile: Array[float] = [.19,.11,.065,.047,.034,.024,.014,.006,0.]
	for i: int in SEGMENTS+1:
		var angle: float = TAU*i/SEGMENTS
		var unit: Vector2 = Vector2.from_angle(angle)
		var edge: Vector2 = unit*RADII*rim(angle)
		arc += edge.distance_to(from)
		from = edge
		var start: int = points.size()
		var prev: int = start-profile.size()
		for j: int in profile.size():
			var inset: float = profile[j]
			var p: Vector2 = unit*(rim(angle)-inset)
			var slope: float = (inside_edge(inset+.002)-inside_edge(inset-.002))/.004
			var normal: Vector2 = unit/RADII*slope
			points.append(Vector3(p.x*RADII.x,inside_edge(inset),p.y*RADII.y))
			normals.append(Vector3(normal.x,1.,normal.y).normalized())
			art.append(Vector2(.5,.5)-p/2.06)
			trim.append(Vector2(inset,-1.-arc))
			if i>0:
				if j==0:
					faces.append_array(PackedInt32Array([0,prev,start]))
				else:
					faces.append_array(PackedInt32Array([prev+j-1,prev+j,start+j,start+j, start+j-1,prev+j-1]))
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = art
	data[Mesh.ARRAY_TEX_UV2] = trim
	data[Mesh.ARRAY_INDEX] = faces
	var carpet: ArrayMesh = ArrayMesh.new()
	carpet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh = carpet
	set_surface_override_material(0,floor_finish)
