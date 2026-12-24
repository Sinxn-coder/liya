extends RefCounted

# A rest-space displacement grid deforms the cover, turnback and seam together.
# Each sample is 5 cm apart on the original bed, including the hanging edges.
const N: int = 41
const STEP: float = .05
const ORIGIN: Vector2 = Vector2(-1.,-.6)
const HISTORY: int = 16
var field: Image = Image.create(N,N,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var rest: PackedVector3Array = PackedVector3Array()
var current: PackedVector3Array = PackedVector3Array()
var speed: PackedVector3Array = PackedVector3Array()
var goals: PackedVector3Array = PackedVector3Array()
var dirty: bool = true
var weights: PackedFloat32Array = PackedFloat32Array()
var coords: PackedVector2Array = PackedVector2Array()
var history: Array[Dictionary] = []
var panels: Array[PackedVector3Array] = []
var widths: Array[int] = []
var reach: float = .37
var fold: float = 0.
var keep_lift: bool = false
var active: bool = false
var awake: float = 0.
var movement: Vector3 = Vector3.ZERO
var grip: Vector3
var last_fold: float = 0.
var sheet: Array[ShaderMaterial] = []

func setup(obj: MeshInstance3D, mattress: Array) -> void:
	for mat: ShaderMaterial in mattress:
		sheet.append(mat)
	for array: PackedVector3Array in [rest,current,speed,goals]:
		array.resize(N*N)
	weights.resize(N*N)
	for j: int in N:
		for i: int in N:
			coords.append(ORIGIN+STEP*Vector2(i,j))
	texture = ImageTexture.create_from_image(field)
	obj.extra_cull_margin = 1.28
	for i: int in obj.mesh.get_surface_count():
		var mat: ShaderMaterial = obj.get_surface_override_material(i) as ShaderMaterial
		mat.set_shader_parameter("duvet",true)
		mat.set_shader_parameter("offsets",texture)
		var kind: String = obj.mesh.surface_get_material(i).resource_name
		if kind=="Sage" or kind=="Lining":
			cache_panel(obj.mesh.surface_get_arrays(i),kind=="Lining")

func cache_panel(arrays: Array, cuff: bool) -> void:
	# Read the original cutting pattern in metres. Pick on a subsampled copy of
	# the outer surface, so a second grab follows the already rearranged quilt.
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var rows: int = 31 if cuff else 198
	var width: int = 38
	var points: PackedVector3Array = PackedVector3Array()
	points.resize(width*(32 if cuff else 34))
	points.fill(Vector3.INF)
	for i: int in uv.size():
		var x: int = roundi(uv[i].x*222./2.09)
		var y: int = roundi(uv[i].y*rows/(.25 if cuff else 1.735))
		if x%6 or (not cuff and y%6) or x<0 or x>222 or y<0 or y>rows:
			continue
		var k: int = roundi(x/6.)+width*(y if cuff else roundi(y/6.))
		var p: Vector3 = vertices[i]
		var old: Vector3 = points[k]
		if not old.is_finite() or exterior_score(p)>exterior_score(old):
			points[k] = p
	assert(not points.has(Vector3.INF),"Sewn grid does not match bed.glb")
	panels.append(points)
	widths.append(width)

func exterior_score(p: Vector3) -> float:
	return p.y+maxf(0.,absf(p.x)-.66)+maxf(0.,p.z-.96)

func offset_at(p: Vector3) -> Vector3:
	var cell: Vector2 = ((Vector2(p.x,p.z)-ORIGIN)/STEP).clamp(Vector2.ZERO,Vector2.ONE*(N-1.001))
	var i: int = floori(cell.x)+N*floori(cell.y)
	var uv: Vector2 = cell-cell.floor()
	return current[i].lerp(current[i+1],uv.x).lerp(current[i+N].lerp(current[i+N+1],uv.x),uv.y)

func pick(origin: Vector3, ray: Vector3, max_distance: float) -> Vector3:
	var best: Vector3 = Vector3.INF
	for panel: int in panels.size():
		var source: PackedVector3Array = panels[panel]
		var width: int = widths[panel]
		var points: PackedVector3Array = source.duplicate()
		for i: int in points.size():
			points[i] += offset_at(source[i])
		for i: int in points.size()-width:
			if i%width==width-1:
				continue
			for k: int in 2:
				var a: int = i+k*(width+1)
				var b: int = i+1
				var c: int = i+width
				var hit: Variant = Geometry3D.ray_intersects_triangle(origin,ray,points[a],points[b],points[c])
				if hit==null:
					continue
				var contact: Vector3 = hit
				var distance: float = origin.distance_to(contact)
				if distance>=max_distance:
					continue
				var ab: Vector3 = points[b]-points[a]
				var ac: Vector3 = points[c]-points[a]
				var normal: Vector3 = ab.cross(ac)
				var d: Vector3 = contact-points[a]
				var divisor: float = maxf(1.e-14,normal.length_squared())
				var u: float = d.cross(ac).dot(normal)/divisor
				var v: float = ab.cross(d).dot(normal)/divisor
				best = source[a]*(1.-u-v)+source[b]*u+source[c]*v
				max_distance = distance
	return best

func checkpoint() -> void:
	history.append({"rest":rest.duplicate(),"fold":fold})
	if history.size()>HISTORY:
		history.pop_front()

func undo() -> void:
	cancel()
	if history.is_empty():
		return
	var previous: Dictionary = history.pop_back()
	rest = previous.rest
	fold = previous.fold
	dirty = true
	awake = 1.2

func reset() -> void:
	cancel()
	checkpoint()
	fold = 0.
	rest.fill(Vector3.ZERO)
	dirty = true
	awake = 1.2

func drop() -> void:
	cancel()
	checkpoint()
	for i: int in rest.size():
		rest[i].y = 0.
	dirty = true
	awake = 1.2

func set_fold(value: float) -> void:
	fold = clampf(value,0.,1.)
	dirty = true
	awake = 1.2

func begin(point: Vector3) -> void:
	grip = point
	active = true
	movement = Vector3.ZERO
	var center: Vector2 = Vector2(point.x,point.z)
	for i: int in coords.size():
		weights[i] = exp(-coords[i].distance_squared_to(center)/(reach*reach))

func set_move(delta: Vector3) -> void:
	var side: Vector2 = Vector2(delta.x,delta.z).limit_length(.81*reach)
	movement = Vector3(side.x,clampf(delta.y,-.60,.62),side.y)
	dirty = true
	awake = 1.2

func cancel() -> void:
	active = false
	movement = Vector3.ZERO
	dirty = true
	awake = 1.2

func release() -> void:
	if active and movement.length_squared()>.00001:
		checkpoint()
		for i: int in rest.size():
			var next: Vector3 = rest[i]+movement*weights[i]
			if not keep_lift:
				next.y = rest[i].y
			rest[i] = bound(next)
	cancel()

func bound(v: Vector3) -> Vector3:
	var xz: Vector2 = Vector2(v.x,v.z).limit_length(.39)
	return Vector3(xz.x,clampf(v.y,0.,.62),xz.y)

func limit_slope(a: int,b: int) -> void:
	# Cap changes between neighbouring samples before gathering the fabric.
	# Repeated pulls in the same direction must not invert the surface.
	var diff: Vector3 = goals[b]-goals[a]
	var slope: Vector3 = Vector3(.46,1.95,.46)*STEP
	goals[b] = goals[a]+diff.clamp(-slope,slope)

func rebuild() -> void:
	for i: int in coords.size():
		goals[i] = local_target(i)
	for i: int in goals.size():
		if i%N>0:
			limit_slope(i-1,i)
		if i>=N:
			limit_slope(i-N,i)
	for i: int in range(goals.size()-1,-1,-1):
		if i%N<N-1:
			limit_slope(i+1,i)
		if i<goals.size()-N:
			limit_slope(i+N,i)
	for i: int in coords.size():
		var q: Vector2 = coords[i]
		var z: float = q.y+goals[i].z
		var top: float = (1.-smoothstep(.61,.78,absf(q.x)))*(1.-smoothstep(.81,1.075,q.y))
		var phase: float = 18.3*q.y+1.35*sin(5.*q.x)+.4*sin(15.*q.x)
		var ridge: float = fold*top*(.067+.055*cos(phase))
		var rumple: float = top*minf(.055,Vector2(goals[i].x,goals[i].z).length()*.17)*(.6+.4*cos(21.*q.x+phase))
		goals[i].y += ridge+rumple
		goals[i].z += maxf(0.,1.045-z)*fold*.65
	dirty = false

func local_target(i: int) -> Vector3:
	var q: Vector2 = coords[i]
	var pull: Vector3 = bound(rest[i]+movement*weights[i]) if active else rest[i]
	# Let the skirt swing outward. Keep it outside the mattress when pulled in.
	var dx: float = pull.x
	if dx*q.x<0.:
		dx *= 1.-smoothstep(.37,.73,absf(q.x))
	var dz: float = pull.z
	if dz<0.:
		dz *= smoothstep(-.47,-.04,q.y)*(1.-smoothstep(.61,1.04,q.y))
	else:
		dz *= 1.-smoothstep(.55,1.06,q.y)
	return Vector3(dx,pull.y,dz)

func advance(dt: float) -> void:
	if awake<=0.:
		return
	if dirty:
		rebuild()
	awake -= dt
	var rate: float = 23. if active else 12.
	var decay: float = exp(-rate*dt)
	for i: int in current.size():
		var goal: Vector3 = goals[i]
		var error: Vector3 = current[i]-goal
		var step: Vector3 = (speed[i]+rate*error)*dt
		speed[i] = (speed[i]-step*rate)*decay
		var next: Vector3 = goal+(error+step)*decay
		if awake<=0.:
			next = goal
			speed[i] = Vector3.ZERO
		next.y = maxf(0.,next.y)
		current[i] = next
		field.set_pixel(i%N,floori(i/float(N)),Color(next.x,next.y,next.z,1.))
	texture.update(field)
	last_fold = lerpf(last_fold,fold,1.-exp(-dt*10.))
	for mat: ShaderMaterial in sheet:
		mat.set_shader_parameter("turnback",last_fold)
