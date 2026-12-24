extends "res://seated_rig.gd"
## Approach in room space. After the closing step, use the stance as the
## reference for both feet, even while the hips move onto the cushion.
const Sofa = preload("res://sofa.gd")
const Route = preload("res://wardrobe_walk.gd")
const Rug = preload("res://bedroom_rug.gd")
const Pull = preload("res://pocket_pull.gd")
var pull: Pull
const Reading = preload("res://sofa_reading.gd")
var reading: Reading = Reading.new()
const Rest = preload("res://bed_rest.gd")
var sleep: Rest = Rest.new()
var facing_goal: float = 0.

func _init() -> void:
	add_child(reading)
	add_child(sleep)

const Contact = preload("res://cushion_contact.gd")
const START: Vector3 = Vector3(-.095,0.,.53)
const SETTLED: float = 2.34
const FLOOR: float = .003
# Rest-space contact envelope measured on the indoor sandal. Y is
# height above its flat sole, Z is distance from the ankle.
const SOLE_EDGE: Array[Vector3] = [
	Vector3(.00845,.00604,-.17090),Vector3(.00183,.00535,-.16799),
	Vector3(.02241,.00374,-.15866),Vector3(.03255,.00165,-.14232),
	Vector3(.03703,.00043,-.12492),Vector3(.043,0.,-.102),
	Vector3(.046,0.,-.074),Vector3(.046,0.,-.048),Vector3(.043,0.,-.018),
	Vector3(.038,0.,.018),Vector3(.020,.00016,.04870),Vector3(.002,.00072,.05301)
]
# Tread and toe rocker of the six wardrobe lasts, in the same ankle frame.
const SHOE_EDGE: Array[Vector3] = [
	Vector3(.002,.007,-.169),Vector3(.021,.0035,-.158),
	Vector3(.029,.0017,-.148),Vector3(.034,.0006,-.138),
	Vector3(.036,0.,-.123),Vector3(.039,0.,-.100),
	Vector3(.040,0.,-.074),Vector3(.040,0.,-.050),
	Vector3(.038,0.,-.023),Vector3(.032,0.,.012),
	Vector3(.021,0.,.034),Vector3(.002,0.,.0444),Vector3(.002,.001,.051)
]
var contact_edge: Array[Vector3] = SOLE_EDGE
var sofa: Sofa
var active: bool = false
var sitting: bool = false
var origin: Vector3
var mark: Vector3
var approach: float
var walk_speed: float = 1.
var pace: float = 1.
var time: float
var bend: float
var down: float
var rest: float
var load_fraction: float
var travel: float
var lean: float
var shift: float
var hair: ShaderMaterial
var rise: float
var seat_patch: Contact
var back_patch: Contact
var from_wardrobe: bool = false
var doorway: float = 0.
var skirt: bool = false
var train_shadow: Vector4 = Vector4.ZERO

func floor_height(at: Vector3) -> float:
	if at.z< -2.43:
		# The main door has a 6 mm oak sill. Beyond it the oak boards
		# are flush, also along the extended line of the dressing door.
		var edge: float = maxf(absf(at.z+2.689)-.101,absf(at.x-1.058)-.468)
		return FLOOR+.006*(1.-smoothstep(-.012,.028,edge))
	# Each sole leaves the rug on its own footfall. Only the foot over
	# the pocket door's brass sill needs to clear that raised surface.
	if not from_wardrobe or at.x<2.15:
		return FLOOR+Rug.elevation(at)
	var rug: Vector2 = (Vector2(at.x,at.z)-Vector2(3.90,-1.02))/Vector2(1.138,.765)
	var carpet: float = .012*(1.-smoothstep(.94,1.08,rug.length()))
	var sill: float = .007*(1.-smoothstep(.14,.22,absf(at.x-2.39)))
	return FLOOR+maxf(carpet,sill)

func sole_floor(at: Vector3, heading: float, pitch: float, size: float) -> float:
	# The nose can reach the brass sill while the heel is still on oak.
	# Sample both edges of the rubber sole and its upturned toe in the
	# footprint frame. The arc and pivot height are added by the walk.
	var threshold: bool = absf(at.z+2.689)<.34 and absf(at.x-1.058)<.68
	var flat: bool = (not from_wardrobe or at.x<1.92 or at.z< -2.60) and not threshold and not Rug.near_rug(at)
	if flat and pitch==0.:
		return FLOOR
	var level: float = -INF
	var frame: Basis = Basis(Vector3.UP,heading)
	var depth: float = Route.pivot_z(pitch)
	var c: float = cos(pitch)
	var s: float = sin(pitch)
	for point: Vector3 in contact_edge:
		var rise: float = point.y*c+(depth-point.z)*s
		if flat:
			level = maxf(level,FLOOR-rise*size)
			continue
		var z: float = depth+(point.z-depth)*c+point.y*s
		for sign_x: float in [-1.,1.]:
			var sample: Vector3 = at+frame*Vector3(point.x*sign_x,0.,z)*size
			level = maxf(level,floor_height(sample)-rise*size)
	return level

func dress_pose(mesh: Mesh, seat_weight: float = -1., seat_edge: Vector3 = Vector3.ZERO) -> void:
	var hip: int = motion.bones[0]
	var bind: Transform3D = rig.get_bone_global_rest(hip)*rig.get_bone_global_pose(hip).affine_inverse()
	var legs: PackedVector3Array = PackedVector3Array()
	for slot: int in [6,13,7,14,8,15]:
		legs.append(rig.get_bone_global_pose(motion.bones[slot]).origin)
	var seat: Vector3 = rig.to_local(seat_edge if seat_weight>=0. else sofa.global_position+Vector3(0.,.449,-.413))
	var pose: Vector4 = Vector4(seat_weight if seat_weight>=0. else smoothstep(.32,.69,time),doorway,seat.y,seat.z)
	# The hem follows the hips while walking, then fans out over both
	# slippers. Move the soft contact shadow with the same blend.
	var centre: Vector3 = (legs[0]+legs[1])*.5
	centre = rig.to_global(centre.lerp((legs[4]+legs[5])*.5,pose.x))
	train_shadow = Vector4(centre.x,centre.z,.403-.12*doorway,lerpf(.389,.215,pose.x))
	for i: int in mesh.get_surface_count():
		var fabric: ShaderMaterial = mesh.surface_get_material(i) as ShaderMaterial
		fabric.set_shader_parameter("lap_pose",pose)
		fabric.set_shader_parameter("lap_bind",bind)
		var recline: float = maxf(reading.clock,sleep.clock)
		fabric.set_shader_parameter("reading_pose",smoothstep(.72,1.68,recline))
		fabric.set_shader_parameter("reading_tuck",smoothstep(1.87,2.95,recline))
		fabric.set_shader_parameter("lap_legs",legs)

func contacts() -> void:
	if time<.85:
		sofa.support_actor()
		return
	var frame: Transform3D = sofa.global_transform.affine_inverse()*rig.global_transform
	seat_patch.measure(rig,frame)
	back_patch.measure(rig,frame)
	reading.support_points(seat_patch.points)
	var hip: Vector3 = frame*rig.get_bone_global_pose(motion.bones[0]).origin
	sofa.support_actor(hip,lean*rest,load_fraction)
	sofa.contact_points(seat_patch.points,back_patch.points)
	if hair:
		hair.set_shader_parameter("sofa_back",Vector2(sofa.global_position.z+.094+sofa.back_depth,load_fraction))

func begin(source: Actor, seat: Sofa, route: Route, start: Vector3, facing: float, door: Pull = null, bed: Rest.Linen = null) -> void:
	pull = door
	rig = source.rig
	hair = source.hair_motion.material
	motion = source.motion
	if not seat_patch:
		var body: MeshInstance3D = source.avatar.find_child("Body",true,false) as MeshInstance3D
		seat_patch = Contact.new()
		back_patch = Contact.new()
		for section: int in body.mesh.get_surface_count():
			var material: String = body.mesh.surface_get_material(section).resource_name
			if "Onepiece" in material or "Bottoms" in material:
				seat_patch.bind(rig,body,section,false)
			elif "Tops" in material:
				back_patch.bind(rig,body,section,true)
	sofa = seat
	sofa.stand(true)
	sofa.support_actor()
	active = true
	sitting = true
	origin = start
	from_wardrobe = start.x>2.48
	pace = walk_speed
	time = 0.
	rise = 0.
	lean = seat.lean
	shift = 0.
	var offset: float = (seat.side-.5)*.42
	seat.side = .5
	mark = seat.global_position+Vector3(offset,0.,-.655)
	facing_goal = 0.
	if bed:
		mark = bed.global_position+Vector3(bed.stance_offset,0.,bed.ENTRY_Z)
		facing_goal = -PI*.5
		sleep.begin(bed,source)
	route.clear()
	var beside: bool = bed and absf(mark.z-origin.z)<.075 and absf(mark.x-origin.x)<.055
	if beside or (not bed and origin.distance_to(mark)<.52):
		mark = origin
		approach = 0.
		route.yaw = facing_goal+angle_difference(facing_goal,facing)
		route.headings.fill(route.yaw)
	else:
		var stop: bool = pull!=null and pull.active and from_wardrobe
		route.to_seat(origin,pull.stance if stop else mark,facing,from_wardrobe,pace,sin(.84*source.elapsed),stop,bed!=null)
		approach = route.out_seconds
		route.sample(Route.OUT)
	advance(0.,route,false)

func finish() -> void:
	sleep.finish()
	reading.reset()
	active = false
	sitting = false
	sofa.release_actor()
	if hair:
		hair.set_shader_parameter("sofa_back",Vector2.ZERO)

func advance(dt: float, route: Route, facing_front: bool) -> void:
	if sleep.bed:
		sleep.advance(dt,time>=SETTLED,sitting)
	if not sitting:
		reading.wanted = false
	reading.advance(dt,time>=SETTLED)
	if reading.wanted and reading.clock<=0. and (not reading.book or not reading.book.visible):
		reading.seat = sofa
		reading.prop()
	elif not reading.wanted and reading.clock<=0. and reading.book:
		reading.book.hide()
	if route.stop_at_pull and approach<=0. and route.active:
		if pull.active:
			return
		origin = pull.stance
		route.to_seat(origin,mark,PI*.5,true,pace,0.,false,sleep.bed!=null)
		approach = route.out_seconds
	if approach>0.:
		# Advance the current stride clock without restarting either foot.
		# Even at a brisk setting, allow time for the closing pivot.
		pace = move_toward(pace,walk_speed,dt*1.6)
		var pivot: float = smoothstep(.17,1.53,approach)
		var rate: float = lerpf(minf(pace,1.13),pace,pivot)
		approach = maxf(0.,approach-dt*rate)
		if approach>0.:
			route.sample(lerpf(Route.OUT,Route.ARRIVE,1.-approach/route.out_seconds))
		elif route.stop_at_pull:
			route.sample(Route.ARRIVE-.000001)
			route.touchdown = -1
			pull.planted = true
		else:
			route.clear()
			route.yaw = route.rack_yaw
			route.headings.fill(route.yaw)
	elif facing_front and reading.clock<=0. and sleep.clock<=0.:
		# Allow a little extra time for the toe to settle before flexion.
		time = move_toward(time,SETTLED if sitting else 0.,dt*(1. if sitting else 1.14))
	rise = lerpf(rise,0. if sitting else 1.,1.-exp(-dt*5.))
	lean = lerpf(lean,sofa.lean,1.-exp(-dt*3.7))
	down = smoothstep(.34,1.34,time)
	load_fraction = smoothstep(1.25,1.61,time)
	rest = smoothstep(1.36,2.28,time)
	bend = smoothstep(.09,.87,time)*(1.-smoothstep(1.03,1.98,time))
	var target: float = (sofa.side-.5)*.158
	shift = lerpf(shift,target*rest,1.-exp(-dt*4.))
	var distance: float = sofa.global_position.z-mark.z
	# Slide back the last few centimetres only when she settles against
	# the backrest. Keep the forward-leaning posture clear of it.
	var depth: float = .203-(.113*lean+.018*smoothstep(.52,1.,lean))*rest
	depth += (.117+.046*rise)*(1.-smoothstep(1.26,1.95,time))
	travel = (distance-depth)*smoothstep(.38,1.52,time)
	if sleep.bed:
		# Keep the same seat on the mattress as the feet plant safely
		# outside the collision shell of the hanging duvet.
		travel = (mark.x-sleep.bed.global_position.x-.600)*smoothstep(.38,1.55,time)
		lean = 0.
		shift = 0.

func lower_body(actor: Actor) -> void:
	if time<=0.:
		return
	# First counterbalance with the chest, then take weight on the thighs.
	# Match the foam displacement in the sofa's local coordinate system.
	var low: float = .587-load_fraction*(.071-.013*lean*rest)
	if sleep.bed:
		low = .657-.045*load_fraction
	var hip: Vector3 = joint(0)
	var sink: float = .011*sin(PI*load_fraction)
	var anchor: Vector3 = Vector3(lerpf(hip.x,shift,down),lerpf(hip.y,low,down)-sink,travel+hip.z*(1.-down))
	rig.global_position += global_basis*(anchor-hip)
	actor.desk_pose.rotate_joint(rig,motion.bones[0],Vector3(-.21*bend+.087*rest*lean,0.,-.19*shift))

func footprint(i: int) -> Vector3:
	# Once supported, settle each foot separately. Bring them back under
	# the knees before rising. No lateral motion while the sole is loaded.
	var step: float = smoothstep(1.51+.35*i,1.93+.35*i,time)
	var s: float = -1. if i==0 else 1.
	return Vector3(-s*.016*step,.027*sin(PI*step),(-.039+.032*s)*step)

func pose_torso(actor: Actor) -> void:
	if time<=0.:
		return
	var balance: float = -(.58+.19*rise)*bend+(-.126+.301*lean)*rest
	balance += .119*smoothstep(.48,1.,lean)*rest
	var breathe: float = sin(1.68*actor.elapsed)
	var roll: float = -.91*shift+.017*rest*sin(.67*actor.elapsed)
	for i: int in 3:
		var part: float = [.58,.31,.11][i]
		var pitch: float = balance*part+rest*(.006*breathe-.011*i)
		actor.desk_pose.rotate_joint(rig,motion.bones[1+i],Vector3(pitch,.51*shift*part,roll*part))
	var nod: float = (.47+.096*rise)*bend-.15*rest*lean-.17*smoothstep(.05,.4,time)*(1.-down)
	for j: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,motion.bones[j],Vector3(nod*.5,-.61*shift,-.26*roll))

func pose_hand(actor: Actor, i: int) -> void:
	var amount: float = smoothstep(.16+i*.10,.82+i*.10,time)
	if amount<=0.:
		return
	var slot: int = 12+7*i
	var s: float = -1. if i==0 else 1.
	var hip: Vector3 = joint(slot-6)
	var knee: Vector3 = joint(slot-5)
	var place: float = smoothstep(.63+.105*i-.17*rise,1.19+.11*i-.21*rise,time)
	var along: float = .80-rest*(.107+.137*lean+.025*s)
	var thigh: Vector3 = hip.lerp(knee,along)
	var support: Vector3 = Vector3.UP.slide(hip.direction_to(knee)).normalized()
	var cloth: float = .018 if skirt else 0.
	var contact: Vector3 = thigh+support*(.082+cloth+.005*lean*rest)+Vector3.RIGHT*s*.005
	# Carry the hands outside the legs on the way down. Stagger the two
	# palm contacts so the second arm can still balance the moving trunk.
	var carry: Vector3 = joint(slot-2)+Vector3(.059*s,-.454,-.261)
	if sleep.bed:
		# Keep the mattress-side hand free to brace before the feet rise.
		# The knee is moving under it even while she is still seated.
		carry.x += .046*s
		contact += support*.043+Vector3.RIGHT*s*.089
	contact = carry.lerp(contact,place)
	contact.y += .043*sin(PI*place)
	var slope: float = (knee.y-hip.y)/maxf(.16,hip.z-knee.z)
	var forward: Vector3 = Vector3(-s*(.19+.16*place),lerpf(-.59,slope-.21,place),-1.)
	if sleep.bed:
		forward.x = .07*s
	var x: Vector3 = forward.normalized()*s
	var y: Vector3 = Vector3.UP.slide(x).normalized()
	var palm: Basis = Basis(x,y,x.cross(y))
	var pivot: Vector3 = Vector3(.085*s,0.,0.)
	var pole: Vector3 = Vector3(.33*s,-.86,.63)
	var goal: Transform3D = Transform3D(palm,contact-palm*pivot)
	var hand: Transform3D = supported_hand(slot,goal,pivot,pole)
	var old: Array[Quaternion] = []
	for k: int in range(slot-2,slot+1):
		old.append(rig.get_bone_pose_rotation(motion.bones[k]))
	arm(slot,hand.origin,hand.basis,pole)
	for k: int in 3:
		var id: int = motion.bones[slot-2+k]
		rig.set_bone_pose_rotation(id,old[k].slerp(rig.get_bone_pose_rotation(id),amount))
	for d: int in 5:
		var finger: Vector4 = Vector4(6.+d,11.+d*2.,6.,(d-1.5)*2.4)
		if d==4:
			finger = Vector4(8.,11.,6.,6.)
		else:
			finger = finger.lerp(Vector4(2.+d,5.+d,3.,finger.w),place)
		actor.fingers.set_digit(i,d,finger,amount,0.)
