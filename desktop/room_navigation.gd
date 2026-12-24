extends RefCounted
## Plan in the same collision world that moves LIYA. Only the active leg of a
## trip is planned. A closed door is a real obstacle until the grip opens it.
# Twelve centimetres leaves a sample in the narrow window aisle. Continuous
# capsule sweeps validate shortcuts and both off-grid interaction endpoints.
const CELL: float = .12
const BOUNDS: Rect2i = Rect2i(-17,-81,62,102)
const OFFSET: Vector2 = Vector2(0.,-.02)
const HEIGHT: Vector3 = Vector3(0.,.87,0.)
const MAX_REPLANS: int = 6
var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var grid: AStarGrid2D
var path: Array[Vector3] = []
var facing: float
var cost: float
var opening: bool
var hinged: bool
var tried_handle: bool
var elapsed: float
var scan: float
var retries: int
var target: Vector3

func begin(viewer: CharacterBody3D, actor: PhysicsBody3D, radius: float, retry: bool) -> void:
	if not query.shape:
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = radius+.016
		capsule.height = 1.70
		query.shape = capsule
		query.collision_mask = viewer.collision_mask
	query.exclude = [viewer.get_rid(),actor.get_rid()]
	grid = null
	opening = false
	hinged = false
	tried_handle = false
	scan = .16
	if not retry:
		elapsed = 0.
		retries = 0
	else:
		retries += 1
	path = []
	cost = INF

func free_at(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	query.transform = Transform3D(Basis.IDENTITY,p+HEIGHT)
	query.motion = Vector3.ZERO
	return space.intersect_shape(query,1).is_empty()

func clear_segment(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	if not free_at(space,b):
		return false
	if a.distance_squared_to(b)<.000001:
		return true
	query.transform = Transform3D(Basis.IDENTITY,a+HEIGHT)
	query.motion = b-a
	var sweep: PackedFloat32Array = space.cast_motion(query)
	return sweep.size()==2 and sweep[0]>=.9999

func point(cell: Vector2i) -> Vector3:
	var p: Vector2 = Vector2(cell)*CELL+OFFSET
	return Vector3(p.x,0.,p.y)

func sample_floor(space: PhysicsDirectSpaceState3D) -> void:
	grid = AStarGrid2D.new()
	grid.region = BOUNDS
	grid.cell_size = Vector2.ONE*CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for z: int in range(BOUNDS.position.y,BOUNDS.end.y):
		for x: int in range(BOUNDS.position.x,BOUNDS.end.x):
			var id: Vector2i = Vector2i(x,z)
			var p: Vector3 = point(id)
			# There is no floor beyond the side room's exterior walls.
			if (p.x>2.48 and p.z>.88) or (p.x>3.86 and p.z< -4.72) or not free_at(space,p):
				grid.set_point_solid(id)

func nearest(space: PhysicsDirectSpaceState3D, p: Vector3) -> Vector2i:
	var center: Vector2i = Vector2i(((Vector2(p.x,p.z)-OFFSET)/CELL).round())
	var best: Vector2i = BOUNDS.end
	var distance: float = INF
	for x: int in range(center.x-2,center.x+3):
		for y: int in range(center.y-2,center.y+3):
			var id: Vector2i = Vector2i(x,y)
			if not BOUNDS.has_point(id) or grid.is_point_solid(id):
				continue
			var d: float = p.distance_squared_to(point(id))
			if d<distance and clear_segment(space,p,point(id)):
				distance = d
				best = id
	return best

func route(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> Array[Vector3]:
	if not free_at(space,end):
		return []
	if clear_segment(space,start,end):
		return [end]
	if not grid:
		sample_floor(space)
	var a: Vector2i = nearest(space,start)
	var b: Vector2i = nearest(space,end)
	if a==BOUNDS.end or b==BOUNDS.end:
		return []
	var cells: Array[Vector2i] = grid.get_id_path(a,b)
	if cells.is_empty():
		return []
	# Keep the exact interaction point and remove stair steps only when
	# the entire body can pass between both ends of the shortcut.
	var result: Array[Vector3] = []
	var at: Vector3 = start
	var first: int = 0
	while not clear_segment(space,at,end):
		var index: int = cells.size()-1
		while index>=first and not clear_segment(space,at,point(cells[index])):
			index -= 1
		if index<first:
			return []
		at = point(cells[index])
		result.append(at)
		first = index+1
	result.append(end)
	return result

func consider(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3, face: float, penalty: float = 0.) -> void:
	if start.distance_to(end)+penalty>=cost:
		return
	var trial: Array[Vector3] = route(space,start,end)
	if trial.is_empty():
		return
	var length: float = penalty
	var at: Vector3 = start
	for p: Vector3 in trial:
		length += at.distance_to(p)
		at = p
	if length<cost:
		path = trial
		facing = face
		cost = length
		target = end

func passable(space: PhysicsDirectSpaceState3D, start: Vector3, remaining: Array[Vector3]) -> bool:
	var at: Vector3 = start
	for p: Vector3 in remaining:
		if not clear_segment(space,at,p):
			return false
		at = p
	return true
