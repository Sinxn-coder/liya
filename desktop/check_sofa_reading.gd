extends "res://check_sofa_liya.gd"
## Record the actual fixed-step animation, including both directions.
const Reading = Lounge.Reading
const TRACK: Array[int] = [0,5,6,7,8,9,11,12,13,14,15,16,18,19]
var movie: bool = "--movie" in OS.get_cmdline_user_args()
var joint_angles: Dictionary[int,Quaternion] = {}
var previous: Dictionary[int,Vector3] = {}
var turn_sum: Dictionary[int,float] = {}
var peak: float
var spin: float
var leg_bend: Vector2 = Vector2(PI,0.)
var wrist_rate: float
var hand_flex: float
var arms: Dictionary[int,Quaternion] = {}
var arm_rate: float
var pad_height: Vector2 = Vector2(INF,-INF)
var heel_spacing: float = INF
var clearance: float = INF
var hand_error: float
var width: float = INF

# Inspect the hip frame after both rig and skeletal rotations. Local
# leg angles alone cannot detect a whole-body spin or a twisted waist.
var last_pelvis: Quaternion
var hip_samples: int = 0
var hip_arc: float = 0.
var hip_step: float = 0.
var hip_twist: float = 0.
var peak_side: float = 0.
var worst_support: float = 0.
var face_clearance: float = INF

func check_dresses() -> void:
	var w: Room.Wardrobe = room.wardrobe
	var r: Reading = w.lounge.reading
	for key: String in Room.Wardrobe.Gown.CUTS:
		w.wear(key)
		w.lounge.skirt = true
		room.command("read_sofa")
		for tick: int in 600:
			if tick==300:
				room.command("read_sofa")
			step()
			if r.clock>0.:
				var bound: float = w.actor.body_skin.get_shader_parameter("skirt_cover")
				verify(bound>Room.Wardrobe.Gown.CUTS[key].x and bound<.79,"Coverage for "+key)
				verify(w.garment.visible and w.choice==key,"Changed pattern "+key)
				verify(w.shorts_mesh.get_surface_override_material(w.shorts_surface)==w.hidden_shorts,"Original showing "+key)
				if tick in [84,124,154,213,290,432] and "--review-dresses" in OS.get_cmdline_user_args():
					room.angle_view = Vector2(2.39 if tick!=432 else 2.86,.25)
					room.update_view()
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://../.local/reading_%s_%d.png"%[key,tick])
		verify(r.clock==0. and w.actor.body_skin.get_shader_parameter("skirt_cover")==0.,"Stale cover "+key)
		print("SOFA READ fit ",key," ",not failed)
		if failed:
			return

func measure_hips(r: Reading) -> void:
	var pelvis: Basis = (r.frame.basis*r.rig.get_bone_global_pose(r.motion.bones[0]).basis).orthonormalized()
	var ribs: Basis = (r.frame.basis*r.rig.get_bone_global_pose(r.motion.bones[3]).basis).orthonormalized()
	var turn: Quaternion = pelvis.get_rotation_quaternion()
	if hip_samples>0:
		var rotation: Quaternion = last_pelvis.inverse()*turn
		var angle: float = 2.*atan2(Vector3(rotation.x,rotation.y,rotation.z).length(),absf(rotation.w))
		hip_step = maxf(hip_step,angle)
		hip_arc += angle
	hip_samples += 1
	last_pelvis = turn
	hip_twist = maxf(hip_twist,pelvis.x.angle_to(ribs.x))
	peak_side = maxf(peak_side,-pelvis.x.y)
	if -pelvis.x.y>.8:
		worst_support = maxf(worst_support,absf(r.point(13).y-.505))
	var face: Vector3 = r.book.transform.affine_inverse()*r.point(5)
	var nearest: Vector3 = face.clamp(Vector3(-.142,.755,-.094),Vector3(.142,.766,.094))
	face_clearance = minf(face_clearance,face.distance_to(nearest))

func check_pelvis() -> void:
	print("SOFA READ hip arc ",rad_to_deg(hip_arc)," step ",rad_to_deg(hip_step)," pelvis to ribs ",rad_to_deg(hip_twist)," book clearance ",face_clearance)
	verify(peak_side>.90 and worst_support<.04,"Lost side support during roll")
	verify(hip_arc<PI*1.03 and hip_step<deg_to_rad(2.25),"Excess pelvic rotation")
	verify(hip_twist<deg_to_rad(36.),"Shoulders twisted away from hips")
	verify(face_clearance>.135,"Head dipped into the book")
	hip_samples = 0
	hip_arc = 0.
	hip_step = 0.
	hip_twist = 0.
	peak_side = 0.
	worst_support = 0.
	face_clearance = INF

func measure(r: Reading) -> void:
	measure_hips(r)
	for slot: int in [10,11,12,17,18,19]:
		var id: int = r.motion.bones[slot]
		var axes: Basis = (r.frame.basis*r.rig.get_bone_global_pose(id).basis).orthonormalized()
		var q: Quaternion = axes.get_rotation_quaternion()
		if arms.has(slot):
			var delta: float = arms[slot].angle_to(q)
			arm_rate = maxf(arm_rate,delta)
			if delta>.15:
				print("Arm turn ",slot," t ",r.clock," ",rad_to_deg(delta))
		arms[slot] = q
	if r.clock>=1.04 and r.clock<=3.6:
		# The right palm bears weight throughout the turn. Measure the
		# pads independently so a good wrist target cannot hide a bad curl.
		for digit: int in 4:
			var finger: int = room.wardrobe.actor.fingers.bones[17+3*digit]
			var pad: Vector3 = r.frame*(r.rig.get_bone_global_pose(finger)*Vector3(.016,-.004,0.))
			pad_height.x = minf(pad_height.x,pad.y)
			pad_height.y = maxf(pad_height.y,pad.y)
		verify(r.point(12).y>.52,"Free palm hit seat before elbow support")
		verify(r.point(19).y<.54,"Weight-bearing wrist came off the seat")
	for slot: int in TRACK:
		var p: Vector3 = r.point(slot)
		verify(p.is_finite(),"Invalid reading joint")
		if previous.has(slot) and p.distance_to(previous[slot])>.045:
			print("STEP ",slot," ",r.clock," ",p.distance_to(previous[slot]))
		if previous.has(slot):
			peak = maxf(peak,p.distance_to(previous[slot]))
		previous[slot] = p
		if slot in [12,19]:
			var turn: Quaternion = r.rig.get_bone_pose_rotation(r.motion.bones[slot])
			if joint_angles.has(slot):
				wrist_rate = maxf(wrist_rate,joint_angles[slot].angle_to(turn))
			joint_angles[slot] = turn
			if r.clock==Reading.END:
				hand_flex = maxf(hand_flex,turn.get_angle() if turn.w>0. else TAU-turn.get_angle())
		if slot not in [6,7,8,13,14,15]:
			continue
		var q: Quaternion = r.rig.get_bone_pose_rotation(r.motion.bones[slot])
		if joint_angles.has(slot):
			var angle: float = joint_angles[slot].angle_to(q)
			turn_sum[slot] = turn_sum.get(slot,0.)+angle
			spin = maxf(spin,angle)
		joint_angles[slot] = q
		if slot in [7,14]:
			var bend: float = (p-r.point(slot-1)).angle_to(r.point(slot+1)-p)
			leg_bend.x = minf(leg_bend.x,bend)
			leg_bend.y = maxf(leg_bend.y,bend)
			# Check the whole calf, including the mid-turn crossing of the edge.
			for j: int in 11:
				var sample: Vector3 = p.lerp(r.point(slot+1),j*.1)
				if sample.z<.442:
					clearance = minf(clearance,sample.y)
	heel_spacing = minf(heel_spacing,r.point(8).distance_to(r.point(15)))
	width = minf(width,r.point(7).distance_to(r.point(14)))
	if r.clock==Reading.END:
		hand_error = maxf(hand_error,r.reach_gap.length())
		for i: int in 2:
			var elbow: Vector3 = r.point(11+7*i)
			verify(elbow.y>.419 and elbow.y<.484 and elbow.z>-.018 and elbow.z<.39,"Elbow off cushion")
			verify(r.point(8+7*i).y>.85 and r.point(7+7*i).y<.53,"Feet or knees unsupported")
			verify(not r.worn[i].visible and r.slippers[i].visible,"Slipper followed the leg")

func check_turn() -> void:
	check_pelvis()
	for slot: int in turn_sum:
		verify(turn_sum[slot]<3.65,"Excess rotation at leg joint %d"%slot)
	turn_sum.clear()

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	room.set_clock_hour(15.5)
	var w: Room.Wardrobe = room.wardrobe
	var outfit: String = "Original"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--outfit="):
			outfit = arg.trim_prefix("--outfit=")
	w.wear(outfit)
	room.command("sofa")
	room.command("read_sofa")
	var a: Lounge = w.lounge
	var r: Reading = a.reading
	if not a.active:
		push_error("Reading requires LIYA's reviewed rig")
		quit(1)
		return
	room.controls.hide()
	for tick: int in 520:
		step()
		if r.clock>0.:
			break
	verify(r.clock>0. and room.controls.buttons["read_sofa"].text=="Sit up","Did not start reading")
	var times: int = 0
	for tick: int in 685:
		step()
		measure(r)
		if r.clock==Reading.END:
			times += 1
			if times>178:
				room.angle_view.y = lerpf(.205,.46,smoothstep(178.,330.,times))
			if times>255:
				room.angle_view.x = lerpf(2.39,1.99,smoothstep(255.,387.,times))
		if movie:
			await physics_frame
		if failed:
			break
	verify(times>360 and r.look<.1 and r.book.visible,"Did not settle and glance down")
	check_turn()
	room.command("read_sofa")
	for tick: int in 320:
		step()
		if r.clock>0.:
			measure(r)
		room.angle_view = room.angle_view.lerp(Vector2(2.39,.205),.032)
		if movie:
			await physics_frame
	check_turn()
	verify(r.clock==0. and a.time==Lounge.SETTLED and not r.book.visible,"Sit up failed")
	verify(r.worn.is_empty() and w.actor.shoes.worn[0].visible and w.actor.shoes.worn[1].visible,"Shoes hidden after sit up")
	verify(is_equal_approx(room.eye.fov,48.),"Camera did not return to seated framing")
	print("SOFA READ arm step ",rad_to_deg(arm_rate)," wrist step ",rad_to_deg(wrist_rate)," wrist bend ",rad_to_deg(hand_flex))
	print("SOFA READ ",outfit," peak mm ",peak*1000.," leg step degrees ",rad_to_deg(spin)," knee degrees ",leg_bend*180./PI)
	print("SOFA READ minimum leg height ",clearance," heel spacing ",heel_spacing," knee separation ",width," hand error mm ",hand_error*1000.)
	verify(peak<.05 and spin<.095,"Joint discontinuity")
	verify(leg_bend.x>1. and leg_bend.y<2.35 and width>.117 and heel_spacing>.115,"Knee bend or spacing out of range")
	verify(clearance>.482,"Shin entered seat")
	print("SOFA READ brace pad height ",pad_height)
	verify(pad_height.x>.436 and pad_height.y<.467,"Bracing fingers missed the cushion")
	verify(arm_rate<.135 and wrist_rate<.12 and hand_flex<.66,"Abrupt wrist or overextended contact")
	verify(hand_error<.004,"Lost cheek or book contact")
	if "--all-dresses" in OS.get_cmdline_user_args():
		await check_dresses()
	# Interrupt a second turn, then leave the seat normally.
	room.command("read_sofa")
	for tick: int in 131:
		step()
	verify(r.clock>2. and r.wanted,"Second reading did not start")
	var midway: float = r.clock
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	room.shortcut(space)
	step()
	verify(r.clock>=midway and r.rate<1.,"Pelvis changed direction instantly")
	for tick: int in 312:
		step()
	verify(a.time==0. and r.clock==0. and r.worn.is_empty() and not r.book.visible,"Stand during roll failed")
	verify(w.actor.rig.rotation.length()<.001 and room.sofa.weight==0.,"Pose left on actor or seat")
	print("SOFA READ passed ",not failed)
	quit(int(failed))
