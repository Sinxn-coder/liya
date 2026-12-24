extends RefCounted
## Reversible desk choreography. Time is measured from the closed drawer,
## with the writing interval between the outward and return paths.
const GamingCorner = preload("res://gaming_corner.gd")
const Book = preload("res://writing_book.gd")
const REACH: float = 1.18
const OPEN: float = 2.0
const TAKE: float = 3.20
const LAND: float = 5.90
const PINCH: float = 7.51
const PASS: float = 9.54
const LET_GO: float = 9.90
const UNFOLD: float = 10.82
const FLAT: float = 12.08
const READY: float = 13.04
const HANDOFF: Vector3 = Vector3(-.047,.837,.166)
const TRAY: Basis = Basis(Vector3.UP,PI)
const REST: Array[Vector4] = [Vector4(18,21,8,-5),Vector4(21,24,10,-1),Vector4(25,27,14,2),Vector4(28,34,17,5),Vector4(9,12,8,5)]
const HANDLE: Array[Vector4] = [Vector4(30,68,32,-7),Vector4(34,76,32,0),Vector4(39,79,40,5),Vector4(44,78,45,10),Vector4(16,21,14,10)]
const SPINE: Array[Vector4] = [Vector4(18,37,19,-3),Vector4(19.65,43,24,-1),Vector4(25,38,19,1),Vector4(28,34,18,2),Vector4(14.1,16,8,2)]
const PINCER: Array[Vector4] = [Vector4(27.75,45,24,-2),Vector4(25.2,49,29,0),Vector4(31,54,31,2),Vector4(34,54,31,4),Vector4(14,16,9,3)]
const EDGE: Array[Vector4] = [Vector4(12,17,14,-3),Vector4(14,19,16,-1),Vector4(18,26,16,2),Vector4(23,29,20,6),Vector4(8,14,8,3)]
var corner: GamingCorner
var source_book: MeshInstance3D
var source_pen: MeshInstance3D
var closed: MeshInstance3D
var mat: ShaderMaterial
var time: float = 0.
var phase: float = 0.
var total: float
var writing_time: float
var returning: bool = false
var interrupted: bool = false
var finished: bool = false
var idle: float = 0.
var pose: Transform3D
var pen_pose: Transform3D
var book_pose: Transform3D
var pen_hold: Transform3D
var pivot: Vector3
var carry: float
var rise: float
var transfer: float
const SPINE_CONTACT: Vector3 = Vector3(-.1203,-.0515,-.004)
const CAP_CONTACT: Vector3 = Vector3(-.103,-.061,-.020)
const KNOB_CONTACT: Vector3 = Vector3(-.114,-.039,-.028)
const EDGE_CONTACT: Vector3 = Vector3(-.134,-.044,-.003)
const PEN_AXIS: Vector3 = Vector3(-.17902957,0.,.98384369)
var knob: Vector3
var handoff: Transform3D
var target: Vector3
var camera_focus: Vector3
var camera_weight: float
var lean: float
var left_pressure: float
var handle_pressure: float
var hand_closed: float
var paper_weight: float
var drawer_start: float
var lift: float
var turn: float
var left_curl: Array[Vector4] = []

func bind(parent: Node3D, furniture: GamingCorner, surface: ShaderMaterial, book: Book, exchange: Transform3D) -> void:
	corner = furniture
	mat = surface
	source_book = corner.stationery.get_node("Diary") as MeshInstance3D
	source_pen = corner.stationery.get_node("Pen") as MeshInstance3D
	closed = source_book.duplicate() as MeshInstance3D
	parent.add_child(closed)
	book.fit_cover(source_book)
	handoff = exchange
	total = READY*2.+book.letter.duration+1.8
	left_curl.resize(5)

func release() -> void:
	corner.writing = false
	corner.paused = false
	source_book.show()
	source_pen.show()
	corner.liner.set_shader_parameter("diary_shadow",1.)
	corner.liner.set_shader_parameter("pen_shadow",1.)
	mat.set_shader_parameter("book_shadow",Vector3.ZERO)

func begin() -> void:
	time = 0.
	interrupted = false
	finished = false
	returning = false
	writing_time = 0.
	phase = 0.
	drawer_start = corner.travel[0]
	corner.writing = true
	corner.targets[0] = drawer_start>0.
	corner.paused = true

func progress(start: float, end: float) -> float:
	return smoothstep(start,end,phase)

func put_away() -> void:
	if returning or interrupted:
		return
	interrupted = true
	if time>=REACH or corner.travel[0]==0.:
		time = total-phase

func step(dt: float) -> void:
	if finished:
		return
	if interrupted and time>=REACH and time<total-READY:
		time = total-phase
	# The slide's own clearance checks stay in charge. Wait with the hand on
	# the knob until the slide reaches its stop, including after an obstruction.
	var next: float = minf(total,time+dt)
	if time<=OPEN and next>OPEN and corner.travel[0]<1.:
		next = OPEN
	if time<=total-REACH and next>total-REACH and corner.travel[0]>0.:
		next = total-REACH
	time = next
	corner.paused = time<REACH
	returning = time>=total-READY
	finished = time>=total
	if finished:
		corner.writing = false
	phase = minf(READY,minf(time,total-time))
	if not interrupted:
		writing_time = clampf(time-READY,0.,total-2.*READY)
	idle = 1.-progress(.05,1.03)
	if time>=REACH:
		corner.targets[0] = time<total-OPEN
	elif drawer_start==0.:
		corner.targets[0] = false

func left_basis(direction: Vector3) -> Basis:
	var x: Vector3 = -direction.normalized()
	var y: Vector3 = Vector3.UP.slide(x).normalized()
	return Basis(x,y,x.cross(y))

func between(a: Transform3D, b: Transform3D, t: float, arc: Vector3 = Vector3.ZERO) -> Transform3D:
	var result: Transform3D = a.interpolate_with(b,t)
	result.origin += arc*sin(t*PI)
	return result

func update_props(owner: Node3D, book: Book, pen: MeshInstance3D) -> void:
	knob = owner.to_local(corner.drawers[0].to_global(Vector3(.532,.618,-.314)))
	var drawer_book: Vector3 = owner.to_local(source_book.global_position)
	var slide: float = progress(TAKE,3.54)
	lift = progress(3.52,4.27)
	carry = progress(4.02,5.65)
	var lower: float = progress(5.27,LAND)
	var center: Vector3 = drawer_book+Vector3(0.,0.,.034*slide)
	center = center.lerp(Book.CENTER,carry)
	center.y = lerpf(lerpf(drawer_book.y,.823,lift),Book.CENTER.y,lower)+.037*sin(PI*carry)
	center.z += .044*sin(PI*carry)
	var swing: float = sin(carry*PI)
	book_pose = Transform3D(Basis.from_euler(Vector3(.112,-.23,-.095)*swing)*TRAY,center)
	closed.transform = book_pose
	source_book.visible = phase<TAKE
	closed.visible = phase>=TAKE and phase<LAND
	book.visible = phase>=LAND
	turn = progress(UNFOLD,FLAT)
	book.open_to(turn)
	var size: float = .071*(1.+maxf(0.,-cos(turn*PI)))
	mat.set_shader_parameter("book_shadow",Vector3(.142-size,size,progress(5.45,LAND)))
	corner.liner.set_shader_parameter("diary_shadow",1.-progress(3.52,3.74))

	# The left fingers take the cap. The right fingers take the fluted grip.
	var drawer_pen: Transform3D = owner.global_transform.affine_inverse()*source_pen.global_transform
	rise = progress(PINCH,8.29)
	transfer = progress(8.14,PASS)
	pen_pose.basis = drawer_pen.basis.slerp(handoff.basis,transfer)
	source_pen.visible = phase<PINCH
	pen.visible = phase>=PINCH
	corner.liner.set_shader_parameter("pen_shadow",1.-progress(PINCH,7.73))
	# Retain the pinch on the same point while the arm brings the cap across.
	# Build the two grip frames once per pose, without projecting against a
	# near-vertical shaft midway through the lift.
	var cap_local: Vector3 = Vector3.UP*.0065+PEN_AXIS*.047
	var cap: Vector3 = (drawer_pen*cap_local).lerp(handoff*cap_local,transfer)
	cap += Vector3(.0,.236,.036)*rise*(1.-transfer)+Vector3.UP*.022*sin(PI*transfer)
	var z: Vector3 = -(drawer_pen.basis*PEN_AXIS).normalized()
	var x: Vector3 = Vector3.RIGHT.slide(z).normalized().rotated(z,.60-.69*rise)
	var start: Basis = Basis(x,z.cross(x),z)
	z = -(handoff.basis*PEN_AXIS).normalized()
	x = Vector3.BACK.slide(z).normalized().rotated(z,.35)
	var finish: Basis = Basis(x,z.cross(x),z)
	var palm: Basis = start.slerp(finish,transfer)
	pen_hold = Transform3D(palm,cap-palm*CAP_CONTACT)
	var shaft: Vector3 = pen_pose.basis*PEN_AXIS
	pen_pose.basis = Basis(Quaternion(shaft.normalized(),-palm.z))*pen_pose.basis
	pen_pose.origin = cap-pen_pose.basis*cap_local
	if phase<PASS:
		pen.transform = pen_pose

func left_hand(rest: Transform3D) -> void:
	handle_pressure = progress(.79,REACH)*(1.-progress(OPEN,2.40))
	var book_grip: float = progress(2.92,TAKE)*(1.-progress(LAND,6.22))
	left_pressure = progress(7.14,PINCH)*(1.-progress(PASS,LET_GO))
	var cover_grip: float = progress(10.50,UNFOLD)*(1.-progress(FLAT,12.42))
	for d: int in 5:
		var book_finger: Vector4 = SPINE[d]
		if d==4:
			book_finger.x -= lift*(6.-4.7*smoothstep(.26,.72,carry)+.77*smoothstep(.79,1.,carry))
		var pinch: Vector4 = PINCER[d]
		if d==0:
			pinch.x += .8*transfer
		if d==1:
			pinch.y += 14.*(1.-rise)
			pinch.z += 9.*(1.-rise)
		var page_finger: Vector4 = EDGE[d]
		if d==4:
			page_finger.x -= 8.*sin(PI*turn)
		left_curl[d] = REST[d].lerp(HANDLE[d],handle_pressure).lerp(book_finger,book_grip).lerp(pinch,left_pressure).lerp(page_finger,cover_grip)
	var at_rest: Transform3D = Transform3D(left_basis(Vector3(.08,-.21,-.95)),Vector3(-.16,.739,.371))
	var pull: Transform3D = Transform3D(left_basis(Vector3(-.65,-.35,-.68)),knob+Vector3(.044,.078,.091))
	var lip: Transform3D = Transform3D(left_basis(Vector3(-.85,-.05,-.65)),Vector3(-.58,.805,.406))
	var spine: Basis = book_pose.basis*TRAY
	var take: Basis = left_basis(Vector3(-.81,-.54+.56*lift,-.15-.47*lift))
	var set_down: Basis = left_basis(Vector3(.47,-.19,-.87))
	var grasp: Basis = take.slerp(set_down,carry)
	var anchor: Vector3 = book_pose.origin+spine*Vector3(-.071-.008*lift+.0026*carry,.012+.004*lift+.004*carry,.030)
	var grasp_book: Transform3D = Transform3D(grasp,anchor-grasp*SPINE_CONTACT)
	var retreat: Transform3D = Transform3D(left_basis(Vector3(-.53,-.17,-.71)),Vector3(-.467,.827,.272))
	var edge: Vector3 = Vector3(.135*cos(PI*turn),.771+.135*sin(PI*turn),.065)
	var cover_basis: Basis = left_basis(Vector3(.92-.56*turn,-.16+.37*sin(turn*PI),-.88))
	edge.y += .002-.010*turn-.003*smoothstep(.5,.8,turn)*(1.-smoothstep(.86,1.,turn))
	edge.x -= .004*sin(PI*turn)
	var cover: Transform3D = Transform3D(cover_basis,edge-cover_basis*EDGE_CONTACT)
	pivot = KNOB_CONTACT.lerp(SPINE_CONTACT,progress(OPEN,2.62)).lerp(CAP_CONTACT,progress(LAND,6.96))
	pivot = pivot.lerp(EDGE_CONTACT,progress(LET_GO,UNFOLD))
	pose = between(at_rest,pull,progress(.13,REACH),Vector3(.0,.015,.132))
	pose = between(pose,lip,progress(OPEN,2.62),Vector3(.0,.0,.076))
	pose = between(pose,grasp_book,progress(2.62,TAKE),Vector3(.0,.035,.0))
	pose = between(pose,retreat,progress(LAND,6.96),Vector3(.0,.043,.069))
	pose = between(pose,pen_hold,progress(6.96,PINCH),Vector3(.0,.022,.0))
	pose = between(pose,cover,progress(LET_GO,UNFOLD),Vector3(-.029,.035,.025))
	paper_weight = progress(FLAT,READY)
	pose = between(pose,rest,paper_weight,Vector3(.0,.044,.0))
	hand_closed = progress(9.05,PASS)
	lean = progress(.03,1.01)*(1.-progress(4.13,5.36))+progress(6.03,7.28)*(1.-progress(8.17,9.30))
	target = knob.lerp(book_pose.origin,progress(OPEN,2.76)).lerp(Vector3(0.,1.07,-.26),idle)
	target = target.lerp(pen_pose.origin,progress(5.93,6.92))
	target = target.lerp(edge,progress(9.83,10.78))
	camera_weight = 1.-progress(9.14,10.98)
	camera_focus = target.lerp(pose.origin,.38).lerp(knob+Vector3(.06,.024,.0),idle)
