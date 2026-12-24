extends "res://seated_rig.gd"
## Bed-local coordinates, with the pillow at -Z. A continuous signed roll
## keeps the neck, shoulder and knee frames coherent across pose changes.
const Linen = preload("res://bed_linen.gd")
const Reading = preload("res://sofa_reading.gd")
const Drape = preload("res://sleep_contact.gd")
const STYLES: Array[String] = ["back","left","right","front","curl","stretch"]
const END: float = 4.7
var bed: Linen
var clock: float = 0.
var rate: float = 0.
var style: String = "back"
var knees: float = .24
var cover: float = 1.
var sleeping: bool = false
var closure: float = 0.
var roll: float = 0.
var rolling: float = 0.
var stretch: float = 0.
var tuck: float = 0.
var breath: float = 0.
var phase: float = 0.
var idle: float = 0.
var tilt: float = 0.
const Pull = preload("res://duvet_pull.gd")
var pull: Pull = Pull.new()
var handles: Dictionary[int,Basis] = {}
var layer: Drape = Drape.new()
var frame: Transform3D
var base: Basis
var twist: float = 0.
var belly_side: float = 1.
const LegRest = preload("res://sleep_legs.gd")
var feet: LegRest = LegRest.new()
var transfer: float = 0.
var long_sleeves: bool = true
var sweater: ShaderMaterial

func begin(linen: Linen, actor: Actor) -> void:
	bed = linen
	rig = actor.rig
	motion = actor.motion
	layer.begin(bed)
	sweater = actor.hem.sweater
	style = "back"
	knees = .24
	sleeping = false
	idle = 0.
	phase = 0.
	roll = 0.
	rolling = 0.
	stretch = 0.
	tuck = 0.
	tilt = 0.
	clock = 0.
	closure = 0.
	pull.setup(bed)
	# Enter through the open head end. Only the Duvet slider requests a pull.
	pull.current = 1.-pow(1.-cover,1.63)
	layer.opening = 1.
	handles.clear()
	rate = 0.
	belly_side = 1.
	feet.reset()
	transfer = 0.

func finish() -> void:
	if sweater:
		sweater.set_shader_parameter("resting_hand",Vector4.ZERO)
		sweater = null
	if bed:
		layer.finish(bed)
		rig.rotation = Vector3.ZERO
		bed = null
	sleeping = false
	clock = 0.
	closure = 0.

func adjust_cover(value: float) -> void:
	cover = value
	pull.debounce = .24

func choose(key: String) -> void:
	if key not in STYLES:
		return
	style = key
	if key=="front":
		belly_side = -1. if roll<0. else 1.
	knees = [.24,.53,.53,.17,.95,.02][STYLES.find(key)]

func advance(dt: float, seated: bool, wanted: bool) -> void:
	if not wanted:
		sleeping = false
	var lying: bool = seated and wanted
	pull.debounce = maxf(0.,pull.debounce-dt)
	var requested: float = 1.-pow(1.-cover,1.63)
	var pending: bool = lying and absf(requested-pull.current)>.001 and clock>=END
	var busy: bool = pending or pull.active
	var rest: float = smoothstep(3.55,END,clock)
	var desired: float = 0.
	if lying and not busy:
		match style:
			"left","curl": desired = 1.48
			"right": desired = -1.48
			"front": desired = belly_side*2.98
	# Return to the back before sitting up. Ease the shoulders into a
	# turn first and let the pelvis follow at a bounded angular speed.
	var delta: float = desired*rest-roll
	var limit: float = lerpf(1.24,.91,transfer)
	var speed: float = clampf(4.2*delta,-limit,limit)
	rolling = move_toward(rolling,speed,dt*4.2)
	roll += rolling*dt
	transfer = smoothstep(1.49,2.05,absf(roll))*(1.-smoothstep(2.37,2.95,absf(roll)))
	if absf(delta)<.0006 and absf(rolling)<.01:
		roll = desired*rest
		rolling = 0.
	var free: bool = absf(roll)<.065 and absf(rolling)<.30 and closure<.05
	if busy and free and not pull.active and pull.debounce<=0.:
		pull.request(requested)
	# Let a manual adjustment finish before moving a knee underneath it.
	# The ordinary sit-up is a continuous reversal of the entry motion.
	pull.advance(dt)
	var goal: float = END if lying else (0. if free and not busy else clock)
	rate = move_toward(rate,signf(goal-clock),dt*5.6)
	clock = clampf(clock+rate*dt,0.,END)
	if clock==END or clock==0.:
		rate = 0.
	idle += dt
	phase += dt*lerpf(1.52,1.11,closure)*(1.+.065*sin(.54*idle))
	breath = sin(phase-.15*cos(phase))+.12*sin(phase*2.)
	closure = move_toward(closure,1. if lying and sleeping and clock>3.52 and not busy else 0.,dt*(1.17 if sleeping else 2.42))
	tuck = lerpf(tuck,knees*rest if lying and not busy else 0.,1.-exp(-dt*3.5))
	stretch = move_toward(stretch,rest if lying and style=="stretch" and not busy else 0.,dt*.72)
	tilt = smoothstep(1.44,4.45,clock)

func point(slot: int) -> Vector3:
	return frame*rig.get_bone_global_pose(motion.bones[slot]).origin

func orient(slot: int, target: Basis, weight: float = 1.) -> void:
	var id: int = motion.bones[slot]
	var desired: Basis = frame.basis.orthonormalized().transposed()*target
	if weight<1.:
		desired = rig.get_bone_global_pose(id).basis.orthonormalized().slerp(desired,weight)
	Joint.apply(rig,id,Transform3D(desired,Vector3.ZERO))

func trunk() -> void:
	var side: float = absf(sin(roll))
	var prone: float = smoothstep(1.55,2.88,absf(roll))
	var incline: float = lerpf(.146,.134,side)+.215*prone
	var rock: float = sin(PI*tilt)
	var curve: float = -.24*rock-(.117+.093*prone)*tilt-.29*pull.lean
	curve -= (.12*side*tuck+.012*breath)*tilt
	var amount: float = smoothstep(.12,1.36,clock)
	for i: int in 4:
		var part: float = float(i)/3.
		var turn: Basis = Basis(Vector3.UP,twist*part)
		var bend: Basis = Basis(Vector3.RIGHT,curve*part)
		# Keep the neck above the pillow, even when she lies face down.
		var brace: float = (incline+.125*pull.lean+.408*transfer)*minf(1.,part*1.6)*tilt
		orient(i,Basis(Vector3.RIGHT,brace)*base*turn*bend,amount)
	var head_turn: float = .39*(1.-side)+.048*sin(.71*idle)*(1.-closure)
	head_turn = lerpf(head_turn,-belly_side*1.15,prone)
	var nod: float = -.35*rock-(.15+.067*tuck)*tilt+.51*pull.lean
	var rest: Basis = base*Basis(Vector3.UP,twist)
	for i: int in [4,5]:
		var part: float = .55 if i==4 else 1.
		var support: float = (incline+.22*transfer)*tilt
		var head: Basis = Basis(Vector3.RIGHT,support)*rest*Basis(Vector3.RIGHT,lerpf(curve,nod,part))
		head *= Basis(Vector3.UP,part*head_turn*tilt)*Basis(Vector3.BACK,.045*part*tilt)
		orient(i,head,smoothstep(.13,1.94,clock))

func segment(axis: Vector3, direction: Vector3, child: int) -> Basis:
	var y: Vector3 = -direction.normalized()
	var z: Vector3 = axis.cross(y).normalized()
	var rest: Vector3 = rig.get_bone_rest(motion.bones[child]).origin
	return Basis(y.cross(z),y,z)*Basis(Quaternion(rest.normalized(),Vector3.DOWN))

func leg(i: int, top: bool, dt: float) -> void:
	var slot: int = 6+7*i
	var s: float = -1. if i==0 else 1.
	var t: float = clock-.21*(1-i)
	var lift: float = smoothstep(.32,1.54,t)
	var across: float = smoothstep(1.21,2.89,t)
	var lower: float = smoothstep(2.16,3.58,t)
	var side: float = absf(sin(roll))
	var prone: float = smoothstep(1.55,2.94,absf(roll))
	var over: float = smoothstep(-.75,.75,s*sin(roll))
	var face: Basis = Basis(Vector3.UP,lerpf(-PI*.5,-PI,across))
	var outward: float = .037+.19*stretch+.078*prone
	var travel: Vector3 = face*Vector3.FORWARD
	var axis: Vector3 = face.x.rotated(travel,-roll)
	var front: Vector3 = axis.cross(travel)
	# Lift the leading foot before pivoting it across the mattress edge.
	# Both segments share an axis, so flexing the knee cannot invert it.
	# Keep the heel close while the other foot clears the side binding.
	# Extend under the fabric only after the pelvis is on the mattress.
	var fold: float = smoothstep(.89,1.61,t)*(1.-smoothstep(1.85,2.94,t))
	var flex: float = lerpf(-.29,.435,lift)+.146*fold
	var shin: float = lerpf(-1.40,-.22,lift)-.209*fold
	var stack: float = smoothstep(.58,.97,side)*lower
	var bend: float = .083+tuck*(.57+side*(.30+.109*over))
	var high: float = bend*(1.-prone)+.075*prone
	var low: float = -bend*(1.-prone)-(.11+.45*tuck)*prone
	flex = lerpf(flex,high,lower)
	shin = lerpf(shin,low,lower)
	var thigh: Vector3 = travel*cos(flex)+front*sin(flex)
	var calf: Vector3 = travel*cos(shin)+front*sin(shin)
	thigh += axis*s*(outward+.037*sin(PI*across))
	calf += axis*s*(outward*.60)
	var length_a: float = point(slot).distance_to(point(slot+1))
	var length_b: float = point(slot+1).distance_to(point(slot+2))
	var hip: Vector3 = point(slot)
	var stagger: float = absf(sin(high)-sin(high-.109*tuck))*length_a
	var gap: float = sqrt(maxf(.004,.090*.090-stagger*stagger))
	var goal_knee: float = .581+gap*side*over
	var goal_ankle: float = .569+.088*side*over
	thigh = thigh.normalized()
	calf = calf.normalized()
	var supine: float = 1.-maxf(smoothstep(.69,.99,side),prone)
	var floor_pitch: float = (goal_knee-hip.y)/length_a
	var dy: float = lerpf(floor_pitch,maxf(thigh.y,floor_pitch),supine)
	thigh = slope(thigh,lerpf(thigh.y,dy,lower))
	var knee_y: float = hip.y+length_a*thigh.y
	var foot_y: float = lerpf(goal_ankle,.572,stack)+prone*(.064+.128*tuck)
	var ankle: float = -.16*lift-.18*fold-(.235+.43*prone+.052*s*(1.-stack)+.023*breath)*lower
	var toe_in: float = lerpf(.024,.046,smoothstep(.0,.52,tuck))
	var toe_out: float = lerpf(-s*(.13+.18*lower),s*(toe_in if top else -.018),stack)
	var relaxed: Basis = Basis(Vector3.RIGHT,ankle)*Basis(Vector3.UP,toe_out)
	if stack>0. and top:
		var trial: Vector3 = slope(calf,(foot_y-knee_y)/length_b)
		var knee: Vector3 = hip+thigh*length_a
		var toe: Basis = segment(axis,trial,slot+2)*relaxed
		var needed: float = feet.clearance(knee,knee+trial*length_b,toe,frame.basis.get_scale().x)
		# When both feet line up the padded heel rests on the opposite
		# heel. As one foot slides forward that extra support falls away.
		var heels: Vector3 = knee+trial*length_b-point(15-7*i)
		needed += .0035*(1.-smoothstep(.008,.044,Vector2(heels.x,heels.z).length()))
		# Accept a rising support immediately, release it under gravity.
		feet.offset = maxf(needed,move_toward(feet.offset,needed,dt*.31))
		foot_y += stack*feet.offset
	calf = slope(calf,lerpf(calf.y,(foot_y-knee_y)/length_b,lower))
	var amount: float = smoothstep(.14,1.04,t)
	var shank: Basis = segment(axis,calf,slot+2)
	orient(slot,segment(axis,thigh,slot+1),amount)
	orient(slot+1,shank,amount)
	orient(slot+2,shank*relaxed,amount)
	if stack>0. and not top:
		feet.plant(point(slot+1),point(slot+2),shank*relaxed,frame.basis.get_scale().x)

func slope(direction: Vector3, rise: float) -> Vector3:
	var amount: float = clampf(rise,-.993,.993)
	var flat: Vector3 = Vector3(direction.x,0.,direction.z).normalized()
	return flat*sqrt(1.-amount*amount)+Vector3.UP*amount

func back_of_hand(axis: Vector3, side: float, turn: float) -> Vector3:
	return Vector3.UP.slide(axis).normalized().rotated(axis,side*turn)

func relaxed_link(azimuth: float, dy: float, length: float) -> Vector3:
	return slope(Vector3(sin(azimuth),0.,cos(azimuth)),dy/length)

func hand(actor: Actor, i: int) -> void:
	var slot: int = 12+i*7
	var s: float = -1. if i==0 else 1.
	var amount: float = smoothstep(.07+.215*i,.85+.215*i,clock)
	if amount<=0.:
		return
	var shoulder: Vector3 = point(slot-2)
	var side: float = smoothstep(.02,1.42,absf(roll))
	var direction: float = 1. if roll>=0. else -1.
	var high: float = 1. if s*direction>0. else 0.
	var prone: float = smoothstep(1.5,2.94,absf(roll))
	# The support points turn with the pelvis. A stationary hand on the
	# foot side of the mattress would be directly in the path of the knee.
	var turn_in: float = smoothstep(.94,2.74,clock)
	var lateral: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,-PI*.5*(1.+turn_in))
	var out: Vector3 = lateral*s
	var ahead_dir: Vector3 = Vector3.UP.cross(lateral)
	var reclining: float = tilt*(1.-pull.lean)
	var settle: float = smoothstep(.10+.05*i,.97,reclining)
	var hand_at: Vector3 = point(0)+out*.302-ahead_dir*.067
	hand_at.y = .574
	var elbow_hint: Vector3 = out-.58*ahead_dir
	var a: float = shoulder.distance_to(point(slot-1))
	var b: float = point(slot-1).distance_to(point(slot))
	var line: Vector3 = shoulder.direction_to(hand_at)
	var reach: float = clampf(shoulder.distance_to(hand_at),absf(a-b)+.075,a+b-.002)
	var ahead: float = (a*a-b*b+reach*reach)/(2.*reach)
	var radius: float = sqrt(maxf(0.,a*a-ahead*ahead))
	var pole_axis: Vector3 = elbow_hint.slide(line).normalized()
	var elbow: Vector3 = shoulder+line*ahead+pole_axis*radius
	var wrist: Vector3 = shoulder+line*reach
	var braced: Vector3 = shoulder.direction_to(elbow)
	# The two hands start beside the hips. Clear the lower arm before
	# bringing the top arm across, then rest them in separate lanes.
	var moving: float = sin(PI*side)
	var spread: float = stretch*(1.-side)
	var upper_angle: float = lerpf(-s*(.58+.057*i),-s*1.16,spread)
	var lower_angle: float = lerpf(-s*(.194+.082*i),-s*1.41,spread)
	var follow: float = lerpf(sqrt(side),smoothstep(.0,1.,side),high)
	upper_angle = lerpf(upper_angle,direction*lerpf(1.10,1.28,high),follow)
	lower_angle = lerpf(lower_angle,direction*lerpf(1.68,.942,high),follow)
	var elbow_y: float = lerpf(.586,.584,side)+.026*moving
	var palm_y: float = lerpf(.588,.574,side)+.048*moving
	if high>0.:
		# This shoulder rises as the other one takes her weight. Keep
		# the elbow outside the rib cage even on an interrupted roll.
		var lift: float = smoothstep(.0,.34,side)
		elbow_y = lerpf(elbow_y,shoulder.y-.064+.215*moving,lift)
		elbow_y += .078*smoothstep(.65,1.23,absf(roll))*(1.-smoothstep(1.28,1.5,absf(roll)))
		elbow_y += .046*absf(rolling)*smoothstep(1.17,1.46,absf(roll))*(1.-smoothstep(1.55,1.98,absf(roll)))
		palm_y = lerpf(palm_y,.588+.377*moving,lift)
	# Lift the head first and let the low arm slide past the crown.
	var pass_over: float = smoothstep(1.70,2.78,absf(roll))
	if high<.5:
		upper_angle = lerpf(upper_angle,direction*5.21,pass_over)
		upper_angle += direction*.35*smoothstep(1.48,1.75,absf(roll))*(1.-smoothstep(1.75,2.15,absf(roll)))
		lower_angle = lerpf(lower_angle,direction*3.46,pass_over)
		elbow_y += .246*transfer*smoothstep(1.68,2.09,absf(roll))
		palm_y += .277*transfer
	else:
		upper_angle = lerpf(upper_angle,direction*1.22,smoothstep(1.5,2.05,absf(roll)))
		lower_angle = lerpf(lower_angle,direction*2.83,smoothstep(2.14,2.96,absf(roll)))
		# Carry the upper arm with the raised shoulder while pivoting
		# onto her stomach. A bed-height goal would force it through her ribs.
		elbow_y = lerpf(elbow_y,maxf(.732,shoulder.y-.085),smoothstep(1.50,1.98,absf(roll)))
		palm_y = lerpf(palm_y,maxf(.812,elbow_y-.15),smoothstep(1.54,2.27,absf(roll)))
		elbow_y += .067*smoothstep(1.46,1.82,absf(roll))*(1.-smoothstep(1.86,2.3,absf(roll)))
		# Keep enough horizontal reach for the fingers to uncurl clear
		# of the mattress as the elbow passes across the chest.
		palm_y = maxf(palm_y,elbow_y-b*.64)
	elbow_y = lerpf(elbow_y,.658,smoothstep(2.48,2.96,absf(roll)))
	palm_y = lerpf(palm_y,.787,smoothstep(2.52,2.96,absf(roll)))
	elbow_y += .004*breath*side*high
	# Once the roll slows, fold the top forearm back over the supporting
	# sleeve. Let it lift clear again before she turns through prone.
	var nest: float = high*smoothstep(1.04,1.45,absf(roll))*(1.-smoothstep(1.50,2.0,absf(roll)))
	nest *= 1.-smoothstep(.025,1.31,absf(rolling))
	var cuff: Vector3 = Vector3.ZERO
	# A bare wrist is narrower than the gathered cuff. Lift the hand
	# slightly before the two forearms separate during a roll.
	# The two skinned wrists have slightly different resting contours.
	var bare: float = (.004 if i==0 else .0013)+.011*smoothstep(.0,.24,absf(rolling))
	var padding: float = .026 if long_sleeves else bare
	if nest>0.:
		var other: int = 19-7*i
		cuff = point(other)
		var sleeve: Vector3 = point(other-1).lerp(cuff,.56+.04*tuck)
		var perch: Vector3 = sleeve+Vector3(.0,.066+padding,.031)
		upper_angle = lerpf(upper_angle,direction*(.792+.048*tuck),nest)
		elbow_y = lerpf(elbow_y,shoulder.y+.007+.003*breath,nest)
		palm_y = lerpf(palm_y,perch.y,nest)
		var pivot: Vector3 = shoulder+relaxed_link(upper_angle,elbow_y-shoulder.y,a)*a
		lower_angle = lerp_angle(lower_angle,atan2(perch.x-pivot.x,perch.z-pivot.z),nest)
	var relaxed: Vector3 = relaxed_link(upper_angle,elbow_y-shoulder.y,a)
	var u: Vector3 = braced.lerp(relaxed,settle).normalized()
	u = slope(u,maxf(u.y,(.565-shoulder.y)/a))
	var contact: Vector3 = shoulder+u*a
	var v: Vector3 = elbow.direction_to(wrist).lerp(relaxed_link(lower_angle,palm_y-contact.y,b),settle).normalized()
	v = slope(v,maxf(v.y,(.56-contact.y)/b))
	# With the duvet down she reclines straight onto her elbows. Keep
	# space for the inward-facing thumb beside the thigh in that blend.
	if settle>0. and settle<1. and side<.01:
		var away: float = clampf(((point(slot-6)-contact).dot(out)+.201)/b,-.95,.95)
		var blend: float = smoothstep(.0,.20,settle)*(1.-smoothstep(.96,1.,settle))
		if v.dot(out)<away:
			var limit: Vector3 = out*away+v.slide(out).normalized()*sqrt(1.-away*away)
			v = v.slerp(limit,blend)
	var forward: Vector3 = v.lerp(ahead_dir*.78+out*.57,.68*(1.-settle)).normalized()
	forward = slope(forward,clampf(forward.y,-.105,.22))
	if nest>0.:
		var pad: Vector3 = cuff+Vector3(direction*.017,.035+padding,.016)
		forward = forward.slerp((contact+v*b).direction_to(pad),nest)
	var angle: float = forward.angle_to(v)
	var extension: float = lerpf(1.07,.57,settle)
	if angle>extension:
		forward = v.slerp(forward,extension/angle)
	var turn: float = lerpf(.94-.45*spread,lerpf(2.87,.24,high),side)
	turn = lerpf(turn,.40,nest)
	turn = lerpf(turn,.23,prone)*settle
	var dorsal: Vector3 = back_of_hand(forward,s,turn)
	var palm: Basis = Basis(forward*s,dorsal,(forward*s).cross(dorsal))
	var normal: Vector3 = back_of_hand(u,s,turn*.86)
	var hinge: Basis = Basis(u*s,normal,(u*s).cross(normal))
	var fore: Basis = Basis(Quaternion(forward,v))*palm
	orient(slot-2,hinge,amount)
	orient(slot-1,fore,amount)
	orient(slot,palm,amount)
	for d: int in 5:
		var ease: float = .34+.18*(1.-high)*side+.055*sin(idle*1.22+.38*d+s)
		var finger: Vector4 = Vector4(3.+d,5.+2.*d,3.,(d-1.5)*3.)
		finger += Vector4(7.,13.,7.,0.)*ease*settle
		finger += Vector4(2.+d,4.+1.5*d,2.,.0)*side*(1.-high)*(1.-prone)
		finger = finger.lerp(Vector4(3.+1.3*d,8.+3.*d,3.+d,(d-1.5)*4.),nest)
		if d==4:
			finger = Vector4(9.,12.,7.,8.).lerp(Vector4(6.,13.,9.,10.),nest)
		actor.fingers.set_digit(i,d,finger,amount,0.)

func grasp(actor: Actor, i: int) -> void:
	var amount: float = pull.reach[i]
	if amount<=0.:
		return
	var slot: int = 12+i*7
	var s: float = -1. if i==0 else 1.
	var shoulder: Vector3 = point(slot-2)
	var a: float = shoulder.distance_to(point(slot-1))
	var b: float = point(slot-1).distance_to(point(slot))
	var line: Vector3 = pull.goals[i]-shoulder
	line += Vector3(-s*.076,.041,0.)*sin(PI*amount)
	var axis: Vector3 = line.normalized()
	var extended: float = b+.078
	var span: float = clampf(line.length(),absf(a-extended)+.045,a+extended-.001)
	var along: float = (a*a-extended*extended+span*span)/(2.*span)
	var hint: Vector3 = Vector3(-s,-.405,.16)
	var pole: Vector3 = hint.slide(axis).normalized()
	var elbow: Vector3 = shoulder+axis*along+pole*sqrt(maxf(0.,a*a-along*along))
	var upper: Vector3 = shoulder.direction_to(elbow)
	var forward: Vector3 = elbow.direction_to(shoulder+axis*span)
	var dorsal: Vector3 = (Vector3.UP+Vector3(-.32*s,0.,.18)).slide(forward).normalized()
	var hand: Basis = Basis(s*forward,dorsal,(s*forward).cross(dorsal))
	var y: Vector3 = (Vector3.UP+hint*.45).slide(upper).normalized()
	orient(slot-2,Basis(upper*s,y,(upper*s).cross(y)),amount)
	orient(slot-1,hand,amount)
	orient(slot,hand,amount)
	for d: int in 5:
		var close: float = smoothstep(.0,.92,pull.pinch[i])
		var digit: Vector4 = Vector4(9.,13.,6.,(d-1.6)*2.).lerp(Vector4(38.+d*2.,57.+d,26.,0.),close)
		if d==4:
			digit = Vector4(10.,8.,6.,12.).lerp(Vector4(26.,21.,13.,37.),close)
		actor.fingers.set_digit(i,d,digit,amount,0.)

func stabilize(dt: float) -> void:
	for i: int in 2:
		for j: int in 3:
			var slot: int = 10+7*i+j
			var wanted: Basis = (frame.basis*rig.get_bone_global_pose(motion.bones[slot]).basis).orthonormalized()
			if handles.has(slot):
				var prev: Basis = handles[slot]
				var step: float = prev.get_rotation_quaternion().angle_to(wanted.get_rotation_quaternion())
				if step>dt*5.9 and step>.00001:
					wanted = prev.slerp(wanted,dt*5.9/step)
					orient(slot,wanted)
			# Keep the wrist and elbow on the free side of the mattress
			# during a reversal, including while opening a curled arm.
			if j<2 and clock>1.54:
				var at: Vector3 = point(slot)
				var end: Vector3 = point(slot+1)
				var low: float = .56 if j==0 else .557
				if end.y<low and absf(end.x)<.69:
					var link: Vector3 = end-at
					var safe: Vector3 = slope(link.normalized(),(low-at.y)/link.length())
					wanted = Basis(Quaternion(link.normalized(),safe))*wanted
					orient(slot,wanted)
			handles[slot] = wanted
		var palm_slot: int = 12+i*7
		var forward: Vector3 = handles[palm_slot].x*(-1. if i==0 else 1.)
		pull.pads[i] = point(palm_slot)+forward*.078-handles[palm_slot].y*.014

func pose(actor: Actor, shoes: Reading, seat: Reading.Sofa, load: float, dt: float) -> void:
	if clock<=0.:
		shoes.restore_feet()
	else:
		shoes.seat = seat
		shoes.rig = rig
		shoes.motion = motion
		shoes.release_feet(actor)
		var hip: Vector3 = bed.to_local(rig.to_global(rig.get_bone_global_pose(motion.bones[0]).origin))
		var side: float = absf(sin(roll))
		var slide: float = smoothstep(.65,2.72,clock)
		var lift: float = sin(PI*smoothstep(.45,2.52,clock))
		var target: Vector3 = Vector3(-.034-.048*sin(roll),.616+.043*side+.002*breath,-.079+.026*tuck)
		target += Vector3(0.,.069,.135)*transfer
		target.y += .023*smoothstep(1.54,2.82,absf(roll))
		# Turn in the clear space beside the pillow, then slide feet first
		# under the cuff. Reverse the same path when sitting up.
		var tuck_in: float = smoothstep(1.88,3.94,clock)
		var along: float = lerpf(hip.z,target.z,tuck_in)
		target = hip.lerp(target,slide)+Vector3(.0,.037*lift,.0)
		target.z = along
		var pivot: float = smoothstep(.94,2.74,clock)
		var turn: float = lerpf(-PI*.5,-PI,pivot)
		var inclination: float = lerpf(PI*.5*tilt,-.68,pull.lean)
		base = Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,inclination)*Basis(Vector3.UP,roll)
		twist = -.21*sin(PI*pivot)+.135*rolling
		rig.quaternion = (rig.get_parent_node_3d().global_basis.orthonormalized().transposed()*base).get_rotation_quaternion()
		rig.global_position += bed.to_global(target)-rig.to_global(rig.get_bone_global_pose(motion.bones[0]).origin)
	frame = bed.global_transform.affine_inverse()*rig.global_transform
	if clock>0.:
		trunk()
		var low: int = 0 if roll>=0. else 1
		leg(low,false,dt)
		leg(1-low,true,dt)
		hand(actor,low)
		hand(actor,1-low)
	if clock>0.:
		for i: int in 2:
			grasp(actor,i)
		stabilize(dt)
	elif not handles.is_empty():
		handles.clear()
	var points: PackedVector3Array = PackedVector3Array()
	for slot: int in 20:
		points.append(point(slot))
	# Follow the actual fingers, including the thumb, when a wrist rolls
	# over. The grip pad lies below the palm and misses raised knuckles.
	for i: int in 2:
		for d: int in 5:
			var digit: int = actor.fingers.bones[15*i+3*d+2]
			var tip: Transform3D = frame*rig.get_bone_global_pose(digit)
			points.append(tip*Vector3(-.016 if i==0 else .016,0.,0.))
	for i: int in 2:
		for d: int in 5:
			var knuckle: int = actor.fingers.bones[15*i+3*d]
			points.append(frame*rig.get_bone_global_pose(knuckle).origin)
	if sweater:
		# Use the final pose after stabilization, so the contact shadow
		# follows the hand even if a turn is reversed midway.
		var top: int = 1 if roll>0. else 0
		var center: Vector3 = points[12+7*top].lerp(points[21+5*top],.58)
		var local: Vector3 = frame.affine_inverse()*center
		var weight: float = signf(roll)*smoothstep(.97,1.43,absf(roll))*(1.-smoothstep(1.5,1.92,absf(roll)))
		sweater.set_shader_parameter("resting_hand",Vector4(local.x,local.y,local.z,weight))
	layer.apply(bed,points,load,tilt*(1.-pull.lean),pull,dt)
	pull.update_materials(bed)
