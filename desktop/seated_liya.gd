extends "res://seated_rig.gd"
## Targets live in a frame on the swivel, facing -Z like the diary rig.
const Chair = preload("res://rolling_chair.gd")
const Writer = preload("res://diary_writer.gd")
const STYLES: Array[String] = ["upright","relaxed","perch","ankles","side_sit","stretch"]
const LEANS: Array[float] = [.12,.02,.84,.24,.18,.05]
const RECLINES: Array[float] = [0.,.45,0.,.065,.13,.24]
var actor: Actor
var chair: Chair
var style: String = "upright"
var mirror: bool = false
enum Hands { AUTO, LAP, ARMS, SPLIT }
var hands: Hands = Hands.AUTO
var reclined: bool = false
var clasp: float = 0.
var abdomen: Transform3D
var left_pad: float = 0.
var right_pad: float = 0.
var lean: float = LEANS[0]
var spread: float = .4
var body_lean: float = LEANS[0]
var width: float = .4
var pose: String = "upright"
var side: float = 1.
var phase: float = 0.
var travel: float = 0.
var stride: float = 0.
var previous: Transform3D
var drift: Vector3
var swivel: float = 0.
var action: float = 0.
var supported: float = 0.
var head_pitch: float = 0.
var posture_ready: bool = false
var turn: float = 0.
var rock: float = 0.
var foot_rest: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]

func setup(source: Writer) -> void:
	actor = source.actor
	rig = source.rig
	motion = source.motion
	chair = source.corner.chair
	chair.seat.add_child(self)
	rotation.y = PI

func occupy(source: Writer, on: bool) -> void:
	if on==chair.occupied:
		return
	chair.set_occupied(on)
	actor.seated_shorts(on)
	actor.hem.chest.reset(rig)
	posture_ready = false
	clasp = 0.
	if chair.floor_mat:
		chair.floor_mat.set_shader_parameter("chair_taken",on)
	actor.show()
	actor.rotation = Vector3.ZERO
	actor.greeting = 0.
	actor.desk_weight = 0. if on else 1.
	if on:
		actor.reparent(self,false)
		motion.change("chair")
		previous = global_transform
		travel = 0.
		drift = Vector3.ZERO
		swivel = 0.
		advance(.001)
	else:
		actor.reparent(source,false)
		actor.position = Vector3(0.,0.,.473)

func choose(next: String) -> void:
	var index: int = STYLES.find(next)
	if index<0:
		return
	style = next
	lean = LEANS[index]
	chair.want_tilt = RECLINES[index]

func reset() -> void:
	choose("upright")
	mirror = false
	hands = Hands.AUTO
	spread = .4
	previous = global_transform
	travel = 0.
	swivel = 0.
	drift = Vector3.ZERO

func weight(key: String) -> float:
	return smoothstep(0.,1.,phase) if key==pose else 0.

func transfer(dt: float) -> void:
	# Uncross before swapping the leading foot. Reversals midway through a
	# transition retrace the same arc without teleporting either ankle.
	var target_side: float = -1. if mirror else 1.
	var changing: bool = pose!=style or side!=target_side
	if side!=target_side and pose in ["upright","perch"] and pose==style:
		side = target_side
		changing = false
	phase = move_toward(phase,0. if changing else 1.,dt/(.73 if changing else .95))
	if phase==0.:
		pose = style
		side = target_side
	body_lean = lerpf(body_lean,lean,1.-exp(-dt*4.8))
	width = lerpf(width,spread,1.-exp(-dt*5.))
	var delta: Vector3 = global_transform.origin-previous.origin
	delta.y = 0.
	var spin: float = previous.basis.z.signed_angle_to(global_basis.z,Vector3.UP)
	previous = global_transform
	var speed: float = delta.length()+absf(spin)*.46
	var catch_up: float = 1.-exp(-dt*8.)
	drift = drift.lerp((global_basis.inverse()*delta/dt).limit_length(),catch_up)
	swivel = lerpf(swivel,clampf(spin/dt,-2.,2.),catch_up)
	travel = move_toward(travel,clampf(speed/(dt*.45),0.,1.),dt*5.)
	stride = fposmod(stride+dt*travel*7.2+speed*4.,TAU)
	# Use the actual hinge, including when furniture stops its travel.
	# Separate thresholds prevent repeated hand changes near the boundary.
	if chair.tilt>=deg_to_rad(20.):
		reclined = true
	elif chair.tilt<=deg_to_rad(15.):
		reclined = false
	clasp = move_toward(clasp,1. if reclined else 0.,dt/.79)
	left_pad = move_toward(left_pad,arm_support(-1.),dt/.63)
	right_pad = move_toward(right_pad,arm_support(1.),dt/.63)
	var left: float = smoothstep(0.,1.,chair.lift_reach)
	var right: float = smoothstep(0.,1.,chair.tilt_reach)
	action = maxf(maxf(left,right),smoothstep(0.,1.,chair.arm_reach))
	turn = (left-right)*.18+swivel*.055+side*weight("side_sit")*-.24
	rock = (left-right)*.14-(.09*weight("relaxed")+.105*weight("side_sit"))*side*(1.-.74*clasp)+.044*drift.x

func arm_support(s: float) -> float:
	if reclined:
		return 0.
	match hands:
		Hands.LAP:
			return 0.
		Hands.ARMS:
			return 1.
		Hands.SPLIT:
			return 1. if (s<0.)==mirror else 0.
	return maxf(weight("stretch"),weight("side_sit") if s==side else 0.)

func legs(i: int) -> void:
	var s: float = -1. if i==0 else 1.
	var lead: bool = s==side
	var ankle: int = 8+7*i
	var id: int = motion.bones[ankle]
	var cross_weight: float = weight("ankles")
	var angled: float = weight("side_sit")
	var long_leg: float = weight("stretch") if lead else 0.
	var slide: float = .087+.115*width
	var x: float = s*slide+side*angled*.159
	var z: float = -.456-.088*weight("relaxed")-.037*weight("perch")-.254*long_leg
	z += .10*smoothstep(.22,1.,chair.tilt)*weight("relaxed")
	z -= angled*(.079 if lead else .011)
	var lift: float = .151*long_leg
	var knee: float = s*(.016+.106*width)+side*angled*.34
	var yaw: float = -s*.09-side*angled*.33
	# Bring the far foot forward before crossing the other shin.
	if pose=="ankles":
		var step: float = smoothstep(.0 if lead else .31,.69 if lead else 1.,phase)
		z = -.456-(.102 if lead else -.071)*step
		x = lerpf(s*slide,-s*(.067 if lead else .030),smoothstep(.18 if lead else .36,.95,phase))
		lift += (.089 if lead else .04)*sin(PI*step)
		knee = lerpf(knee,s*.071,cross_weight)
		yaw = lerpf(yaw,-s*.18,cross_weight)
	elif pose in ["side_sit","stretch","relaxed","perch"]:
		var step: float = smoothstep(0. if lead else .23,.78 if lead else 1.,phase)
		lift += sin(PI*step)*(.039 if lead else .025)
	# Alternate short pushes when rolling and let the toes clear on a swivel.
	var beat: float = stride+i*PI
	var walking: float = travel*(1.-cross_weight)*(1.-long_leg)
	var push: Vector3 = (drift-Vector3.RIGHT*swivel*.46).limit_length()
	# During the support half of a step the foot moves against the chair.
	x -= clampf(push.x*.108*cos(beat)*walking,-.035,.035)
	z -= push.z*.116*cos(beat)*walking
	lift += .047*maxf(0.,sin(beat))*walking+.042*travel*cross_weight
	# The thigh stays on the cushion. When the foot is too far forward
	# for a flat sole, raise the heel first and let the toe bear the load.
	var hip: Vector3 = joint(ankle-2)
	var length: float = hip.distance_to(joint(ankle-1))
	var shin: float = joint(ankle-1).distance_to(joint(ankle))
	var low: float = .566
	var direction: Vector3 = Vector3(knee,0.,-1.).normalized()
	var edge: Vector3 = hip+direction*sqrt(maxf(0.,length*length-pow(hip.y-low,2.)))
	var horizontal: Vector2 = Vector2(x-edge.x,z-edge.z)
	var min_y: float = low-sqrt(maxf(0.,shin*shin-horizontal.length_squared()))
	var pitch: float = -clampf((min_y-.119+chair.height)*8.6,0.,.68)*(1.-long_leg)+.24*long_leg
	var foot: Basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*foot_rest[i]
	Joint.apply(rig,id,Transform3D(foot,Vector3.ZERO))
	var floor_y: float = joint(ankle).y-actor.legs.sole_gap(id,0.)
	var target: Vector3 = Vector3(x,maxf(floor_y+lift,min_y),z)
	motion.solve(motion.bones[ankle-2],motion.bones[ankle-1],id,rig.to_local(to_global(target)),Vector3(knee,0.,-1.),1.)

# Estimate the pad beyond the last phalanx in metres. Use the current
# direction of that finger, including the wrist limits from supported_hand.
func fingertip(i: int, digit: int) -> Vector3:
	var base: int = i*15+digit*3
	var middle: Vector3 = to_local(rig.to_global(rig.get_bone_global_pose(actor.fingers.bones[base+1]).origin))
	var end: Vector3 = to_local(rig.to_global(rig.get_bone_global_pose(actor.fingers.bones[base+2]).origin))
	return end+(end-middle).normalized()*(.015 if digit==3 else .019)

# One frame on the sweater keeps the two hands together as the torso moves.
func waist_frame() -> Transform3D:
	var up: Vector3 = joint(1).direction_to(joint(3))
	var across: Vector3 = (joint(17)-joint(10)).slide(up).normalized()
	var frame: Basis = Basis(across,up,across.cross(up))
	var center: Vector3 = joint(1).lerp(joint(2),.025)-frame.z*.156
	return Transform3D(frame,center)

func hand(i: int) -> void:
	var s: float = -1. if i==0 else 1.
	var slot: int = 12+i*7
	var reach: float = maxf(chair.arm_reach,chair.lift_reach if i==0 else chair.tilt_reach)
	var press: float = smoothstep(0.,.89,reach)
	var rest: float = smoothstep(0.,1.,left_pad if i==0 else right_pad)
	# A short reach to a switch takes priority over the resting pose.
	var pad: float = maxf(press,rest)
	var knee: Vector3 = joint(slot-5)
	var deep: float = smoothstep(.25,.93,chair.tilt)*(1.-body_lean)
	# The left hand settles over the right and lifts first to free it.
	var top: bool = i==0
	var release: float = maxf(reach,.52*chair.tilt_reach) if top else reach
	var fold: float = smoothstep(.13 if top else .0,1. if top else .87,clasp)
	fold *= 1.-smoothstep(0.,.81 if top else .94,release)
	var thigh: Vector3 = joint(slot-6).lerp(knee,.64+.17*body_lean-(.158+.024*s*side)*deep)
	var contact: Vector3 = thigh+Vector3(s*(-.009+.014*deep),.101,0.)
	var button: Vector3 = to_local(chair.paddles[i].global_position)
	var cushion: Vector3 = button+Vector3(0.,.018,-.006)
	cushion.z += lerpf(-.020,.097,deep)*(1.-press)
	contact = contact.lerp(cushion,pad)
	contact.y += .079*sin(PI*pad)
	var direction: Vector3 = Vector3(-s*(.46-.18*body_lean),-.22,-1.).lerp(Vector3(0.,-.05,-1.),pad)
	var x: Vector3 = direction.normalized()*s
	var y: Vector3 = Vector3.UP.slide(x).normalized()
	var palm: Basis = Basis(x,y,x.cross(y))
	# Rest the heel of the palm on the control. At deep recline the hand
	# slides back and the fingers take up the remaining reach.
	var grip: float = .060+.075*smoothstep(.23,.55,chair.tilt*(1.-body_lean))
	var pivot: Vector3 = Vector3(s*lerpf(.092,grip,pad),0.,0.)
	# Open the elbows before the hands pass the side bolsters. As the
	# back reclines its padded edge moves below the elbow.
	var pole: Vector3 = Vector3(s*.81,-.82,.61).lerp(Vector3(s*.94,-.79,.04),smoothstep(0.,.84,pad))
	var away: Vector3 = global_basis.inverse()*chair.back.global_basis.z
	# A forward lean already clears the wings. Allow the elbow to trail
	# the shoulder so the forearm never folds vertically onto the key.
	pole.z += .63*body_lean*pad
	var clearance: float = .135+.23*sin(PI*pad)+.065*smoothstep(.005,.048,chair.arm_height)
	pole += away*lerpf(clearance,1.36,deep*(1.-.5*action))
	if fold>0.:
		var arc: float = sin(PI*fold)
		var point: Vector3 = Vector3(-s*.014,.007 if top else -.004,-.036 if top else 0.)
		contact = contact.lerp(abdomen*point,fold)
		contact -= abdomen.basis.z*arc*(.065 if top else .039)
		contact.x += s*.022*arc
		var along: Vector3 = Vector3(-s*.86,-.51,.036).normalized()*s
		var normal: Vector3 = Vector3.FORWARD.slide(along).normalized()
		var relaxed: Basis = abdomen.basis*Basis(along,normal,along.cross(normal))
		palm = palm.slerp(relaxed,fold)
		pivot.x = lerpf(pivot.x,s*.087,fold)
		var elbow: Vector3 = abdomen.basis*Vector3(s*.32,-.94,-.63)
		pole = pole.lerp(elbow,fold)
	var goal: Transform3D = Transform3D(palm,contact-palm*pivot)
	# Share long reaches with the shoulder girdle. Dropping the clavicle
	# keeps a slight elbow bend even at the armrests' lowest setting.
	var shoulder: int = rig.get_bone_parent(motion.bones[slot-2])
	var clavicle: Vector3 = joint(slot-2)-to_local(rig.to_global(rig.get_bone_global_pose(shoulder).origin))
	var line: Vector3 = goal.origin-joint(slot-2)
	var excursion: float = .49*smoothstep(.412,.524,line.length())
	motion.orient(shoulder,clavicle,line,excursion)
	var p: Transform3D = supported_hand(slot,goal,pivot,pole)
	arm(slot,p.origin,p.basis,pole)
	var squeeze: float = smoothstep(.72,1.,reach)
	var over_edge: float = 1.-smoothstep(.10,.45,chair.tilt*(1.-body_lean))
	for digit: int in 5:
		var curl: float = 6.+digit*2.
		var finger: Vector4 = Vector4(curl,curl*1.34,curl*.58,(digit-1.5)*3.)
		if digit==4:
			finger = Vector4(6.,9.+10.*squeeze,5.,4.)
		else:
			var supported: Vector4 = Vector4(2.+squeeze*1.5+5.*over_edge,4.+digit+9.*over_edge,2.+4.*over_edge,finger.w)
			finger = finger.lerp(supported,pad)
		if fold>0.:
			var curl_in: float = smoothstep(.28+.045*digit,1.,fold)
			var soft: Vector4 = Vector4(4.+digit,9.+digit*2.,5.+digit,(digit-1.5)*1.6)
			if digit==4:
				soft = Vector4(8.,9.,4.,7.)
			finger = finger.lerp(soft,curl_in)
		actor.fingers.set_digit(i,digit,finger,1.,0.)
		if digit<4 and pad>.6 and fold==0.:
			var tip: Vector3 = fingertip(i,digit)
			var gap: float = tip.y-(.671+chair.arm_height)+smoothstep(.20,.227,-tip.z)*.060
			if gap<0.:
				# Open the knuckle as this fingertip meets the pad.
				finger.x += rad_to_deg(gap/.066)
				actor.fingers.set_digit(i,digit,finger,1.,0.)

func shade_feet() -> void:
	if not chair.floor_mat:
		return
	var points: PackedVector3Array = PackedVector3Array()
	for slot: int in [8,15]:
		var foot: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[slot])
		var toe: Transform3D = rig.global_transform*rig.get_bone_global_pose(motion.bones[slot+1])
		var thickness: Vector3 = Vector3.UP*(.003+actor.legs.sole_thickness*rig.global_basis.get_scale().y)
		points.append(foot*actor.legs.HEEL-thickness)
		points.append(toe*actor.legs.TIP-thickness)
	chair.floor_mat.set_shader_parameter("shoe_points",points)

func advance(dt: float) -> void:
	if not chair.occupied or dt<=0.:
		return
	transfer(dt)
	actor.elapsed += dt
	var t: float = actor.elapsed
	var tilt: float = chair.tilt
	# At deep recline the shoulders must leave the backrest to reach the
	# controls. Keep the pelvis seated while the upper body comes forward.
	var back: float = tilt*(1.-.78*body_lean)*(1.-.34*action*smoothstep(.36,1.,tilt))
	# Settle into the lumbar cushion gradually, but unload it promptly
	# when the back comes up or a hand reaches for a control.
	var load: float = smoothstep(.20,.64,back)*(1.-action)*(1.-body_lean)
	supported = lerpf(supported,load,1.-exp(-dt*(11. if load<supported else 4.5))) if posture_ready else load
	actor.position = Vector3(-.016*rock,0.,.087*back-.043*body_lean-.013*supported)
	actor.fingers.reset_palms()
	motion.update(dt,0.,0.,0.)
	foot_rest[0] = rig.get_bone_global_pose(motion.bones[8]).basis.orthonormalized()
	foot_rest[1] = rig.get_bone_global_pose(motion.bones[15]).basis.orthonormalized()
	# Share the bend between pelvis, lumbar and thoracic spine. The
	# upper ribs round forward a little when the back takes her weight.
	var pelvis: float = (.32+.15*supported)*back
	var pitch: float = back*1.22-.038*smoothstep(.62,1.,back)-.51*body_lean
	pitch -= .105*action+.059*drift.z+pelvis
	actor.desk_pose.rotate_joint(rig,motion.bones[0],Vector3(pelvis,0.,0.))
	for j: int in 3:
		var share: float = [.74,.17,.09][j]
		var curve: float = [.092,-.020,-.107][j]
		var bend: float = pitch*share+curve*supported
		actor.desk_pose.rotate_joint(rig,motion.bones[1+j],Vector3(bend,turn*share,rock*share))
	# Let the shoulders slide forward on the ribs as the upper back
	# rounds. The hand IK below uses these corrected shoulder positions.
	for i: int in 2:
		var shoulder: int = rig.get_bone_parent(motion.bones[10+i*7])
		var s: float = -1. if i==0 else 1.
		var advance: Vector3 = Vector3(0.,s*.135,-s*.073)*supported
		var ribs: Basis = rig.get_bone_global_pose(motion.bones[3]).basis.orthonormalized()
		actor.desk_pose.rotate_joint(rig,shoulder,ribs*advance)
	var glance: float = .107*sin(t*.84)+turn*.57
	var nod: float = -.057-.44*back+.22*body_lean-.27*action+.023*sin(t*1.26)
	head_pitch = lerpf(head_pitch,nod,1.-exp(-dt*11.)) if posture_ready else nod
	posture_ready = true
	for j: int in [4,5]:
		var tuck: float = .55 if j==4 else .45
		actor.desk_pose.rotate_joint(rig,motion.bones[j],Vector3(head_pitch*tuck,glance*.5,-.265*rock))
	abdomen = waist_frame()
	for i: int in 2:
		legs(i)
		hand(i)
	actor.animate_face(dt)
	for eye: String in ["L","R"]:
		actor.pose("J_Adj_"+eye+"_FaceEye",Vector3(-.11*action,.045*sin(t*.84)+.14*turn,0.))
	actor.legs.clear_floor(motion,0.,false)
	shade_feet()
	actor.deformation.apply()
	actor.hem.update(dt,rig,motion,actor.shorts_material)
	actor.update_hair(dt)
