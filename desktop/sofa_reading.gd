extends "res://seated_rig.gd"
## A reversible move from a settled seat onto the elbows. The authored
## coordinates use the sofa frame (+Z toward the front of the cushion).
const Sofa = preload("res://sofa.gd")
const Book = preload("res://writing_book.gd")
const END: float = 4.86
var wanted: bool = false
var clock: float = 0.
var idle: float = 0.
var seat: Sofa
var book: Book
var frame: Transform3D
var cheek: Vector3
var page: Vector3
var reach_gap: Vector2
var body: float
var side_load: float = 0.
var rate: float = 0.
var settle: float
var look: float
var hand_skin: ShaderMaterial
var push: float
var breath: float
var slippers: Array[MeshInstance3D] = []
var worn: Array[MeshInstance3D] = []

func reset() -> void:
	restore_feet()
	wanted = false
	clock = 0.
	body = 0.
	side_load = 0.
	rate = 0.
	settle = 0.
	idle = 0.
	push = 0.
	if rig:
		rig.rotation = Vector3.ZERO
	if book:
		book.hide()

func advance(dt: float, seated: bool) -> void:
	var was_reading: bool = clock>0.
	# Bleed off momentum before changing direction if interrupted.
	var goal: float = END if wanted and seated else 0.
	var speed: float = signf(goal-clock)
	rate = move_toward(rate,speed,dt*13.)
	clock = clampf(clock+dt*rate,0.,END)
	if clock==END or clock==0.:
		rate = 0.
	if clock>=END:
		idle += dt
	elif clock<=0. and was_reading:
		restore_feet()
		idle = 0.
		if book:
			book.hide()
	push = move_toward(push,1. if not wanted and clock>0. else 0.,dt*1.5)
	body = smoothstep(.70,3.65,clock)
	settle = smoothstep(2.81,4.64,clock)
	breath = sin(1.64*idle)*settle
	var cycle: float = fmod(idle,10.5)
	look = 1.-smoothstep(2.31,3.56,cycle)+smoothstep(8.76,10.5,cycle)

func point(slot: int) -> Vector3:
	return frame*rig.get_bone_global_pose(motion.bones[slot]).origin

func pose_basis(slot: int, target: Basis, weight: float) -> void:
	var id: int = motion.bones[slot]
	var old: Basis = rig.get_bone_global_pose(id).basis.orthonormalized()
	var to_rig: Basis = frame.basis.orthonormalized().transposed()
	var next: Basis = old.slerp(to_rig*target,weight)
	Joint.apply(rig,id,Transform3D(next,Vector3.ZERO))

func prop() -> void:
	if not book:
		book = Book.new()
		seat.add_child(book)
		book.letter.trace(book.letter.duration)
		book.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		book.open_to(1.)
	# The open reading copy rests against the rolled arm. Keep the
	# bottom page edge on the same spot as her hand tips the spine up.
	var tip: float = 1.113+.10*smoothstep(4.32,4.82,clock)+.018*breath
	var bottom: Vector3 = Vector3(-.499,.451,.153)
	var z: Vector3 = Vector3(cos(tip),-sin(tip),0.)
	var y: Vector3 = Vector3(sin(tip),cos(tip),0.)
	var axes: Basis = Basis(Vector3.UP,-.425)*Basis(Vector3.FORWARD,y,z)
	var centre: Vector3 = bottom-axes.z*.092
	book.transform = Transform3D(axes,centre-axes.y*.766)
	book.visible = true
	page = centre+axes*Vector3(.041,.003,-.057)
	book.paper.set_shader_parameter("grip",Vector2(.041,-.057))

# Leave the slippers at the planted footprints. Read the skin transforms
# before rolling the hips, so the soles stay still until she sits up.
func release_feet(actor: Actor) -> void:
	if not worn.is_empty() or actor.shoes.worn.size()<2:
		return
	for i: int in 2:
		var id: int = motion.bones[8+7*i]
		if slippers.size()<=i:
			var slipper: MeshInstance3D = MeshInstance3D.new()
			seat.add_child(slipper)
			slippers.append(slipper)
		# Refresh on every visit, including after another fitting.
		slippers[i].mesh = actor.shoes.wardrobe_pair[i]
		if not slippers[i].mesh and i<actor.shoes.rack.size():
			slippers[i].mesh = actor.shoes.rack[i].mesh
		var skin: Transform3D = rig.get_bone_global_pose(id)*rig.get_bone_global_rest(id).affine_inverse()
		slippers[i].global_transform = rig.global_transform*skin
		worn.append(actor.shoes.worn[i])
		slippers[i].visible = worn[i].visible
		worn[i].hide()

func restore_feet() -> void:
	if hand_skin:
		hand_skin.set_shader_parameter("cheek_support",0.)
		hand_skin = null
	for i: int in worn.size():
		worn[i].visible = slippers[i].visible
		slippers[i].hide()
	worn.clear()

func segment(axis: Vector3, direction: Vector3, child: int) -> Basis:
	var y: Vector3 = -direction.normalized()
	var z: Vector3 = axis.cross(y).normalized()
	var rest: Vector3 = rig.get_bone_rest(motion.bones[child]).origin
	return Basis(y.cross(z),y,z)*Basis(Quaternion(rest.normalized(),Vector3.DOWN))

func knee_frame(t: float, s: float) -> Basis:
	var yaw: float = lerpf(-.055*s,PI*.5+s*.012,smoothstep(1.61,3.10,t))
	var pitch: float = .161-.207*smoothstep(1.93,3.29,t)
	var forward: Vector3 = Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var axis: Vector3 = Vector3(-cos(yaw),0.,sin(yaw))
	axis = axis.rotated(forward,PI*smoothstep(.90,3.12,t))
	var across: Vector3 = frame.basis.x.normalized().slide(forward).normalized()
	axis = axis.slerp(across,.46*smoothstep(2.15,2.80,t)*(1.-smoothstep(2.85,3.38,t)))
	return Basis(axis,-forward,forward.cross(axis))

func leg(i: int) -> void:
	var slot: int = 6+i*7
	var s: float = -1. if i==0 else 1.
	var t: float = clock-.112*i
	var tuck: float = smoothstep(2.22,3.74,t)
	var bob: float = .058*sin(idle*1.52+s*.64)+.035*sin(idle*2.27+1.8*s)
	# Bring the knees up together, then roll onto the front of the thighs.
	# Carry one hinge through the entire turn. Deriving it from two free
	# endpoint targets can reverse the knee as the legs pass through straight.
	var knee: Basis = knee_frame(t,s)
	var axis: Vector3 = knee.x
	var forward: Vector3 = -knee.y
	# Keep the heels tucked during the pivot, then relax each ankle.
	var flex: float = 1.40+.47*smoothstep(.95,2.46,t)+s*.128*smoothstep(1.1,2.65,t)
	# Give the trailing heel room to clear the front seam before
	# pulling it in. Keep the pivot short of full extension.
	flex -= (.066+.208*i)*sin(PI*smoothstep(1.33,2.83,t))
	flex += .205*sin(PI*smoothstep(.0,1.65,t))
	flex += (.035+s*.043+bob)*tuck
	# Bend the leading knee first. The trailing leg clears the sofa
	# seam before its heel is drawn in away from the curtain.
	if i==0:
		flex += .435*sin(PI*smoothstep(1.23,2.58,t))
	else:
		flex += .106*sin(PI*smoothstep(1.58,2.40,t))
	var lower: Vector3 = forward.rotated(axis,-flex)
	var thigh: Basis = segment(axis,forward,slot+1)
	var shin: Basis = segment(axis,lower,slot+2)
	var amount: float = smoothstep(.04,1.02,t-.106*i)
	var foot: float = -.07-.47*tuck+.238*sin(PI*smoothstep(1.29,2.46,t))+.051*sin(idle*1.91+s)*settle
	pose_basis(slot,thigh,amount)
	pose_basis(slot+1,shin,amount)
	pose_basis(slot+2,shin*Basis(Vector3.RIGHT,foot)*Basis(Vector3.UP,-s*.105),amount)

func upper(actor: Actor) -> void:
	var up: Basis = frame.basis.orthonormalized()
	# The hand takes weight before the pelvis tilts. Let the upper
	# ribs lead the side roll a little, then ease into elbow support.
	var lead: float = smoothstep(1.24,2.16,clock)*(1.-smoothstep(2.16,3.15,clock))
	# Hold the chest up through the braced arm until the opposite elbow
	# comes down. Lead with the shoulders when pushing back to sitting.
	var prop_up: float = smoothstep(1.44,2.15,clock)*(1.-smoothstep(2.36,3.28,clock))
	var over_palm: float = smoothstep(.36,.96,clock)*(1.-smoothstep(1.29,2.18,clock))
	for j: int in 4:
		var arch: float = [0.,.17,.355,.565][j]
		var angle: float = arch*smoothstep(1.79,3.13,clock)+.014*breath*j/3.
		var spine: Basis = up*Basis(Vector3.BACK,-.31*over_palm*minf(j,1.))
		spine *= Basis(Vector3.UP,-(.39-.12*push)*lead*j/3.)
		spine = Basis(Vector3.BACK,-(.385+.055*push)*prop_up*minf(.63*j,1.))*spine
		pose_basis(j,spine*Basis(Vector3.RIGHT,angle),smoothstep(.1,1.45,clock))
	# Look back at the pages, then briefly across the room.
	var glance: float = look*smoothstep(2.83,4.68,clock)
	var forward: Vector3 = Vector3(-.79,-.55+.38*glance,.18+.86*glance).normalized()
	var x: Vector3 = forward.cross(Vector3.UP).normalized()
	var head: Basis = Basis(x,x.cross(forward),-forward)*Basis(Vector3.BACK,.09+.016*breath)
	pose_basis(4,up.slerp(head,.67),smoothstep(.58,2.83,clock))
	pose_basis(5,head,smoothstep(.65,2.63,clock))
	cheek = point(5)+head*Vector3(-.055,-.022,-.071)
	actor.pose("J_Adj_L_FaceEye",Vector3(-.046*(1.-look),.027*sin(idle*1.26),0.))
	actor.pose("J_Adj_R_FaceEye",Vector3(-.046*(1.-look),.027*sin(idle*1.26),0.))

func shape_fingers(actor: Actor, i: int, amount: float, hold: float, lift: float) -> void:
	# Unload the fingertips after the palm heel, then curl in sequence.
	var carrying: float = sin(PI*amount)+sin(PI*hold)
	if i==0:
		carrying = maxf(carrying,.72*amount*(1.-hold))
	for d: int in 5:
		var fan: float = (d-1.5)*4.8
		var rest: Vector4 = Vector4(2.,4.+d,2.,fan)
		var carry: Vector4 = Vector4(8.+d,12.+d*4.,7.+d,fan*.58)
		var grip: Vector4 = Vector4(9.+d*3.,19.+d*4.,8.+d,fan*.65)
		if i==1:
			grip = Vector4(2.+d*4.,4.+d*6.,3.+d*2.,fan*.52)
		if d==4:
			rest = Vector4(1.,5.,4.,-8.)
			carry = Vector4(8.,12.,7.,2.)
			grip = Vector4(14.,14.,9.,11.) if i==0 else Vector4(17.,12.,7.,21.)
		var gesture: Vector4 = rest.lerp(carry,carrying)
		var close: float = smoothstep(.24+.056*d,.95,hold)
		gesture = gesture.lerp(grip,close)
		gesture.y += (1.5+d*.33)*lift
		actor.fingers.set_digit(i,d,gesture,amount,4.*close)
	actor.fingers.grip_arch(i,hold*.35,false)

func hand(actor: Actor, i: int) -> void:
	var slot: int = 12+7*i
	var s: float = -1. if i==0 else 1.
	var a: int = motion.bones[slot-2]
	var b: int = motion.bones[slot-1]
	var c: int = motion.bones[slot]
	# First brace with the right hand. The left arm stays with the lap
	# until then, floats clear of the skirt, and settles on its elbow.
	var near: bool = i==0
	var amount: float = smoothstep(.91,1.57,clock) if near else smoothstep(.02,.93,clock)
	if amount<=0.:
		return
	var hold: float = smoothstep(3.13,4.37,clock) if near else smoothstep(3.64,4.80,clock)
	var lift: float = sin(PI*hold)
	shape_fingers(actor,i,amount,hold,lift)
	var shoulder: Vector3 = point(slot-2)
	var seated_elbow: Vector3 = point(slot-1)
	var seated_wrist: Vector3 = point(slot)
	var u: float = shoulder.distance_to(seated_elbow)
	var v: float = seated_elbow.distance_to(seated_wrist)
	var start_palm: Basis = (frame.basis*rig.get_bone_global_pose(c).basis).orthonormalized()
	var anchor: Vector3 = cheek
	var pivot: Vector3 = Vector3(-.077,-.014,0.)
	var direction: Vector3 = Vector3(-.38,.91,.01)
	var dorsal: Vector3 = Vector3(-.16,-.36,1.)
	var hint: Vector3 = Vector3(.34,-1.,.13)
	if not near:
		# The first palm stays planted until the other elbow can bear
		# weight. On the return, set it down before lifting the head.
		var brace: Vector3 = Vector3(-.407+.016*push,.449,.129)
		anchor = brace.lerp(page,hold)+Vector3(-.032,.053,.023)*lift
		direction = Vector3(-.9,-.122,.18).lerp(Vector3(-.808,.632,.073),hold)
		dorsal = Vector3.UP.lerp(Vector3(.84,.34,.55),hold)
		var index: int = actor.fingers.bones[17]
		var pad: Vector3 = rig.get_bone_global_pose(index)*Vector3(.016,-.004,0.)
		pivot = Vector3(.079,-.014,0.).lerp(rig.get_bone_global_pose(c).affine_inverse()*pad,hold)
		var shift: float = smoothstep(.18,.99,clock)
		hint = Vector3(-.68,-.23,-.16).lerp(Vector3(.85,-.24,-.71),shift)
		hint.z -= .35*sin(PI*shift)
		hint.z += .38*smoothstep(1.82,2.53,clock)
		hint = hint.lerp(Vector3(.83,-.61,-.11),hold)
		hint = (seated_elbow-shoulder).normalized().lerp(hint,amount)
	var x: Vector3 = direction.normalized()*s
	var y: Vector3 = dorsal.slide(x).normalized()
	var palm: Basis = Basis(x,y,x.cross(y))
	var wrist: Vector3 = anchor-frame.basis.get_scale().x*(palm*pivot)
	if not near:
		wrist = seated_wrist.lerp(wrist,amount)+Vector3(-.071,.066,.015)*sin(PI*amount)
		palm = start_palm.slerp(palm,amount)
	var axis: Vector3 = (wrist-shoulder).normalized()
	var reach: float = clampf(shoulder.distance_to(wrist),.05,u+v-.002)
	var along: float = (u*u-v*v+reach*reach)/(2.*reach)
	var elbow: Vector3 = shoulder+axis*along+hint.slide(axis).normalized()*sqrt(maxf(0.,u*u-along*along))
	var arm_dir: Vector3 = elbow.direction_to(shoulder+axis*reach)
	if near:
		# Lead with the elbow beside the ribs. Keep the fingers in line
		# with the forearm throughout the sweep, without a palm-down stop.
		var reach_out: float = smoothstep(1.46,2.52,clock)
		var rest: float = smoothstep(2.35,3.49,clock)
		var upper_dir: Vector3 = Vector3(.192,-.115,.09).lerp(Vector3(.195,-.102,.116),reach_out)
		upper_dir = upper_dir.lerp(Vector3(.12,-.198,.095),rest)
		var lower_dir: Vector3 = Vector3(-.021,-.114,.205).lerp(Vector3(-.214,-.084,.094),reach_out)
		lower_dir = lower_dir.lerp(Vector3(-.204,.109,.048),rest)
		# Clear the highest fold before swinging the forearm forward.
		var clearance: float = 1.-smoothstep(1.74,2.32,clock)
		upper_dir.y += .025*clearance
		lower_dir.y += .096*clearance+push*.017*sin(PI*reach_out)
		var raised: Vector3 = (seated_elbow-shoulder).lerp(upper_dir.normalized()*u,amount)
		var free_dir: Vector3 = (seated_wrist-seated_elbow).lerp(lower_dir.normalized()*v,amount).normalized()
		elbow = shoulder+raised.normalized().lerp((elbow-shoulder)/u,hold).normalized()*u
		arm_dir = free_dir.lerp(arm_dir,hold).normalized()
		var toward: Vector3 = (lower_dir.normalized()+Vector3(0.,.27-.36*clearance,.015)).normalized()
		var back: Vector3 = Vector3.UP.lerp(Vector3.BACK,reach_out).slide(toward).normalized()
		var loose: Basis = Basis(-toward,back,back.cross(toward))
		palm = start_palm.slerp(loose,amount).slerp(palm,hold)
	var axes: Basis = frame.basis.orthonormalized().transposed()
	var fingers: Vector3 = palm.x*s
	var deviation: float = arm_dir.angle_to(fingers)
	var limit: float = deg_to_rad(33. if near else 36.+37.*amount*(1.-hold))
	if deviation>limit:
		palm = Basis(Quaternion.IDENTITY.slerp(Quaternion(fingers,arm_dir),1.-limit/deviation))*palm
	motion.orient(a,joint(slot-1)-joint(slot-2),axes*(elbow-shoulder),1.)
	motion.orient(b,joint(slot)-joint(slot-1),axes*arm_dir,1.)
	motion.align_forearm(b,c,axes*palm,1.)
	pose_basis(slot,palm,1.)
	reach_gap[i] = (frame*(rig.get_bone_global_pose(c)*pivot)).distance_to(anchor)

# As she rolls, transfer pressure from the seated patch to two rows of
# supports along her front. Only points below the upholstery deform it.
func support_points(points: PackedVector3Array) -> void:
	var load: float = smoothstep(.92,1.84,clock)
	if clock>.82:
		var pressure: Vector3 = point(19)-Vector3.UP*.035
		points[15] = points[15].lerp(pressure,smoothstep(.82,.98,clock))
	if load<=0.:
		return
	for i: int in 2:
		var hip: Vector3 = point(6+i*7)
		var knee: Vector3 = point(7+i*7)
		var elbow: Vector3 = point(11+i*7)
		var wrist: Vector3 = point(12+i*7)
		var offset: Vector3 = (point(13)-point(6)).normalized()*(.064 if i==1 else -.064)
		var support: Array[Vector3] = [
			knee-Vector3.UP*.068,hip.lerp(knee,.64)-Vector3.UP*.08,
			hip.lerp(knee,.31)-Vector3.UP*.096,hip-Vector3.UP*(.108-.016*side_load),
			point(1)+offset-Vector3.UP*.089,point(2)+offset-Vector3.UP*.102,
			elbow-Vector3.UP*.032,wrist-Vector3.UP*.035]
		for j: int in 8:
			var k: int = i*8+j
			points[k] = points[k].lerp(support[j],load)

func apply(actor: Actor, sofa: Sofa) -> void:
	if clock<=0.:
		return
	rig = actor.rig
	motion = actor.motion
	seat = sofa
	release_feet(actor)
	hand_skin = actor.body_skin
	if hand_skin:
		hand_skin.set_shader_parameter("cheek_support",smoothstep(3.35,4.33,clock))
	var seated: Vector3 = seat.to_local(rig.to_global(rig.get_bone_global_pose(motion.bones[0]).origin))
	# The pelvis tips onto the supporting hip first. Roll around the
	# spine after the feet clear the edge, without deriving pelvic
	# rotation from the knee hinges.
	var tip: float = smoothstep(.76,2.42,clock)
	var roll: float = smoothstep(1.82,3.41,clock)
	side_load = sin(PI*.5*tip)*cos(PI*.5*roll)
	var target: Vector3 = seated.lerp(Vector3(.052,.518+.002*breath,.170),smoothstep(.88,3.40,clock))
	target.x -= .10*sin(PI*body)
	target.y += .027*sin(PI*smoothstep(.40,1.97,clock))+.022*sin(PI*smoothstep(.58,1.74,clock))
	target.y += .088*side_load*side_load
	# Unweight the lower hip over the supporting palm before sitting up.
	target.y += .014*push*side_load
	target.x -= .012*push*side_load
	target.z += .084*sin(PI*smoothstep(.75,3.05,clock))
	var base: Basis = Basis(Vector3.BACK,-tip*PI*.5)*Basis(Vector3.UP,-roll*PI*.5)
	rig.quaternion = base.get_rotation_quaternion()
	rig.global_position += seat.to_global(target)-rig.to_global(rig.get_bone_global_pose(motion.bones[0]).origin)
	frame = seat.global_transform.affine_inverse()*rig.global_transform
	global_transform = rig.global_transform
	prop()
	upper(actor)
	for i: int in 2:
		leg(i)
		hand(actor,i)
