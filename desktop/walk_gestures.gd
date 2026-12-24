extends RefCounted
## Each arm follows the load transfer with its own lag. A gesture can
## borrow one arm for a moment without resetting the other arm's stride.
const Actor = preload("res://liya.gd")
const SeatedRig = preload("res://seated_rig.gd")
const Gown = preload("res://skirt_motion.gd")
const Joint = preload("res://joint_rotation.gd")
enum Action { BRUSH, UNFURL, BEND, CURL }

class Hand:
	var action: int
	var clock: float
	var duration: float
	var amount: float
	var swing: float
	var wrist: float
	var elbow: float
	var balance: float
	var follow: float
	var swing_rate: float
	var drift: Vector3
	var wave: float
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	func _init(i: int) -> void:
		rng.seed = 7451+431*i
		clock = -.48 if i==0 else -1.97
		duration = 1.20 if i==0 else 1.44
		action = Action.BRUSH if i==0 else Action.BEND
		wave = 2.85*i

var hands: Array[Hand] = [Hand.new(0),Hand.new(1)]
var blend: float = 0.
var pressure: PackedVector4Array = PackedVector4Array()

func reset() -> void:
	blend = 0.
	for h: Hand in hands:
		h.swing = 0.
		h.wrist = 0.
		h.elbow = 0.
		h.balance = 0.
		h.follow = 0.
		h.swing_rate = 0.
		h.drift = Vector3.ZERO
		h.amount = 0.

func update(dt: float, drive: float, swing: float, door: float, skirt: bool, roaming: bool, turn: float, inertia: Vector3) -> void:
	var walking: bool = drive>.03
	blend = move_toward(blend,1. if walking or roaming else 0.,dt*(3.6 if walking else 2.55))
	for i: int in 2:
		var h: Hand = hands[i]
		var other: Hand = hands[1-i]
		h.wave += dt*(1.91+.43*i+.43*drive)
		# The shoulder reverses first. The elbow follows, and the hand
		# finishes the arc as the other heel starts to bear weight.
		var old: float = h.swing
		h.swing = lerpf(old,swing*(-1. if i==0 else 1.),1.-exp(-dt*(32.-4.*i)))
		var speed: float = clampf((h.swing-old)/maxf(dt,.001),-9.,9.)
		h.swing_rate = lerpf(h.swing_rate,speed,1.-exp(-dt*18.))
		h.elbow = lerpf(h.elbow,h.swing,1.-exp(-dt*(23.-2.*i)))
		h.wrist = lerpf(h.wrist,h.elbow,1.-exp(-dt*(15.+2.*i)))
		var outside: float = clampf(turn*(1. if i==1 else -1.),-.6,.6)
		h.balance = lerpf(h.balance,outside,1.-exp(-dt*(11.+i)))
		h.follow = lerpf(h.follow,h.balance,1.-exp(-dt*(5.+i)))
		h.drift = h.drift.lerp(inertia,1.-exp(-dt*(9.+i)))
		if walking or h.clock>0.:
			h.clock += dt*(.87+.17*drive)
		if h.clock>=h.duration:
			h.clock = -h.rng.randf_range(1.05,2.85)
			h.duration = h.rng.randf_range(1.14,1.94)
			var choices: Array[int] = [Action.UNFURL,Action.CURL,Action.BEND]
			if skirt:
				choices.append(Action.BRUSH)
			choices.erase(h.action)
			if other.clock>-.56:
				choices.erase(other.action)
			h.action = choices[h.rng.randi_range(0,choices.size()-1)]
		if not skirt and h.action==Action.BRUSH:
			h.action = Action.UNFURL
		var phase: float = h.clock/h.duration
		h.amount = smoothstep(0.,.32,phase)*(1.-smoothstep(.64,1.,phase))
		if h.action==Action.BEND:
			h.amount *= 1.-.42*door

func fingers(actor: Actor, i: int, h: Hand, brush: float, bend: float) -> void:
	var unfold: float = h.amount if h.action==Action.UNFURL else 0.
	# Let the palm cup under the ring and little fingers. The index
	# stays looser and the thumb follows the palm rather than the tips.
	var cup: float = .34+.09*h.wrist+.21*bend+.12*sin(.78*h.wave)
	cup += .31*h.amount if h.action==Action.CURL else 0.
	cup *= 1.-.68*maxf(brush,unfold)
	actor.fingers.grip_arch(i,cup*blend,false)
	actor.fingers.flex_palm(i,.041+.047*cup,.006*h.swing_rate-.028*h.wrist,blend)
	for d: int in 5:
		var delayed: float = (h.clock-.033*(3-d))/h.duration
		var curl: float = 0.
		if h.action==Action.CURL:
			curl = smoothstep(.03,.37,delayed)*(1.-smoothstep(.53,.93,delayed))
		var flex: float = 1.6*sin(h.wave*1.53-.61*d)+3.1*h.wrist+bend*3.+curl*(8.+1.7*d)
		flex += (h.elbow-h.wrist)*(2.+1.3*d)+absf(h.balance)*2.
		var pose: Vector4 = Vector4(8.+2.4*d+flex,13.+3.3*d+1.26*flex,6.+1.7*d+.57*flex,(d-1.5)*1.5)
		pose = pose.lerp(Vector4(5.+d,7.+2.*d,3.+d,(d-1.5)*2.57),maxf(brush,unfold*.78))
		if d==4:
			pose = Vector4(10.+flex*.27,11.+flex*.32,7.+flex*.17,10.+unfold*4.-2.6*h.wrist)
		actor.fingers.set_digit(i,d,pose,blend,2.+4.*cup)

func finger_clearance(actor: Actor, i: int, hip: Vector3, knee: Vector3, s: float) -> float:
	# A curled fingertip can be several centimetres inside the wrist's
	# path. Resolve the worst pad along the outward axis, leaving the
	# fingers relaxed, even as the thigh comes forward under the palm.
	var gap: float = INF
	for d: int in 5:
		var tip: int = actor.fingers.bones[i*15+3*d+2]
		var pad: Vector3 = actor.rig.get_bone_global_pose(tip)*Vector3(.011*s,-.002,0.)
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(pad,hip,knee)
		gap = minf(gap,pad.distance_to(closest))
	return gap

func pose(actor: Actor, limits: SeatedRig, i: int, gown: Gown, door: float) -> void:
	if blend<=0.:
		return
	var h: Hand = hands[i]
	var rig: Skeleton3D = actor.rig
	var m: Actor.Motion = actor.motion
	var s: float = -1. if i==0 else 1.
	var a: int = m.bones[10+7*i]
	var b: int = m.bones[11+7*i]
	var c: int = m.bones[12+7*i]
	var shoulder: Vector3 = rig.get_bone_global_pose(a).origin
	var original: Array[Quaternion] = [rig.get_bone_pose_rotation(a),rig.get_bone_pose_rotation(b),rig.get_bone_pose_rotation(c)]
	var brush: float = h.amount if h.action==Action.BRUSH else 0.
	var bend: float = h.amount if h.action==Action.BEND else 0.
	var unfold: float = h.amount if h.action==Action.UNFURL else 0.
	var sway: float = sin(h.wave)
	# Preserve the pendulum through small gestures. On a turn the outer
	# hand trails the shoulder, then catches up as the turn eases off.
	var arc: float = .59*h.swing+.41*h.elbow
	var stride: float = arc*(.163+.011*sway+.005*s)*(1.-.18*brush)
	var z: float = -.018-stride+.008*cos(.73*h.wave)-.023*bend
	z += .064*h.balance+.15*(h.balance-h.follow)-.074*h.drift.z
	# Keep the relaxed fingers clear of the moving side seam. During a
	# brush, slide the pads along the hip with the panel's current flare.
	var seam: float = gown.side_seam(i,.782,door) if gown else .161
	var width: float = seam+.021+.005*sway+.006*unfold
	width += .041*maxf(.0,h.balance)+.009*absf(h.elbow-h.wrist)
	width += clampf(-s*.063*h.drift.x,-.009,.035)
	width += .014*h.amount if h.action==Action.CURL else 0.
	# Trace the rounded skirt instead of travelling along a straight rail.
	var passing: float = smoothstep(.036,.198,absf(z))
	brush *= 1.-passing
	var x: float = lerpf(width,seam+.011,brush)
	x -= passing*(.047 if gown else .024)*(.67 if z>0. else 1.)
	var hip: Vector3 = rig.get_bone_global_pose(m.bones[6+7*i]).origin
	var knee: Vector3 = rig.get_bone_global_pose(m.bones[7+7*i]).origin
	var thigh: Vector3 = hip.lerp(knee,.34)
	var dz: float = z-thigh.z
	x = maxf(x,s*thigh.x+sqrt(maxf(0.,.115*.115-dz*dz)))
	# Use both actual bone lengths. Let the elbow open behind the hip
	# and flex on the forward swing without locking or lifting the wrist.
	var joint: Vector3 = rig.get_bone_global_pose(b).origin
	var upper: float = shoulder.distance_to(joint)
	var lower: float = joint.distance_to(rig.get_bone_global_pose(c).origin)
	var flex: float = 20.+10.*arc+5.*maxf(arc,0.)+.56*h.swing_rate
	flex += 11.*bend+8.*absf(h.balance)-5.*h.balance+2.*sway+7.*absf(h.drift.z)
	var span_sq: float = upper*upper+lower*lower+2.*upper*lower*cos(deg_to_rad(clampf(flex,10.,48.)))
	var drop: float = sqrt(maxf(.053,span_sq-pow(s*x-shoulder.x,2.)-pow(z-shoulder.z,2.)))
	var goal: Vector3 = Vector3(s*x,shoulder.y-drop,z)
	var pole: Vector3 = Vector3(s*(.27+.09*bend+.18*h.balance),-.22-.16*arc,1.)
	m.solve(a,b,c,goal,pole,1.)
	var elbow: Vector3 = rig.get_bone_global_pose(b).origin
	var wrist: Vector3 = rig.get_bone_global_pose(c).origin
	var forward: Vector3 = elbow.direction_to(wrist)
	forward.z += .062+.18*(h.swing-h.wrist)+.008*h.swing_rate-.032*h.balance-.081*h.drift.z
	forward.x += s*(.026*unfold-.058+.018*sway-.044*h.wrist)
	forward = forward.lerp(Vector3(.115*s,-1.,-.16),brush).normalized()
	var roll: float = .069*sway-.089*unfold+.176*h.wrist+.062*h.balance+.08*bend
	var dorsal: Vector3 = Vector3(s,.10*bend,roll).slide(forward).normalized()
	var palm: Basis = Basis(s*forward,dorsal,(s*forward).cross(dorsal))
	palm = limits.wrist_frame(shoulder,elbow,wrist,palm,s)
	m.align_forearm(b,c,palm,1.)
	Joint.apply(rig,c,Transform3D(palm,Vector3.ZERO))
	fingers(actor,i,h,brush,bend)
	var gap: float = finger_clearance(actor,i,hip,knee,s)
	if gap<.091:
		# Soften the onset of contact and carry the wrist around the
		# shoulder arc, preserving the elbow bend and the palm frame.
		var correction: float = (.091-gap)*smoothstep(0.,.014,.091-gap)
		goal.x += s*correction
		goal.y = shoulder.y-sqrt(maxf(.053,span_sq-pow(goal.x-shoulder.x,2.)-pow(z-shoulder.z,2.)))
		m.solve(a,b,c,goal,pole,1.)
		elbow = rig.get_bone_global_pose(b).origin
		wrist = rig.get_bone_global_pose(c).origin
		palm = limits.wrist_frame(shoulder,elbow,wrist,palm,s)
		m.align_forearm(b,c,palm,1.)
		Joint.apply(rig,c,Transform3D(palm,Vector3.ZERO))
	var ids: Array[int] = [a,b,c]
	for j: int in 3:
		rig.set_bone_pose_rotation(ids[j],original[j].slerp(rig.get_bone_pose_rotation(ids[j]),blend))

func contact(actor: Actor, mesh: Mesh) -> void:
	# Capture after all IK and finger layers, including the handoff to
	# the sofa. The garment and bone poses share the same skeleton space.
	var rig: Skeleton3D = actor.rig
	pressure.resize(24)
	for i: int in 2:
		var s: float = -1. if i==0 else 1.
		var palm: Transform3D = rig.get_bone_global_pose(actor.motion.bones[12+i*7])
		var start: Vector3 = palm*Vector3(s*.017,-.004,0.)
		var end: Vector3 = palm*Vector3(s*.061,-.003,0.)
		var index: int = i*12
		pressure[index] = Vector4(start.x,start.y,start.z,.019)
		pressure[index+1] = Vector4(end.x,end.y,end.z,.020)
		for d: int in 5:
			var base: int = i*15+3*d
			var knuckle: Vector3 = rig.get_bone_global_pose(actor.fingers.bones[base]).origin
			var last: Transform3D = rig.get_bone_global_pose(actor.fingers.bones[base+2])
			var pad: Vector3 = last*Vector3(.011*s,-.002,0.)
			index += 2
			pressure[index] = Vector4(knuckle.x,knuckle.y,knuckle.z,.010)
			pressure[index+1] = Vector4(pad.x,pad.y,pad.z,.0075)
	for surface: int in mesh.get_surface_count():
		var fabric: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
		fabric.set_shader_parameter("hand_pads",pressure)
