extends SceneTree
## Run on a workstation with the reviewed local Free3 model.
const Room = preload("res://bedroom.gd")
var failed: bool = false
var peak_bend: float = 0.
var peak_twist: float = 0.
var peak_side: float = 0.
var peak_step_angle: float = 0.
var worst_joint: String
var last_rotations: Dictionary[int,Quaternion] = {}

func measure_arms(w: Room.Writer) -> void:
	# Track rendered bones, independent of the requested IK position. A palm
	# can hit the target while folding backwards or spinning the sleeve.
	for slot: int in [12,19]:
		var sign_x: float = -1. if slot==12 else 1.
		var shoulder: Vector3 = w.joint(slot-2)
		var elbow: Vector3 = w.joint(slot-1)
		var wrist: Vector3 = w.joint(slot)
		var upper: Vector3 = (elbow-shoulder).normalized()
		var along: Vector3 = (wrist-elbow).normalized()
		var hinge: Vector3 = sign_x*upper.cross(along).normalized()
		var hand: Basis = w.rig.get_bone_global_pose(w.motion.bones[slot]).basis.orthonormalized()
		var lower: Basis = w.rig.get_bone_global_pose(w.motion.bones[slot-1]).basis.orthonormalized()
		peak_bend = maxf(peak_bend,rad_to_deg(along.angle_to(sign_x*hand.x)))
		peak_twist = maxf(peak_twist,rad_to_deg(hinge.angle_to(lower.y)))
		peak_side = maxf(peak_side,rad_to_deg(absf(asin(clampf(hand.x.dot(lower.z),-1.,1.)))))
		for j: int in range(slot-2,slot+1):
			measure_step(w,w.motion.bones[j])
	for digit: int in w.actor.fingers.bones:
		measure_step(w,digit)
	for bone: int in w.actor.deformation.rolls:
		measure_step(w,bone)
	for bone: int in w.actor.deformation.bends:
		if bone>=0:
			measure_step(w,bone)

func measure_step(w: Room.Writer, id: int) -> void:
	var q: Quaternion = w.rig.get_bone_global_pose(id).basis.orthonormalized().get_rotation_quaternion()
	if not q.is_finite():
		check(false,"Non-finite pose")
		return
	if last_rotations.has(id):
		var angle: float = rad_to_deg(last_rotations[id].angle_to(q))
		if angle>peak_step_angle:
			worst_joint = "%s at %.2fs"%[w.rig.get_bone_name(id),w.routine.time]
			peak_step_angle = angle
	last_rotations[id] = q

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failed = true
		push_error(detail)

func run() -> void:
	var room: Room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	var pc: Room.Computer = room.computer
	var corner: Room.GamingCorner = room.corner
	var board: Vector3 = pc.keyboard.position
	var key: Vector3 = pc.keys[0].position
	var mouse: Vector3 = pc.target
	var keyboard_box: Vector3 = pc.keyboard_hit.position
	var chair: Vector3 = corner.chair.position
	var swivel: float = corner.chair.angle
	room.command("writing")
	if not room.writer:
		push_error("Missing reviewed Free3 rig")
		quit(1)
		return
	await physics_frame
	await physics_frame
	var w: Room.Writer = room.writer
	var routine: Room.Writer.Routine = w.routine
	var book: Room.Writer.Book = w.book
	var letter: Room.Writer.Book.Letter = book.letter
	check(room.mode=="writing" and w.visible,"Could not enter writing mode")
	check(routine.source_book.visible and routine.source_pen.visible and not w.book.visible and not w.pen.visible,"Missing drawer items at startup")
	check(pc.keyboard.position.z>board.z+.12 and pc.target.x<mouse.x,"Writing space obstructed")
	check(letter.strokes.is_empty() and letter.lift>0.,"Ink appeared before first contact")
	var initial_point: Vector2 = letter.samples[0]
	var near: float = INF
	for vertex: Vector3 in w.pen.mesh.get_faces():
		near = minf(near,vertex.distance_to(w.pen_tip))
	check(near<.0005,"Blender pen mesh no longer matches its nib anchor")
	var max_gap: float = 0.
	var count: int = 0
	var movements: int = 0
	var previous: Vector3 = w.joint(19)
	var peak_step: float = 0.
	var dt: float = 1./60.
	var last_left: Vector3 = w.joint(12)
	var last_pen: Vector3
	var last_barrel: Quaternion
	var barrel_step: float = 0.
	var peak_left: float = 0.
	var peak_pen: float = 0.
	var peak_angle: float = 0.
	var prior_basis: Basis = routine.pose.basis
	var obstruct: Vector3 = room.DESK_CENTER+Vector3(.532,0.,-.66)
	# Keep the player in front of the drawer through the planned pickup.
	for frame: int in 180:
		corner.advance(dt,obstruct,room.RADIUS)
		room.advance_writing(dt)
		measure_arms(w)
	check(routine.phase==routine.OPEN and corner.travel[0]<1. and not w.book.visible,"Hand ignored drawer obstruction")
	previous = w.joint(19)
	last_left = w.joint(12)
	prior_basis = routine.pose.basis
	for frame: int in 3600:
		corner.advance(dt,room.START,room.RADIUS)
		room.advance_writing(dt)
		measure_arms(w)
		var phase: float = routine.phase
		peak_left = maxf(peak_left,last_left.distance_to(w.joint(12)))
		last_left = w.joint(12)
		var angle: float = prior_basis.get_rotation_quaternion().angle_to(routine.pose.basis.get_rotation_quaternion())
		peak_angle = maxf(peak_angle,angle)
		prior_basis = routine.pose.basis
		if int(routine.source_book.visible)+int(routine.closed.visible)+int(book.visible)!=1 or routine.source_pen.visible==w.pen.visible:
			check(false,"Duplicated or lost stationery")
			break
		if phase>routine.OPEN and corner.travel[0]<1.:
			check(false,"Drawer moved while in use")
			break
		if phase>routine.PINCH and last_pen!=Vector3.ZERO:
			peak_pen = maxf(peak_pen,w.pen.position.distance_to(last_pen))
			barrel_step = maxf(barrel_step,rad_to_deg(last_barrel.angle_to(w.pen.basis.get_rotation_quaternion())))
		last_barrel = w.pen.basis.get_rotation_quaternion()
		last_pen = w.pen.position if w.pen.visible else Vector3.ZERO
		if routine.finished:
			break
		var wrist: Vector3 = w.joint(19)
		peak_step = maxf(peak_step,wrist.distance_to(previous))
		previous = wrist
		if phase<routine.READY:
			continue
		var point: Vector3 = w.pen.transform*w.pen_tip
		max_gap = maxf(max_gap,point.distance_to(book.nib()))
		if letter.lift==0.:
			count += 1
		else:
			movements += 1
		if point.x<0. or point.x>book.W or absf(point.z)>book.H*.5 or not point.is_finite():
			check(false,"Nib left the page")
			break
	print("ARM degrees, bend ",peak_bend," side ",peak_side," roll ",peak_twist," largest step ",peak_step_angle," ",worst_joint)
	check(peak_bend<40. and peak_side<26. and peak_twist<86.,"Wrist or forearm exceeded diary pose limits")
	check(peak_step_angle<9.,"Sudden rotation of "+worst_joint)
	check(barrel_step<6.,"Pen spun in hand at handoff")
	check(max_gap<.0005 and w.contact_error<.0005,"Pen lost wrist or page contact")
	print("DRAWER max wrist steps ",peak_left," / ",peak_step," pen ",peak_pen," palm angle ",rad_to_deg(peak_angle)," reach error ",w.reach_error)
	check(peak_step<.025 and peak_left<.028 and peak_pen<.023 and peak_angle<.35,"Wrist or prop jumped during pickup")
	check(w.reach_error<.001,"Arm missed a handling target")
	check(routine.finished and corner.travel[0]==0. and not corner.targets[0],"Drawer did not close")
	check(routine.source_book.visible and routine.source_pen.visible and not book.visible and not w.pen.visible,"Stationery did not return")
	check(count>500 and movements>100 and letter.strokes.size()>=50,"Missing ink or lifts")
	check(letter.index==letter.times.size() and letter.lift>.01,"Signature did not finish")
	check(w.actor.deformation.recoveries==0,"Invalid arm pose")
	print("WRITING strokes ",letter.strokes.size()," contact frames ",count," lifts/air frames ",movements,
		" max nib gap mm ",max_gap*1000.," max wrist step mm ",peak_step*1000.)
	room.command("hand_view")
	check(room.close_up and not room.eye.is_position_behind(routine.source_pen.global_position),"Hand view missed the drawer")
	room.command("my_diary")
	check(room.diary.visible and room.mode=="diary","My diary did not open")
	room.diary.dismiss()
	check(room.mode=="writing" and room.close_up and w.visible,"Closing the diary lost the camera")
	room.command("replay")
	w.advance(dt)
	check(letter.point==initial_point and letter.strokes.is_empty() and previous.distance_to(w.joint(19))<.003,"Replay jumped or retained ink")
	for frame: int in 890:
		corner.advance(dt,room.START,room.RADIUS)
		room.advance_writing(dt)
	check(not letter.strokes.is_empty() and w.pen.visible and book.visible,"Second pickup did not reach the page")
	room.command("walk")
	check(w.visible and room.mode=="walk","Walk lost LIYA")
	room.command("desk")
	check(w.visible and room.mode=="writing","Desk cut off the return")
	for frame: int in 840:
		if not w.visible:
			break
		corner.advance(dt,room.START,room.RADIUS)
		room.advance_writing(dt)
	check(room.mode=="desk" and corner.travel[0]==0. and not w.visible and pc.keyboard.position.is_equal_approx(board) and pc.keys[0].position.is_equal_approx(key),"Desk did not return")
	check(pc.target==mouse and pc.keyboard_hit.position.is_equal_approx(keyboard_box),"Mouse or picking volume did not return")
	check(corner.stationery.get_node("Diary").visible and corner.stationery.get_node("Pen").visible,"Missing drawer items")
	check(corner.chair.position==chair and corner.chair.angle==swivel,"Chair pose lost")
	room.command("writing")
	w.advance(.035)
	room.command("chair")
	for frame: int in 6:
		if w.visible:
			room.advance_writing(dt)
	check(not w.visible and room.writer==w and corner.chair.visible,"Rig duplicated or chair unavailable")
	print("WRITING pen, replay, walk and restored furniture | passed ",not failed)
	quit(int(failed))
