extends SceneTree

const Agent = preload("res://liya.gd")
const DT: float = 1./60.
var a: Agent = Agent.new()
var rig: Skeleton3D
var m: RefCounted
var failures: int = 0
var soles: Array[PackedVector3Array] = []
var hand_data: Array
var hands: Array[PackedInt32Array] = [PackedInt32Array(),PackedInt32Array()]
var binds: Array[int] = []
var skin: Skin

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures<6:
			push_error(reason)

func joint(slot: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(m.bones[slot]).origin)

func check_shorts() -> void:
	var source: Node3D = a.local_model("free3",Agent.FREE3_SHA256)
	if not source:
		check(false,"Reviewed Free3 mesh missing")
		return
	var original: MeshInstance3D = source.find_child("Body",true,false)
	var current: MeshInstance3D = a.avatar.find_child("Body",true,false)
	var found: bool = false
	for i: int in original.mesh.get_surface_count():
		var fabric: StandardMaterial3D = original.mesh.surface_get_material(i) as StandardMaterial3D
		if not fabric or "Onepiece" not in fabric.resource_name:
			continue
		found = true
		var src: Array = original.mesh.surface_get_arrays(i)
		var dst: Array = current.mesh.surface_get_arrays(i)
		# The existing Free3 seat correction is shared with the shorts.
		# Nothing else, including the new waist curve, may alter their cut.
		var points: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var actual: PackedVector3Array = dst[Mesh.ARRAY_VERTEX]
		check(points.size()==actual.size(),"Shorts vertex count changed")
		for j: int in mini(points.size(),actual.size()):
			var expected: Vector3 = points[j]
			expected.z += preload("res://hip_fit.gd").offset(expected,false)
			check(actual[j].distance_to(expected)<.000001,"Shorts changed outside seat fit")
		for slot: int in [Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			check(src[slot]==dst[slot],"Shorts changed at array "+str(slot))
		var active: StandardMaterial3D = current.get_active_material(i) as StandardMaterial3D
		var base: StandardMaterial3D = current.mesh.surface_get_material(i) as StandardMaterial3D
		check(active!=null and active.albedo_color==fabric.albedo_color and active.albedo_texture!=null and active.albedo_texture==base.albedo_texture,"Shorts material replaced")
		print("SHORTS Free3 ",src[Mesh.ARRAY_VERTEX].size()," vertices and ",src[Mesh.ARRAY_INDEX].size()/3," triangles")
	check(found,"Original shorts surface missing")
	source.free()

func sample_skin() -> void:
	var body: MeshInstance3D = a.avatar.find_child("Body",true,false)
	skin = body.skin
	hand_data = body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = hand_data[Mesh.ARRAY_VERTEX]
	for i: int in verts.size():
		var p: Vector3 = verts[i]
		if absf(p.x)>.544:
			hands[int(p.x>0.)].append(i)
	for i: int in skin.get_bind_count():
		var label: String = skin.get_bind_name(i)
		binds.append(rig.find_bone(label) if label else skin.get_bind_bone(i))
	for i: int in 2:
		var points: PackedVector3Array = PackedVector3Array()
		var shoe: Mesh = a.shoes.worn[i].mesh
		var rest: Transform3D = rig.get_bone_global_rest(m.bones[8+7*i]).affine_inverse()
		for section: int in shoe.get_surface_count():
			var vertices: PackedVector3Array = shoe.surface_get_arrays(section)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in vertices:
				points.append(rest*v)
		soles.append(points)

func skin_floor(side: int) -> Vector2:
	var matrices: Array[Transform3D] = []
	for i: int in binds.size():
		matrices.append(rig.global_transform*rig.get_bone_global_pose(binds[i])*skin.get_bind_pose(i))
	var points: PackedVector3Array = hand_data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = hand_data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = hand_data[Mesh.ARRAY_WEIGHTS]
	var stride: int = ids.size()/points.size()
	var lowest: Vector2 = Vector2(INF,INF)
	for i: int in hands[side]:
		var p: Vector3 = points[i]
		var y: float = 0.
		for j: int in stride:
			var k: int = stride*i+j
			y += (matrices[ids[k]]*p).y*weights[k]
		var zone: int = int(absf(p.x)>.617)
		lowest[zone] = minf(lowest[zone],y)
	return lowest

func lowest(side: int, frame: Transform3D) -> float:
	var y: float = INF
	var axis: Vector3 = frame.basis.transposed().y
	for v: Vector3 in soles[side]:
		y = minf(y,axis.dot(v))
	return y+frame.origin.y

func advance(clip: String, speed: float = 0.) -> void:
	var direction: Vector3 = {"left step":Vector3.LEFT,"right step":Vector3.RIGHT,"backward":Vector3.BACK}.get(clip,Vector3.ZERO)
	a.position += a.basis*direction*speed*DT
	m.change(clip)
	m.update(DT,speed*DT,0.,0.)
	if m.palm_support:
		a.legs.clear_floor(m,0.,false)
	else:
		a.legs.apply(DT,m,0.,a.global_transform,false)
	a.fingers.reset_palms()
	a.fingers.update(DT,clip,0.,0.,false,m)
	a.hand_clearance.apply(DT,rig,m,false,0.)
	a.deformation.apply()

func seat() -> void:
	var pins: Array[Vector3] = []
	var peak: float = 0.
	var spacing: float = INF
	var low: float = INF
	var flat: float = 0.
	var shift: float = 0.
	var last: Array[Vector3] = []
	var pads: Vector2 = Vector2(INF,INF)
	var shoe_gap: float = INF
	for label: String in ["floor","crossed","floor","recline","floor","crossed"]:
		for f: int in 166:
			advance(label)
			if pins.is_empty():
				pins = [joint(12),joint(19)]
				last = [joint(8),joint(15)]
			var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(joint(7),joint(8),joint(14),joint(15))
			spacing = minf(spacing,pair[0].distance_to(pair[1]))
			for i: int in 2:
				var foot: int = 8+7*i
				var frame: Transform3D = rig.global_transform*rig.get_bone_global_pose(m.bones[foot])
				peak = maxf(peak,pins[i].distance_to(joint(foot+4)))
				shift = maxf(shift,last[i].distance_to(frame.origin))
				last[i] = frame.origin
				if f%20==0:
					var gap: Vector2 = skin_floor(i)
					pads = pads.min(gap)
					check(gap.x<.002 and gap.y<.002 and gap.x>-.0005 and gap.y>-.0005,"Palm raised or buried "+str(gap))
				if f%4==0:
					var floor_y: float = lowest(i,frame)
					low = minf(low,floor_y)
					if f>122:
						flat = maxf(flat,floor_y)
				if label=="crossed" and f%5==0:
					var hip: Vector3 = joint(13-7*i)
					var knee: Vector3 = joint(14-7*i)
					var ankle: Vector3 = joint(15-7*i)
					for j: int in range(0,soles[i].size(),37):
						var p: Vector3 = frame*soles[i][j]
						var thigh_gap: float = p.distance_to(Geometry3D.get_closest_point_to_segment(p,hip,knee))-.066
						var calf_gap: float = p.distance_to(Geometry3D.get_closest_point_to_segment(p,knee,ankle))-.049
						shoe_gap = minf(shoe_gap,minf(thigh_gap,calf_gap))
		if label=="crossed":
			print("Fold knees ",joint(7)," ",joint(14)," feet ",joint(8)," ",joint(15))
	print("SEAT mm | wrist drift ",peak*1000," palm and digit min ",pads*1000," shin axes ",spacing*1000," shoe clearance ",shoe_gap*1000," floor min ",low*1000," settled max ",flat*1000," ankle delta ",shift*1000)
	check(peak<.001,"Palm slid")
	check(shoe_gap>.002,"Slipper entered the opposite leg envelope")
	check(low>-.001 and flat<.005,"Foot not grounded")
	check(shift<.04 and spacing>.091,"Leg path discontinuity or crossing")

func interrupt() -> void:
	for clip: String in ["floor","crossed","floor","crossed","floor"]:
		for frame: int in 48:
			var before: Vector3 = joint(8)
			advance(clip)
			check(before.distance_to(joint(8))<.033,"Ankle popped on reversal")
	for frame: int in 135:
		advance("rest")
	for frame: int in 215:
		advance("wait")
		if frame<65:
			continue
		var top: Transform3D = rig.global_transform*rig.get_bone_global_pose(m.bones[12])
		var under: Transform3D = rig.global_transform*rig.get_bone_global_pose(m.bones[19])
		var upper_hand: Vector3 = top*Vector3(-.068,0.,0.)
		var lower_hand: Vector3 = under*Vector3(.054,0.,0.)
		var biceps: Vector3 = Geometry3D.get_closest_point_to_segment(upper_hand,joint(17),joint(18))
		var elbow: Vector3 = joint(11)
		check(upper_hand.distance_to(biceps)<.098 and lower_hand.distance_to(elbow)<.092,"Wait lost sleeve contact")
		check(lower_hand.y<elbow.y and under.basis.y.normalized().dot(Vector3.DOWN)>.8,"Wait palm facing away")

func travel() -> void:
	a.rotation.y = .72
	a.position = Vector3.ZERO
	for clip: String in ["backward","left step","right step"]:
		for f: int in 95:
			advance("rest")
		var span: float = INF
		var floor_gap: float = 0.
		var drift: float = 0.
		var locked: Array[Vector3] = [Vector3.INF,Vector3.INF]
		var lift: Vector2 = Vector2.ZERO
		var rate: float = .69 if clip=="backward" else .46
		for f: int in 245:
			advance(clip,minf(rate,(f+1)*DT*3.7))
			span = minf(span,a.basis.x.dot(joint(15)-joint(8)))
			var steps: RefCounted = a.legs.steps
			for i: int in 2:
				var frame: Transform3D = rig.global_transform*rig.get_bone_global_pose(m.bones[8+7*i])
				var gap: float = lowest(i,frame)
				lift[i] = maxf(lift[i],gap)
				if steps.height[i]<.00001:
					floor_gap = maxf(floor_gap,absf(gap-.003))
				if steps.height[i]>.00001 or absf(steps.pitch[i])>.0001:
					locked[i] = Vector3.INF
				elif locked[i].is_finite():
					drift = maxf(drift,locked[i].distance_to(frame.origin))
				else:
					locked[i] = frame.origin
		print(clip," mm | span ",span*1000," flat drift ",drift*1000," contact error ",floor_gap*1000," peak height ",lift*1000)
		check(drift<.002 and floor_gap<.002 and span>.123 and minf(lift.x,lift.y)>.035,"Stride failed "+clip)

func studio() -> void:
	a.position = Vector3.ZERO
	a.rotation = Vector3.ZERO
	m.change("studio")
	var anchor: Vector3 = Vector3.ZERO
	var highest: Vector2 = Vector2(-INF,-INF)
	var lowest_y: Vector2 = Vector2(INF,INF)
	var drift: float = 0.
	var lift: float = 0.
	var prev: Vector3 = Vector3.ZERO
	var max_delta: float = 0.
	# The regular home cache includes slipper soles. Studio uses socks.
	var legs: RefCounted = preload("res://legs.gd").new(rig)
	legs.cache_soles(a.avatar.find_child("Body",true,false) as MeshInstance3D)
	for frame: int in 999:
		m.update(DT,0.,0.,0.)
		if frame<60:
			continue
		if frame==60:
			anchor = joint(8)
			prev = joint(19)
		drift = maxf(drift,anchor.distance_to(joint(8)))
		max_delta = maxf(max_delta,prev.distance_to(joint(19)))
		prev = joint(19)
		lift = maxf(lift,joint(15).y-anchor.y)
		for i: int in 2:
			var joints: Array[Transform3D] = []
			for k: int in 3:
				joints.append(rig.global_transform*rig.get_bone_global_pose(m.bones[7+7*i+k])*legs.inverse_rest[3*i+k])
			var level: float = INF
			for j: int in legs.soles[i].size():
				var v: Vector3 = legs.soles[i][j]
				var w: Vector3 = legs.influences[i][j]
				var h: float = (joints[1]*v).y*w.y
				if w.x>0.:
					h += (joints[0]*v).y*w.x
				if w.z>0.:
					h += (joints[2]*v).y*w.z
				level = minf(level,h)
			highest[i] = maxf(highest[i],level)
			lowest_y[i] = minf(lowest_y[i],level)
	print("STUDIO mm | sock range ",lowest_y*1000," to ",highest*1000," support drift ",drift*1000," heel lift ",lift*1000," peak wrist step ",max_delta*1000)
	check(drift<.001 and lift>.035 and max_delta<.045,"Studio support or hand path failed")
	check(minf(lowest_y.x,lowest_y.y)>-.001 and highest.x<.003,"Studio sock contact failed")

func idle_gesture() -> void:
	for frame: int in 75:
		advance("rest")
	var peak: float = 0.
	var before: Vector3 = joint(19)
	var reach: float = INF
	for frame: int in 564:
		m.update(DT,0.,0.,0.)
		a.legs.apply(DT,m,0.,a.global_transform,false)
		a.fingers.reset_palms()
		a.fingers.update(DT,"rest",0.,0.,false,m)
		var left: Vector3 = joint(8)
		var right: Vector3 = joint(15)
		a.upper_motion.update(DT,rig,m,a.fingers,true,true)
		var t: float = a.upper_motion.time
		var collar: bool = a.upper_motion.studio and t>2.18 and t<5.64
		a.hand_clearance.apply(DT,rig,m,collar,0.,not a.upper_motion.active)
		if collar:
			reach = minf(reach,joint(19).distance_to(joint(4)))
		check(left.distance_to(joint(8))<.00001 and right.distance_to(joint(15))<.00001,"Idle changed foot placement")
		peak = maxf(peak,before.distance_to(joint(19)))
		before = joint(19)
	print("HOME mm | wrist step ",peak*1000," neck distance ",reach*1000)
	check(peak<.05 and reach<.215 and not a.upper_motion.active,"Idle gesture failed")
	a.upper_motion.subtle = 0
	for frame: int in 305:
		advance("rest")
		a.upper_motion.update(DT,rig,m,a.fingers,true,true)
	check(a.upper_motion.studio,"Collar gesture did not start")
	before = joint(19)
	advance("walk",.12)
	a.upper_motion.update(DT,rig,m,a.fingers,false,true)
	check(before.distance_to(joint(19))<.05 and not a.upper_motion.active,"Gesture did not release into walk")

func run() -> void:
	var eye: Camera3D = Camera3D.new()
	var door: StaticBody3D = StaticBody3D.new()
	root.add_child(eye)
	root.add_child(door)
	root.add_child(a)
	a.set_physics_process(false)
	a.setup(eye,door)
	a.rotation = Vector3.ZERO
	a.legs.house_mats = false
	a.legs.sample_floor = false
	rig = a.rig
	m = a.motion
	if not m.tracks.has("tuck") or a.shoes.worn.size()<2:
		push_error("Build the Free3 library and indoor footwear first")
		quit(1)
		return
	check_shorts()
	sample_skin()
	seat()
	interrupt()
	travel()
	studio()
	idle_gesture()
	print("SUPPORT errors ",failures)
	quit(int(failures>0))
