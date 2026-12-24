extends "res://check_sofa_liya.gd"
const Rest = Lounge.Rest
const SLOTS: Array[int] = [0,5,6,7,8,10,11,12,13,14,15,17,18,19]
var capture: bool = "--capture" in OS.get_cmdline_user_args()
var nap: Rest
var action: Lounge
var before: Dictionary[int,Transform3D] = {}
var peak: float = 0.
var angle: float = 0.
var worst: String
var wrist: float = 0.
var minimum: float = 2.
var shoulder: float = 2.
var hand_low: float = 2.
var guide: bool = "--from-rack" in OS.get_cmdline_user_args()
var grasps: Vector2i = Vector2i.ZERO
var gap: float = 0.
var limb_gap: float = INF
var nearest: String = ""

# Check the final skeleton after both the blanket reach and wrist limits.
# Taper each leg segment from the hip to the toes in bed-local metres.
const LEG_RADII: Array[Vector2] = [Vector2(.095,.064),Vector2(.062,.038),Vector2(.042,.038)]

func clearance(a: Vector3, b: Vector3, radius: float, part: String) -> void:
	for hip: int in [6,13]:
		var start: Vector3 = nap.point(hip)
		for j: int in 3:
			var end: Vector3 = nap.point(hip+j+1)
			var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a,b,start,end)
			var progress: float = start.distance_to(pair[1])/start.distance_to(end)
			var leg_radius: float = lerpf(LEG_RADII[j].x,LEG_RADII[j].y,progress)
			var separation: float = pair[0].distance_to(pair[1])-radius-leg_radius
			if separation<limb_gap:
				limb_gap = separation
				nearest = "%s / leg joint %d, seat %.2f, bed %.2f, pull %.2f"%[part,hip+j,action.time,nap.clock,nap.pull.clock]
			start = end

func check_transfer() -> void:
	for i: int in 2:
		var wrist_slot: int = 12+i*7
		var palm: Vector3 = nap.point(wrist_slot)
		var elbow: Vector3 = nap.point(wrist_slot-1)
		clearance(nap.point(wrist_slot-2),elbow,.05,"upper arm")
		clearance(elbow,palm,.047,"sleeve")
		for d: int in 5:
			var start: Vector3 = palm
			var digit: Transform3D
			for j: int in 3:
				var bone: int = room.wardrobe.actor.fingers.bones[15*i+3*d+j]
				digit = nap.frame*nap.rig.get_bone_global_pose(bone)
				clearance(start,digit.origin,.017 if j==0 else .012,nap.rig.get_bone_name(bone))
				start = digit.origin
			clearance(start,digit*Vector3(-.019 if i==0 else .019,0.,0.),.010,"fingertip")
	if limb_gap<0. and not failed:
		verify(false,"Limb overlap %.1f mm at %s"%[-limb_gap*1000.,nearest])

func tick() -> void:
	var dt: float = 1./60.
	room.advance_pocket(dt)
	room.wardrobe.advance(dt)
	if action.reading.worn.is_empty():
		room.sitter.shade_feet()
	room.bed.settle(dt,false)
	room.update_view()
	if action.time>0. and (nap.clock<Rest.END or nap.pull.active):
		check_transfer()
	for i: int in 2:
		if nap.pull.pinch[i]>.995:
			grasps[i] += 1
			gap = maxf(gap,nap.pull.pads[i].distance_to(nap.pull.goals[i]))
	for id: int in SLOTS:
		var joint: Transform3D = nap.frame*nap.rig.get_bone_global_pose(nap.motion.bones[id])
		if before.has(id):
			peak = maxf(peak,joint.origin.distance_to(before[id].origin))
			if nap.clock>0.:
				var diff: Basis = before[id].basis.orthonormalized().transposed()*joint.basis.orthonormalized()
				var step_angle: float = diff.get_rotation_quaternion().get_angle()
				step_angle = minf(step_angle,TAU-step_angle)
				if step_angle>angle:
					angle = step_angle
					worst = str(id," at ",nap.clock," roll ",nap.roll)
		before[id] = joint
	if nap.clock>=Rest.END:
		for i: int in 2:
			var k: int = 6+7*i
			minimum = minf(minimum,minf(nap.point(k+1).y,nap.point(k+2).y))
			shoulder = minf(shoulder,nap.point(k+4).y)
			hand_low = minf(hand_low,minf(nap.point(k+5).y,nap.point(k+6).y))
			var s: float = -1. if i==0 else 1.
			wrist = maxf(wrist,nap.point(k+5).direction_to(nap.point(k+6)).angle_to(before[k+6].basis.x*s))

func snap(id: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/nap-"+id+".png")

func report(id: String) -> void:
	verify(angle<.17 and peak<.094,"Pose discontinuity in "+id)
	verify(minimum>.549 and hand_low>.545 and shoulder>.545,"Mattress penetration in "+id)
	verify(wrist<.76,"Wrist overflexed in "+id)
	print("Pose ",id," peak cm ",snappedf(peak*100.,.01)," turn ",snappedf(rad_to_deg(angle),.01)," bone ",worst," leg min ",minimum," shoulder ",shoulder," hand ",hand_low," wrist ",rad_to_deg(wrist))
	peak = 0.
	angle = 0.
	wrist = 0.
	minimum = 2.
	shoulder = 2.
	hand_low = 2.

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	room.set_clock_hour(16.)
	room.wardrobe.wear("Original")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--outfit="):
			room.wardrobe.wear(arg.trim_prefix("--outfit="))
	if guide:
		room.show_furniture("wardrobe")
	room.command("bed")
	if room.mode!="bed":
		push_error("Bed mode unavailable")
		quit(1)
		return
	action = room.wardrobe.lounge
	nap = action.sleep
	room.command("sleep")
	room.controls.hide()
	var target: int = 0
	var moments: Array[float] = [.01,.39,.85,1.33,1.8,2.25,2.82,3.53,4.35]
	for frame: int in 1440:
		tick()
		verify(not nap.pull.active and nap.pull.current==1.,"Unrequested blanket pull on entry")
		if action.approach>0. and frame%60==0:
			await snap("walk"+str(frame))
		if target<moments.size() and nap.clock>=moments[target]:
			await snap("in"+str(target))
			target += 1
		if nap.clock==Rest.END and nap.closure>=.999 and not nap.pull.active:
			break
	verify(nap.clock==Rest.END and nap.closure>.99,"Sleep entry failed")
	if failed:
		quit(1)
		return
	report("entry")
	verify(grasps==Vector2i.ZERO and nap.layer.warmth==1. and action.reading.worn.size()==2,"Did not slide into bed with the cover in place")
	for key: String in ["back","left","curl","front","right","stretch"]:
		room.command("rest_"+key)
		if key=="back":
			room.adjust("cover",.76)
		for frame: int in 318:
			tick()
			if frame==50:
				await snap(key+"-roll")
		verify(absf(nap.rolling)<.02 and nap.closure>.99,"Sleep changed "+key)
		var head: Vector3 = nap.point(5)
		verify(absf(head.x)<.19 and head.z<-.535 and head.z>-.81 and head.y>.63 and head.y<.82,"Missed pillow "+key)
		report(key)
		room.controls.visible = key=="left"
		await snap(key)
		room.controls.hide()
		if key=="left":
			room.adjust("cover",0.)
			for frame: int in 560:
				tick()
			verify(nap.layer.warmth==0. and nap.closure>.99 and not nap.pull.active,"Blanket did not settle")
			verify(grasps.x>60 and grasps.y>60,"Missed a manual quilt grip")
			print("Duvet grip reach error mm ",gap*1000.)
			verify(gap<.064,"Cuff outside the hand reach envelope")
			await snap(key+"-open")
		room.angle_view = Vector2(1.52,1.33)
		room.update_view()
		await snap(key+"-high")
		room.angle_view = Vector2(1.17,.49)
	room.command("sleep")
	for frame: int in 59:
		tick()
	verify(nap.closure==0. and nap.clock==Rest.END,"Wake should leave LIYA lying down")
	room.command("get_up")
	for frame: int in 735:
		tick()
	verify(nap.clock==0. and action.time==0. and action.reading.worn.is_empty(),"Did not return to standing")
	report("stood")
	print("Minimum bed transfer clearance mm ",limb_gap*1000.," ",nearest)
	await snap("standing")
	room.command("blanket")
	verify(not nap.bed and not room.bed.surfaces["Pillow"][0].get_shader_parameter("in_use"),"Residual pillow load")
	print("BED REST passed ",not failed)
	quit(1 if failed else 0)
