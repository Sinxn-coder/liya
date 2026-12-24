extends RefCounted

# Four independently moving sections per rear guide. The upper eight samples
# stay attached to the scalp; the rest are integrated in world space.
const GROUPS: int = 56
const POINTS: int = 17
var rest: PackedVector3Array = PackedVector3Array()
var pos: PackedVector3Array = PackedVector3Array()
var previous: PackedVector3Array = PackedVector3Array()
var lengths: PackedFloat32Array = PackedFloat32Array()
var field: Image = Image.create(GROUPS,POINTS,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var last: Transform3D
var ready: bool = false
var visible_offset: PackedVector3Array = PackedVector3Array()

func _init(vertices: PackedVector3Array) -> void:
	rest.resize(GROUPS*POINTS)
	for i: int in 2814:
		for k: int in POINTS:
			rest[(i%GROUPS)*POINTS+k] += vertices[(i*25+8+k)*2]-Vector3(0,1.371563,.024711)
	for g: int in GROUPS:
		for k: int in POINTS:
			var j: int = g*POINTS+k
			rest[j] /= 51.0 if g<14 else 50.0
			lengths.append(rest[j].distance_to(rest[j-1]) if k>0 else 0.0)
	pos.resize(rest.size())
	visible_offset.resize(rest.size())
	previous.resize(rest.size())
	texture = ImageTexture.create_from_image(field)

func update(step: float, world: Transform3D, rig: Skeleton3D, motion: RefCounted) -> void:
	var reset: bool = not ready or world.origin.distance_to(last.origin)>.25
	var inverse: Basis = rig.global_basis.inverse()
	var chest: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[3])
	var rear: Vector3 = chest.basis.z.normalized()
	var across: Vector3 = chest.basis.x.normalized()
	var scale: float = world.basis.x.length()
	var steer: Vector3 = (world.origin-last.origin).limit_length(.046)
	var peak: float = 0
	for g: int in GROUPS:
		var start: int = g*POINTS
		var density: float = .5+.5*sin(g*2.39996)
		var friction: float = exp(-step*(10+6*density))
		var anchor: Vector3 = world*rest[start]
		pos[start] = anchor
		previous[start] = anchor
		for k: int in range(1,POINTS):
			var j: int = start+k
			var t: float = float(k)/(POINTS-1)
			var target: Vector3 = world*rest[j]
			var natural: Vector3 = world.basis*(rest[j]-rest[j-1])
			var old: Vector3 = target if reset else pos[j]
			var momentum: Vector3 = Vector3.ZERO if reset else old-previous[j]
			var transport: Vector3 = target-last*rest[j] if not reset else Vector3.ZERO
			var carry: Vector3 = steer*.85+(transport-steer)*.61
			var force: Vector3 = (target-old-carry)*(31+46*density+112*(1-t))
			force += Vector3.DOWN*(3.6+2.3*t)
			var predicted: Vector3 = old+carry+momentum*friction+force*step*step
			# Restoring curvature is stronger near the crown. Lower links keep
			# their momentum through the reversal of a step or a head turn.
			var parent: Vector3 = pos[j-1]
			var direction: Vector3 = (predicted-parent).normalized()
			var basis_dir: Vector3 = natural.normalized()
			var limit: float = .21+.65*t+.12*density
			var angle: float = basis_dir.angle_to(direction)
			if angle>limit:
				direction = basis_dir.slerp(direction,limit/angle)
			var strength: float = .075+.18*density+.38*(1-t)*(1-t)
			direction = direction.lerp(basis_dir,strength).normalized()
			if k>1:
				var axis: Vector3 = (parent-pos[j-2]).normalized()
				direction = direction.lerp(axis,.24).normalized()
			var length: float = lengths[j]*scale
			var point: Vector3 = parent+direction*length
			var side: float = absf((point-chest.origin).dot(across))
			var margin: float = (.178-.34*side)*smoothstep(0,.48,t)
			var gap: float = margin-(point-chest.origin).dot(rear)
			if gap>0:
				point = parent+(point+rear*gap-parent).normalized()*length
			previous[j] = old+carry
			pos[j] = point
			var raw: Vector3 = inverse*(point-target)
			var desired: Vector3 = Vector3(raw.x*.48,raw.y*.28,raw.z*.19).limit_length(.029*t)
			visible_offset[j] = Vector3.ZERO if reset else visible_offset[j].lerp(desired,1-exp(-step*(5.0+2.5*density)))
			var d: Vector3 = visible_offset[j]
			peak = maxf(peak,absf(d.z))
			field.set_pixel(g,k,Color(d.x,d.y,d.z,1))
	if Engine.get_physics_frames()%60==0 and "--hair-review" in OS.get_cmdline_user_args():
		print("Chain depth offset ",peak)
	texture.update(field)
	last = world
	ready = true
