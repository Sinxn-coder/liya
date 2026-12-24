extends SceneTree
## Integration checks on the reviewed Free3 rig, with actual chair geometry.
const Room = preload("res://bedroom.gd")
var room: Room
var seat: Room.Sitter
var chair: Room.RollingChair
var failed: bool = false
var tick: int = 0
var lowest: float = INF
var closest: float = INF
var max_step: float = 0.
var max_bend: float = 0.
var worst: String
var previous: Dictionary[int,Quaternion] = {}
var peak_contact: float = 0.
var tip_gap: float = INF
var max_gap: float = 0.
var depth: PackedFloat32Array = PackedFloat32Array()
var sleeve_gap: float = INF
var closest_arm: String = ""
const BackSample = preload("res://hair_contact.gd")
var back_sample: BackSample

# Sample the real back, including the wings and piping, in the hinge frame.
# For each square centimetre keep the surface facing the occupant.
func sample_back() -> void:
	var back: MeshInstance3D = chair.back.get_child(0) as MeshInstance3D
	depth.resize(64*100)
	depth.fill(-INF)
	for surface: int in back.mesh.get_surface_count():
		var vertices: PackedVector3Array = back.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in vertices:
			var local: Vector3 = back.transform*point
			var index: int = roundi(absf(local.x)*100.)+64*roundi(local.y*100.+10.)
			depth[index] = maxf(depth[index],local.z)
	check(depth.has(-INF) and depth.count(-INF)<5600,"Could not sample backrest mesh")

func measure_sleeve(slot: int) -> void:
	var local: Transform3D = chair.back.global_transform.affine_inverse()*seat.global_transform
	var shoulder: Vector3 = local*seat.joint(slot-2)
	var elbow: Vector3 = local*seat.joint(slot-1)
	var wrist: Vector3 = local*seat.joint(slot)
	# Sweep a 65 mm radius along both segments, including the elbow.
	for j: int in range(1,12):
		var center: Vector3 = shoulder.lerp(elbow,j/6.) if j<6 else elbow.lerp(wrist,(j-6)/6.)
		var x: float = absf(center.x)*100.
		var y: float = center.y*100.+10.
		for row: int in range(maxi(0,roundi(y)-6),mini(100,roundi(y)+7)):
			for col: int in range(maxi(0,roundi(x)-6),mini(64,roundi(x)+7)):
				var dist: float = (x-col)*(x-col)+(y-row)*(y-row)
				if dist>42.25:
					continue
				var gap: float = center.z-depth[row*64+col]-.01*sqrt(42.25-dist)
				if gap<sleeve_gap:
					sleeve_gap = gap
					closest_arm = "%s frame %d arm %d sample %d at %s"%[seat.pose,tick,slot,j,str(center)]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func measure() -> void:
	for slot: int in [7,8,10,11,12,14,15,17,18,19]:
		var rotation: Quaternion = seat.rig.get_bone_global_pose(seat.motion.bones[slot]).basis.orthonormalized().get_rotation_quaternion()
		check(rotation.is_finite(),"Invalid joint")
		if previous.has(slot):
			var step: float = rad_to_deg(rotation.angle_to(previous[slot]))
			if step>max_step:
				max_step = step
				worst = "%s frame %d joint %d"%[seat.pose,tick,slot]
		previous[slot] = rotation
		if slot==12 or slot==19:
			measure_sleeve(slot)
			var axis: Vector3 = (seat.joint(slot)-seat.joint(slot-1)).normalized()
			var sign_x: float = -1. if slot==12 else 1.
			var forward: Vector3 = Basis(rotation).x*sign_x
			max_bend = maxf(max_bend,rad_to_deg(axis.angle_to(forward)))
			var i: int = 0 if slot==12 else 1
			var pressing: bool = (chair.lift_reach if i==0 else chair.tilt_reach)==1. or chair.arm_reach==1.
			if pressing or (seat.left_pad if i==0 else seat.right_pad)==1.:
				for digit: int in 4:
					var tip: Vector3 = seat.fingertip(i,digit)
					# 16 mm rolled front edge. Fingers can wrap past the end,
					# but must stay clear of both the top and front faces.
					var top: float = maxf(0.,tip.y-.644-chair.arm_height)
					var front: float = maxf(0.,-tip.z-.184)
					var gap: float = Vector2(front,top).length()-.016
					if gap<minf(tip_gap-.001,.005):
						print("Tip low ",tick," ",slot," ",digit," ",tip," surface ",.66+chair.arm_height)
					tip_gap = minf(tip_gap,gap)
			if pressing:
				var key: Vector3 = seat.to_local(chair.paddles[i].global_position)
				var target: Vector3 = key+Vector3(0.,.018,-.006)
				var origin: Vector3 = seat.joint(slot)
				var contact: Vector3 = Geometry3D.get_closest_point_to_segment(target,origin+forward*.060,origin+forward*.157)
				var error: float = contact.distance_to(target)
				if error>peak_contact+.002:
					print("Paddle error at ",tick," ",slot," ",error," shoulder ",seat.joint(slot-2)," wrist ",seat.joint(slot)," key ",key)
				peak_contact = maxf(peak_contact,error)
	lowest = minf(lowest,minf(seat.joint(7).y,seat.joint(14).y))
	var points: PackedVector3Array = Geometry3D.get_closest_points_between_segments(seat.joint(7),seat.joint(8),seat.joint(14),seat.joint(15))
	closest = minf(closest,points[0].distance_to(points[1]))
	var a: float = seat.actor.legs.sole_gap(seat.motion.bones[8],0.)
	var b: float = seat.actor.legs.sole_gap(seat.motion.bones[15],0.)
	if seat.phase==1. and seat.travel==0.:
		max_gap = maxf(max_gap,minf(a,b))

func advance(count: int) -> void:
	for frame: int in count:
		tick += 1
		var dt: float = 1./60.
		chair.advance(dt)
		seat.advance(dt)
		measure()

func check_support() -> void:
	back_sample.update(seat.rig)
	var transform: Transform3D = chair.back.global_transform.affine_inverse()*seat.rig.global_transform
	var gaps: Array[int] = []
	for y: int in back_sample.H:
		var c: Color = back_sample.patch.get_pixel(4,y)
		var point: Vector3 = transform*Vector3(c.r,c.g,c.b)
		var col: int = roundi(absf(point.x)*100.)
		var row: int = roundi(point.y*100.+10.)
		var surface: float = -INF
		for r: int in range(maxi(0,row-1),mini(100,row+2)):
			for x: int in range(maxi(0,col-1),mini(64,col+2)):
				surface = maxf(surface,depth[r*64+x])
		gaps.append(roundi(1000.*(point.z-surface)) if is_finite(surface) else 999)
	# Allow slight compression of the quilted cushion. Samples run from
	# the lumbar region to the collar along the sweater's centreline.
	check(gaps.min()>=-5,"Torso inside back cushion")
	if chair.tilt>.95:
		check(gaps.min()<20 and gaps[9]<80,"Torso floating above backrest")

func check_clasp() -> void:
	check_support()
	room.chair_settings()
	if chair.tilt>.95:
		for offset: Vector3 in seat.actor.hem.chest.offset:
			check(offset.z>.002 and offset.length()<.0121,"Gravity response missing at full recline")
	check(seat.reclined and seat.left_pad==0. and seat.right_pad==0.,"Arms still pinned in recline")
	check(room.controls.buttons["hands"].disabled,"Reclined hand control still active")
	var distance: float = INF
	for d: int in 5:
		for e: int in 5:
			var a: Vector3 = seat.to_local(seat.rig.to_global(seat.rig.get_bone_global_pose(seat.actor.fingers.bones[d*3]).origin))
			var b: Vector3 = seat.to_local(seat.rig.to_global(seat.rig.get_bone_global_pose(seat.actor.fingers.bones[15+e*3]).origin))
			var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a,seat.fingertip(0,d),b,seat.fingertip(1,e))
			distance = minf(distance,pair[0].distance_to(pair[1]))
	print("Clasp ",chair.tilt," elbows ",seat.joint(11)," ",seat.joint(18)," digits mm ",distance*1000.)
	check(distance>.011,"Fingers overlapping")
	for slot: int in [12,19]:
		var wrist: Vector3 = seat.joint(slot)
		var palm: Basis = seat.rig.get_bone_global_pose(seat.motion.bones[slot]).basis.orthonormalized()
		var contact: Vector3 = seat.abdomen.affine_inverse()*(wrist+palm.x*(-.087 if slot==12 else .087))
		check(absf(contact.x)<.016 and absf(contact.y)<.02 and absf(contact.z)<.05,"Hands did not meet above waist")
		check(absf(seat.joint(slot-1).x)<.26,"Reclined elbow flared outward")

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	chair = room.corner.chair
	chair.position = Vector3(-.46,0.,-1.56)
	room.command("chair")
	room.command("occupant")
	seat = room.sitter
	if not seat:
		push_error("Missing reviewed Free3 rig")
		quit(1)
		return
	await physics_frame
	await process_frame
	await process_frame
	var panel: Rect2 = room.controls.pages["chair"].get_global_rect()
	print("Panel ",panel)
	check(panel.position.x>=0. and panel.end.x<=root.get_visible_rect().end.x,"Chair panel clipped")
	check(seat.actor.is_visible_in_tree() and seat.actor.get_parent()==seat,"Actor is missing")
	sample_back()
	back_sample = BackSample.new(seat.rig,seat.actor.avatar.find_child("Body",true,false) as MeshInstance3D)
	advance(80)
	check_support()
	# Both arms resting on the cushions with the back upright.
	room.command("hands")
	room.command("hands")
	advance(87)
	room.adjust("arms",1.)
	advance(95)
	room.adjust("arms",.52)
	advance(95)
	print("Upright sleeve gap mm ",sleeve_gap*1000.," ",closest_arm)
	room.command("hands")
	room.command("hands")
	advance(75)
	room.adjust("lift",1.)
	advance(20)
	check(chair.height==0. and chair.lift_reach>0.,"Lift moved before grasp")
	advance(85)
	check(is_equal_approx(chair.height,.06),"Gas lift failed")
	room.adjust("arms",1.)
	advance(20)
	check(is_zero_approx(chair.arm_height) and chair.arm_reach>0.,"Armrests moved before grasp")
	advance(80)
	check(is_equal_approx(chair.arm_height,.048),"Armrests failed")
	for key: String in seat.STYLES:
		room.command(key)
		advance(126)
		check(seat.pose==key and seat.phase==1.,"Pose failed "+key)
		if key=="upright":
			for hand: int in 4:
				room.command("hands")
				advance(60)
				if hand==0:
					check(absf(seat.joint(12).x)<.24,"Hand missed lap")
				elif hand==1:
					check(absf(seat.joint(12).x)>.30 and seat.joint(19).x>.30,"Hand missed armrest")
				elif hand==2:
					check(absf(seat.joint(12).x)<.24 and seat.joint(19).x>.30,"Split pose failed")
		if key=="relaxed":
			check_clasp()
			room.adjust("tilt",1.)
			advance(145)
			check(is_equal_approx(chair.tilt,chair.MAX_TILT) and seat.joint(5).z>.45,"Back support failed")
			check_clasp()
			room.adjust("arms",0.)
			advance(100)
			check_clasp()
		if key=="perch":
			room.adjust("lift",0.)
			advance(110)
		if key=="ankles":
			check(seat.joint(8).x>seat.joint(15).x and seat.joint(8).z>seat.joint(15).z,"Missing ankle cross")
			room.command("mirror")
			advance(125)
			check(seat.joint(8).x>seat.joint(15).x and seat.joint(8).z<seat.joint(15).z,"Missing mirror")
		if key=="side_sit":
			check(seat.joint(7).x<-.17 and seat.joint(15).x<.01,"Legs did not shift sideways")
		if key=="stretch":
			check(seat.joint(8).y-seat.joint(15).y>.05,"Extension did not lift foot")
		print(key," reach mm ",seat.reach_error*1000.," key gap ",peak_contact*1000.," sleeve mm ",sleeve_gap*1000.," at ",closest_arm)
	room.command("upright")
	advance(125)
	room.adjust("stance",1.)
	room.adjust("posture",1.)
	advance(90)
	check(seat.joint(5).z<-.14 and seat.joint(8).x<-.18,"Custom adjustments failed")
	room.adjust("posture",0.)
	room.adjust("stance",0.)
	chair.spin_input = .73
	chair.direction = Vector3.FORWARD*.32
	advance(45)
	chair.spin_input = 0.
	chair.direction = Vector3.ZERO
	advance(80)
	check(seat.global_position.distance_to(chair.seat.global_position)<.001,"Seat detached")
	# Rest both arms along the pads. Sweep the back while the arms are
	# high, then sit up and reach from a mirrored side pose.
	room.command("hands")
	room.command("hands")
	room.adjust("arms",1.)
	advance(100)
	room.adjust("tilt",1.)
	advance(160)
	check_clasp()
	room.adjust("tilt",.29)
	advance(130)
	check_clasp()
	room.adjust("tilt",0.)
	advance(105)
	room.chair_settings()
	check(not seat.reclined and not room.controls.buttons["hands"].disabled,"Hand settings stayed locked")
	check(seat.joint(12).x<-.30 and seat.joint(19).x>.30,"Did not restore armrest preference")
	room.command("side_sit")
	advance(115)
	room.command("mirror")
	advance(115)
	room.adjust("arms",0.)
	advance(105)
	print("SEATED frames ",tick," peak step ",max_step," at ",worst," wrist bend ",max_bend," key error mm ",peak_contact*1000.," knee y ",lowest," shin gap ",closest," foot gap ",max_gap)
	print("Sleeve gap mm ",sleeve_gap*1000.," ",closest_arm)
	check(sleeve_gap>0.,"Sleeve inside backrest "+closest_arm)
	check(max_bend<40. and max_step<12.,"Joint limit or sudden rotation at "+worst)
	print("Minimum fingertip clearance in mm ",tip_gap*1000.)
	check(tip_gap>.005,"Fingers through chair pad")
	check(peak_contact<.005,"Missed chair paddle")
	check(seat.reach_error<.008,"Pose target outside arm reach")
	check(lowest>.55 and closest>.08,"Leg clearance failed")
	check(max_gap<.02,"Both feet floating")
	room.command("ride")
	check(not seat.actor.is_visible_in_tree(),"Seat view entered head mesh")
	room.command("walk")
	check(seat.actor.is_visible_in_tree(),"Walk lost actor")
	room.command("chair")
	room.command("reset_chair")
	check(seat.style=="upright" and not seat.mirror,"Reset failed")
	room.command("occupant")
	check(not chair.occupied and not seat.actor.is_visible_in_tree(),"Empty chair failed")
	room.command("writing")
	check(room.writer.visible and seat.actor.get_parent()==room.writer and seat.actor.position.z>.47,"Diary rig not restored")
	room.command("chair")
	for j: int in 8:
		if room.writer.visible:
			room.advance_writing(1./60.)
	check(chair.occupied and seat.actor.get_parent()==seat and not room.writer.visible,"Chair rig not restored")
	print("SEATING passed ",not failed)
	quit(int(failed))
