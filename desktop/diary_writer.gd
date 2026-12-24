extends "res://seated_rig.gd"
## All pose targets are in metres about the diary spine, facing the monitor (-Z).
const Book = preload("res://writing_book.gd")
const GamingCorner = preload("res://gaming_corner.gd")
const Computer = preload("res://computer.gd")
const DESK_OFFSET: Vector3 = Vector3(-.158,0.,-.188)

const TIP: Vector3 = Vector3(.10936,-.07836,.00069)
const SHAFT: Vector3 = Vector3(-.5584,.708,-.43236)
const GRIP: Array[Vector4] = [Vector4(28.45,54,26,-1),Vector4(42,68,31,2),Vector4(53,76,44,1),Vector4(51,79,49,7)]
const THUMB: Array[Vector3] = [Vector3(39,-24.9,-20),Vector3(20,-14,16),Vector3(15,-7.4,7)]
var actor: Actor = Actor.new()
var book: Book = Book.new()
var pen: MeshInstance3D
var corner: GamingCorner
var computer: Computer
var using_pc: bool = false
var chair_pose: Dictionary = {}
const Routine = preload("res://diary_routine.gd")
var routine: Routine = Routine.new()
var exchange_palm: Basis
const CAP_THUMB: Array[Vector3] = [Vector3(-44,-30,-6),Vector3(-27,-16,1),Vector3(-22,-9.7,-3)]
const PULL_THUMB: Array[Vector3] = [Vector3(-19,-27,-38),Vector3(-11,-17,-20),Vector3(2,-15,-13)]

var elapsed: float = 0.
var contact_error: float = 0.
var gaze: Vector3 = Vector3(.02,.767,-.04)
var support: Vector3
var grip: Vector3
var pen_tip: Vector3
var barrel: Basis

func setup(eye: Camera3D, furniture: GamingCorner, pc: Computer) -> bool:
	corner = furniture
	computer = pc
	# The hall tray belongs to the full-house rig, outside this room.
	var hall: Node3D = Node3D.new()
	add_child(hall)
	hall.hide()
	var door: StaticBody3D = StaticBody3D.new()
	hall.add_child(door)
	add_child(actor)
	actor.set_physics_process(false)
	actor.setup(eye,door)
	if not actor.free3 or not actor.fingers:
		return false
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.rotation.y = 0.
	actor.position = Vector3(0.,0.,.473)
	actor.legs.sample_floor = false
	if actor.source_hair:
		actor.hair_motion.writing = true
	actor.legs.house_mats = false
	actor.desk_weight = 1.
	rig = actor.rig
	motion = actor.motion
	motion.change("chair")
	add_child(book)
	pen = corner.stationery.get_node("Pen").duplicate() as MeshInstance3D
	add_child(pen)
	# Undo the baked drawer angle of the Blender mesh, pivot on the metal point.
	var axis: Vector3 = Vector3(-sin(.18),0.,cos(.18))
	pen_tip = Vector3.UP*.0065-axis*.075
	var z: Vector3 = SHAFT.normalized()
	var y: Vector3 = Vector3.UP.slide(z).normalized()
	barrel = Basis(y.cross(z),y,z)*Basis(Vector3.UP,.18)
	exchange_palm = writing_palm(.65,-.15)
	routine.bind(self,corner,computer.finishes["Felt"] as ShaderMaterial,book,
		Transform3D(exchange_palm*barrel,Routine.HANDOFF-exchange_palm*(barrel*pen_tip)))
	hide()
	return true

func occupy(on: bool, at_pc: bool = false) -> void:
	if visible and on and using_pc!=at_pc:
		occupy(false)
	if visible==on:
		return
	using_pc = on and at_pc
	visible = on
	actor.seated_shorts(on)
	var chair: GamingCorner.RollingChair = corner.chair
	chair.direction = Vector3.ZERO
	chair.velocity = Vector3.ZERO
	chair.spin_input = 0.
	if on:
		for key: String in ["position","angle","want_angle","tilt","want_tilt","height","want_height","arm_height","want_arms","turned"]:
			chair_pose[key] = chair.get(key)
		chair.position = DESK_OFFSET+Vector3(0.,0.,-actor.position.z)
		chair.angle = 0.
		chair.want_angle = 0.
		chair.turned = true
		chair.tilt = 0.
		chair.want_tilt = 0.
		chair.height = 0.
		chair.want_height = 0.
		chair.arm_height = 0.
		chair.want_arms = 0.
	else:
		for key: String in chair_pose:
			chair.set(key,chair_pose[key])
	chair.apply_pose()
	chair.shadows()
	computer.make_space(on and not using_pc)
	if using_pc:
		book.hide()
		pen.hide()
		actor.greeting = 0.
		actor.motion.change("chair")
	elif on:
		replay()
		advance(.001)
	else:
		routine.release()

func over_book(world_point: Vector3) -> bool:
	var p: Vector3 = to_local(world_point)
	return book.visible and absf(p.y-.755)<.018 and absf(p.x)<Book.W+.006 and absf(p.z)<Book.H*.5+.006

func replay() -> void:
	elapsed = 0.
	contact_error = 0.
	reach_error = 0.
	routine.begin()
	book.letter.reset()

func hold_paper(t: float) -> void:
	var x: Vector3 = -Vector3(.50,-.10,-.85).normalized()
	var y: Vector3 = Vector3.UP.slide(x).normalized()
	var palm: Basis = Basis(x,y,x.cross(y))
	var wrist: Vector3 = Vector3(-.170,.797,.081+.002*sin(t*.53))
	routine.left_hand(Transform3D(palm,wrist))

func move_left() -> void:
	var pole: Vector3 = Vector3(-.8,-.92,.62)
	var cap: float = routine.progress(6.47,7.48)*(1.-routine.progress(8.27,9.34))
	pole = pole.lerp(Vector3(.12,-.33,.95),cap)
	var p: Transform3D = supported_hand(12,routine.pose,routine.pivot,pole)
	routine.pose = p
	arm(12,p.origin,p.basis,pole)
	for d: int in 5:
		var curl: float = [7.2,6.,8.,11.,-4.][d]
		var flat: Vector4 = Vector4(curl,5.+d,3.,(d-1.5)*4.) if d<4 else Vector4(-4.,1,1,2)
		var finger: Vector4 = routine.left_curl[d].lerp(flat,routine.paper_weight)
		actor.fingers.set_digit(0,d,finger,1.,0.)
	# Oppose the fingertips at the edge of the pull and at the pen cap.
	var pressure: float = maxf(routine.handle_pressure,routine.left_pressure)
	if pressure>0.:
		for j: int in 3:
			var id: int = actor.fingers.bones[12+j]
			var child: int = actor.fingers.bones[mini(14,13+j)]
			var axis: Vector3 = rig.get_bone_global_pose(id).basis*rig.get_bone_rest(child).origin
			var pull_axis: Vector3 = PULL_THUMB[j]
			if j==2:
				pull_axis.x += 2.-23.*smoothstep(.3,1.,corner.travel[0])
			var cap_axis: Vector3 = CAP_THUMB[j]
			if j==2:
				cap_axis.y += 1.6*(1.-routine.rise)+2.4*routine.transfer
			var aim: Vector3 = p.basis*cap_axis if routine.left_pressure>0. else pull_axis
			motion.orient(id,axis,aim,pressure)
	support = joint(12)-p.basis.x*.105

func writing_palm(yaw: float, pitch: float) -> Basis:
	var x: Vector3 = Vector3(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
	var y: Vector3 = Vector3.UP.slide(x).normalized().rotated(x,1.135)
	return Basis(x,y,x.cross(y))

func hold_pen(target: Vector3, t: float) -> void:
	# Fine changes of pitch and yaw pivot the whole grip around the nib.
	var yaw: float = .58+.036*sin(2.6*t)+.018*sin(t*9.)-.65*(target.x-.05)
	var pitch: float = -.209+.012*cos(t*5.)-.52*book.letter.lift
	var ready: float = routine.progress(12.16,Routine.READY)
	var parked: float = routine.progress(Routine.LET_GO,10.72)*(1.-ready)
	var palm: Basis = exchange_palm.slerp(writing_palm(yaw,pitch),ready)
	target = Routine.HANDOFF.lerp(target,ready)+Vector3(.188,.010,-.047)*parked+Vector3.UP*.027*sin(ready*PI)
	var reach: float = routine.progress(8.33,Routine.PASS)
	var idle: Vector3 = Vector3(.165-.083*routine.lean,.746+.032*routine.lean,.374)
	var wrist_goal: Vector3 = idle.lerp(target-palm*TIP,reach)+Vector3.UP*.042*sin(PI*reach)
	var pole: Vector3 = Vector3(.8,-.92,.62)
	if reach<1.:
		var relaxed: Vector3 = Vector3(.00,.075,-.91).lerp(Vector3(.61,-.075,-.79),routine.lean).normalized()
		var dorsal: Vector3 = Vector3.UP.slide(relaxed).normalized()
		var neutral: Basis = Basis(relaxed,dorsal,relaxed.cross(dorsal))
		palm = neutral.slerp(exchange_palm,reach)
		var eased: Basis = supported_hand(19,Transform3D(palm,wrist_goal),Vector3.ZERO,pole).basis
		palm = eased.slerp(palm,smoothstep(.88,1.,reach))
	arm(19,wrist_goal,palm,pole)
	for d: int in 4:
		var pose: Vector4 = GRIP[d]
		# The outer fingers ease off the sheet when the pen lifts.
		if d>=2:
			pose.y += 1.2*sin(3.1*t+d)-book.letter.lift*190.
		actor.fingers.set_digit(1,d,Routine.REST[d].lerp(pose,routine.hand_closed),1.,13.*routine.hand_closed)
	actor.fingers.set_digit(1,4,Routine.REST[4],1.,0.)
	for j: int in 3:
		var id: int = actor.fingers.bones[27+j]
		var child: int = actor.fingers.bones[mini(29,28+j)]
		var axis: Vector3 = rig.get_bone_global_pose(id).basis*rig.get_bone_rest(child).origin
		motion.orient(id,axis,palm*THUMB[j],routine.hand_closed)
	if routine.phase<Routine.PASS:
		grip = joint(19)
		return
	var wrist: Vector3 = joint(19)
	var nib: Vector3 = wrist+palm*TIP
	grip = wrist+palm*Vector3(.082,-.038,0.)
	pen.basis = palm*barrel
	pen.position = nib-pen.basis*pen_tip
	contact_error = maxf(contact_error,nib.distance_to(target))

func advance(dt: float) -> void:
	routine.step(dt)
	elapsed = routine.writing_time
	actor.elapsed += dt
	book.letter.trace(elapsed)
	routine.update_props(self,book,pen)
	hold_paper(actor.elapsed)
	var target: Vector3 = book.nib()
	var finish: float = smoothstep(book.letter.duration,book.letter.duration+1.5,elapsed)
	var look: Vector3 = routine.target.lerp(target,routine.paper_weight)
	gaze = gaze.lerp(look,1.-exp(-dt*6.))
	actor.fingers.reset_palms()
	motion.update(dt,0.,0.,0.)
	var effort: float = routine.lean
	var lean: float = -.34+.014*sin(actor.elapsed*2.)+.25*gaze.z+.077*finish*routine.paper_weight
	lean = lerpf(lerpf(lean,-.034,routine.idle),-.59,effort)
	var turn: float = lerpf(-.28*gaze.x,.27,effort)
	var roll: float = lerpf(-.028,.925,effort)+.078*routine.progress(2.2,3.1)*(1.-routine.progress(3.9,4.5))
	for i: int in 3:
		var share: float = [.55,.28,.17][i]
		actor.desk_pose.rotate_joint(rig,motion.bones[i+1],Vector3(lean,turn,roll)*share)
	var nod: float = -.425-.35*gaze.z+.013*sin(actor.elapsed*1.8)+finish*.18*routine.paper_weight
	nod = lerpf(nod,-.114+.022*sin(actor.elapsed*1.62),routine.idle)
	var glance: float = clampf(-1.32*gaze.x,-.27,.54)
	for i: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,motion.bones[i],Vector3(nod,glance,.05-.54*effort)*(.46 if i==4 else .54))
	move_left()
	hold_pen(target,actor.elapsed)
	actor.greeting = finish*.34*routine.paper_weight
	actor.animate_face(dt)
	for side: String in ["L","R"]:
		actor.pose("J_Adj_"+side+"_FaceEye",Vector3(-.235,clampf(-.51*gaze.x,-.16,.18),0.))
	actor.legs.clear_floor(motion,0.,false)
	actor.deformation.apply()
	actor.hem.update(dt,rig,motion,actor.shorts_material)
	actor.update_hair(dt)
	book.update_ink(elapsed,support,grip)
