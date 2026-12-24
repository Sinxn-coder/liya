extends "res://seated_rig.gd"
## Linked draw track. The two carriers travel equal distances in opposite
## directions. LIYA steers the leading ring with the fixed loop on the left.
const Route = preload("res://wardrobe_walk.gd")
const START: Vector3 = Vector3(-.095,0.,.53)
const FACE: float = PI*.5
const WRIST: int = 12
const GRASP: Vector3 = Vector3(-.068,-.020,0.)
const GRIP: Array[Vector4] = [
	Vector4(46.,79.,45.,-2.),Vector4(53.,86.,44.,0.),Vector4(49.,83.,41.,0.),
	Vector4(42.,67.,42.,2.),Vector4(18.,16.,12.,5.)
]
var at_window: bool = false
var moving: bool = false
var route: Route
const Cord = preload("res://curtain_cord.gd")
const REST: Vector3 = Vector3(-1.769,0.,1.405)
const STROKE: float = .84
const REGRIP: float = .98
var cord: Cord
var hand_y: float
var strokes: int
var returning: float
var origin: Vector3
var end: Vector3
var elapsed: float
var approach: float
var duration: float
var initial: float
var target: float
var drawn: float
var contact: float
var reach: float
var across: float
var grip_error: float
var surfaces: Array[ShaderMaterial] = []

func collect_finishes(actor: Actor, garment: MeshInstance3D) -> void:
	surfaces.clear()
	for mesh: MeshInstance3D in actor.rig.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or (mesh==garment and not garment.visible):
			continue
		for i: int in mesh.mesh.get_surface_count():
			var material: ShaderMaterial = mesh.get_active_material(i) as ShaderMaterial
			if material and material.shader and material.shader.resource_path.get_file() in [
				"free3.gdshader","garments.gdshader","sweater.gdshader","strands.gdshader","shorts_change.gdshader"]:
				if not surfaces.has(material):
					surfaces.append(material)
	if actor.hair_motion.material and not surfaces.has(actor.hair_motion.material):
		surfaces.append(actor.hair_motion.material)

func tint(color: Vector3) -> void:
	for material: ShaderMaterial in surfaces:
		material.set_shader_parameter("window_tint",color)

func begin(source: Actor, feet: Route, loop: Cord, current: float, wanted: float) -> void:
	rig = source.rig
	motion = source.motion
	cord = loop
	route = feet
	route.clear()
	elapsed = 0.
	grip_error = 0.
	reach_error = 0.
	initial = current
	target = wanted
	drawn = initial
	end = REST
	origin = REST if at_window else START
	approach = 0.
	if not at_window:
		route.plan(REST-origin,FACE,FACE)
		approach = route.out_seconds
	strokes = maxi(1,ceili(absf(target-initial)*Cord.TRAVEL/.439))
	duration = STROKE*strokes+REGRIP*(strokes-1)
	at_window = true
	moving = true
	advance(0.)

func advance(dt: float) -> void:
	elapsed += dt
	var t: float = elapsed-approach
	var pulling: float = t-1.06
	var stride: float = STROKE+REGRIP
	var stroke: int = clampi(floori((pulling+REGRIP*.5)/stride),0,strokes-1)
	var local: float = pulling-stroke*stride
	var phase: float = smoothstep(.0,STROKE,local)
	var release: float = pulling-duration
	var side: float = signf(target-initial)
	across = (stroke+phase)/strokes
	drawn = lerpf(initial,target,across)
	reach = smoothstep(-.14,.69,t)*(1.-smoothstep(.27,1.03,release))
	contact = smoothstep(-.31,-.018,local)*(1.-smoothstep(STROKE+.036,STROKE+.243,local))
	# At full draw each stroke moves 43 cm of beads through the guide.
	# Release before returning the hand, keeping the loop still on return.
	var up: float = smoothstep(STROKE+.19,STROKE+REGRIP-.21,pulling)
	returning = sin(PI*up) if strokes>1 else 0.
	var length: float = absf(target-initial)*Cord.TRAVEL/strokes
	hand_y = 1.558-length*(phase+stroke-(up if strokes>1 else 0.))
	var tension: float = smoothstep(-.13,.19,local)*(1.-smoothstep(STROKE-.02,STROKE+.21,local))
	var extension: float = .069-.033*phase
	cord.pose(drawn,side,hand_y,extension*tension)
	if t<0.:
		route.sample(lerpf(Route.OUT,Route.ARRIVE,elapsed/approach))
		return
	route.clear()
	route.yaw = FACE
	route.headings.fill(FACE)
	route.offset = REST-origin
	if release>=1.08:
		moving = false

func pose_torso(actor: Actor) -> void:
	var glance: float = smoothstep(-.64,.53,elapsed-approach)
	var effort: float = (1.558-hand_y)*reach
	var turn: float = .064*reach+.05*effort
	for id: int in [1,2]:
		actor.desk_pose.rotate_joint(rig,motion.bones[id],Vector3(-.092*reach+.093*effort,turn,-.056*reach))
	for id: int in [4,5]:
		var gaze: float = glance*(.135-.17*reach+.115*sin(.82*actor.elapsed))
		actor.desk_pose.rotate_joint(rig,motion.bones[id],Vector3(.105*glance-.48*effort,gaze,-.02*reach))

# Closest approach of each of the three finger segments to the vertical
# run of beads. Work in the wrist frame, including the rig's import scale.
func finger_distance(actor: Actor, digit: int, bend: float = 0.) -> float:
	var world: Transform3D = rig.global_transform
	var first: int = actor.fingers.bones[3*digit]
	var root: Transform3D = rig.get_bone_global_pose(first)
	var p: Vector3 = world*root.origin
	var hinge: Vector3 = (world.basis*root.basis.z).normalized()
	var last: Vector3 = p
	var nearest: float = INF
	for i: int in range(1,4):
		var id: int = actor.fingers.bones[digit*3+mini(i,2)]
		var bone: Transform3D = rig.get_bone_global_pose(id)
		var tip: Vector3 = bone.origin
		if i==3:
			tip = bone*(rig.get_bone_rest(id).origin.normalized()*.018)
		var end_point: Vector3 = p+(world*tip-p).rotated(hinge,bend)
		var u: Vector2 = Vector2(last.x-cord.grip.x,last.z-cord.grip.z)
		var v: Vector2 = Vector2(end_point.x-cord.grip.x,end_point.z-cord.grip.z)
		nearest = minf(nearest,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,u,v).length())
		last = end_point
	return nearest

func oppose_thumb(actor: Actor, strength: float) -> void:
	# Move the thumb around the opposite side of the uppermost bead.
	# Both phalanx lengths come from the character's original hand rig.
	var wrist: Transform3D = rig.get_bone_global_pose(motion.bones[WRIST])
	var axis: Vector3 = (rig.global_basis*wrist.basis).inverse()*Vector3.UP
	var base: int = actor.fingers.bones[12]
	var root: Vector3 = wrist.affine_inverse()*rig.get_bone_global_pose(base).origin
	var a: float = rig.get_bone_rest(actor.fingers.bones[13]).origin.length()
	var b: float = rig.get_bone_rest(actor.fingers.bones[14]).origin.length()
	var pad: Vector3 = GRASP+axis*(.036/maxf(.64,-axis.z))+Vector3(.013,-.006,0.)
	var line: Vector3 = pad-root
	var u: Vector3 = line.normalized()
	var x: float = (line.length_squared()+a*a-b*b)/(2.*line.length())
	var arc: Vector3 = Vector3(.68,-.17,-1.).slide(u).normalized()
	var joint1: Vector3 = root+u*x+arc*sqrt(maxf(0.,a*a-x*x))
	var directions: Array[Vector3] = [joint1-root,pad-joint1,Vector3(-.006,-.016,.004)]
	for i: int in 3:
		var id: int = actor.fingers.bones[12+i]
		var next: int = actor.fingers.bones[mini(14,13+i)]
		var current: Vector3 = rig.get_bone_global_pose(id).basis*rig.get_bone_rest(next).origin
		motion.orient(id,current,wrist.basis*directions[i],strength)

func pose_hand(actor: Actor) -> void:
	if reach<.0001:
		return
	var aim: Vector3 = to_local(cord.grip)+returning*Vector3(-.054,0.,.129)
	var finger: Vector3 = Vector3(-.13,0.,-1.).normalized()
	var dorsal: Vector3 = Vector3.LEFT.slide(finger).normalized()
	var palm: Basis = Basis(-finger,dorsal,-finger.cross(dorsal))
	var pole: Vector3 = Vector3(-.89,lerpf(-.85,-.19,smoothstep(1.18,1.56,hand_y)),.19)
	var pad: Vector3 = GRASP*rig.global_basis.get_scale()
	var hand: Transform3D = supported_hand(WRIST,Transform3D(palm,aim-palm*pad),pad,pole)
	var rest: Array[Quaternion] = []
	for slot: int in range(10,13):
		rest.append(rig.get_bone_pose_rotation(motion.bones[slot]))
	arm(WRIST,hand.origin,hand.basis,pole)
	for i: int in 3:
		var bone: int = motion.bones[10+i]
		rig.set_bone_pose_rotation(bone,rest[i].slerp(rig.get_bone_pose_rotation(bone),reach))
	for d: int in 5:
		var close: float = smoothstep(.048*(d%4),.94,contact)
		var open: Vector4 = Vector4(10.,12.+2.*d,6.,(d-1.5)*3.)
		var grip: Vector4 = GRIP[d]
		if close>.0 and d<4:
			# Stop each finger at its own pad radius. The wrist pitches
			# downward on the pull so the little finger meets the cord first.
			actor.fingers.set_digit(0,d,grip,1.,4.)
			var limit: float = .0083+[.007,.0073,.0068,.0062][d]
			var low: float = -.38
			var high: float = .25
			for iteration: int in 7:
				var mid: float = .5*(low+high)
				if finger_distance(actor,d,mid)>limit:
					low = mid
				else:
					high = mid
			grip.x += rad_to_deg(low)
		actor.fingers.set_digit(0,d,open.lerp(grip,close),reach,4.*close)
	if contact>.01:
		oppose_thumb(actor,smoothstep(.02,.99,contact))
	if contact>.999:
		var wrist: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[WRIST])
		grip_error = maxf(grip_error,to_local(wrist*GRASP).distance_to(aim))
