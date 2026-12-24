extends SceneTree
## Steer the room capsule on actual physics frames, including lens changes.
const Room = preload("res://bedroom.gd")
const Lens = Room.WalkCamera
const STEP: float = 1./60.
var room: Room
var failed: bool = false
var film: bool = "--movie" in OS.get_cmdline_user_args()
var last: Vector3
var width: float = INF
var peak: float = 0.
var previous: Array[Vector3] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok and not failed:
		push_error(note)
		failed = true

func walk(ticks: int, input: Vector2, strafe: bool = false) -> void:
	for i: int in ticks:
		await physics_frame
		if room.wardrobe.roam.active:
			room.walk_input(input,strafe,STEP)
		pose()

func pose() -> void:
	var w: Room.Wardrobe = room.wardrobe
	room.advance_pocket(STEP)
	w.advance(STEP)
	room.sofa.advance(STEP)
	room.sitter.shade_feet()
	room.update_view()
	var lens: Lens = room.lens
	check(room.eye.global_transform.is_finite(),"Non-finite camera")
	check(last.distance_to(w.position)<.055,"Root jumped from %s to %s"%[last,w.position])
	last = w.position
	var left: Vector3 = lens.joint(w.actor,8)
	var right: Vector3 = lens.joint(w.actor,15)
	var span: float = (right-left).dot(w.global_basis.x)
	width = minf(width,span)
	var points: Array[Vector3] = [left,right,lens.joint(w.actor,5),lens.joint(w.actor,14),lens.joint(w.actor,7)]
	if not previous.is_empty():
		for j: int in points.size():
			peak = maxf(peak,points[j].distance_to(previous[j]))
	previous = points

func camera(index: int) -> void:
	room.controls.views.item_selected.emit(index)
	check(room.lens.mode==index,"Camera did not switch")
	check((not room.lens.hidden.is_empty())==(index==Lens.View.EYES),"First person visibility")
	print("Lens ",index," at ",room.wardrobe.position," gap ",room.lens.gap)

func key(code: Key) -> void:
	var press: InputEventKey = InputEventKey.new()
	press.keycode = code
	room.shortcut(press)

func extra_checks() -> void:
	var w: Room.Wardrobe = room.wardrobe
	room.pocket_open = false
	room.advance_pocket(2.)
	room.command("liya_walk")
	last = w.position
	previous.clear()
	key(KEY_0)
	key(KEY_V)
	check(room.lens.mode==Lens.View.FOLLOW,"Camera cycle")
	room.controls.sliders["roam_speed"].value = 1.8
	check(is_equal_approx(w.lounge.walk_speed,1.8),"Speed change")
	room.command("guide_sofa")
	await walk(35,Vector2.ZERO)
	await walk(5,Vector2.RIGHT)
	check(not w.roam.to_sofa,"Manual steering did not interrupt guidance")
	key(KEY_SPACE)
	await walk(140,Vector2.ZERO)
	check(not w.jump.active() and not w.jump.pending,"Jump stuck")
	room.command("guide_sofa")
	for tick: int in 1250:
		if w.lounge.active or not w.roam.to_sofa:
			break
		await walk(1,Vector2.ZERO)
	check(w.lounge.active,"Guidance from the dressing room failed at "+str(w.position))
	if w.lounge.active:
		for i: int in Lens.NAMES.size():
			camera(i)
			await walk(19,Vector2.ZERO)
		key(KEY_2)
	room.command("wardrobe")
	for tick: int in 1200:
		await physics_frame
		room._physics_process(STEP)
		check(last.distance_to(w.position)<.055,"Wardrobe return skipped walking")
		last = w.position
		if room.mode=="wardrobe":
			break
	check(room.mode=="wardrobe" and last.distance_to(w.CENTER)<.01,"Did not get back to the mirror")
	check(room.lens.hidden.is_empty() and not room.controls.view_panel.visible,"Wardrobe camera reset")
	room.command("sofa")
	room.command("sofa_liya")
	last = w.position
	previous.clear()
	for i: int in Lens.NAMES.size():
		camera(i)
		await walk(15,Vector2.ZERO)
	check(w.lounge.approach>0.,"Camera selection restarted or skipped approach")
	var before: Vector3 = w.position
	room.command("liya_walk")
	check(w.roam.active and before.distance_to(w.position)<.01,"Mid-walk takeover moved the actor")
	await walk(15,Vector2.ZERO)
	room.command("walk")

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.set_clock_hour(15.5)
	await physics_frame
	room.command("wardrobe")
	room.wardrobe.wear("Sundress")
	room.command("liya_walk")
	var w: Room.Wardrobe = room.wardrobe
	var initial: Vector3 = w.position
	last = initial
	check(w.roam.active and room.controls.view_panel.visible,"Direct control did not start")
	camera(Lens.View.FOLLOW)
	await walk(85,Vector2.UP)
	# LIYA now stops to slide the door. Count movement time separately.
	for tick: int in 260:
		if not w.pull.active:
			break
		await walk(1,Vector2.UP)
	check(room.pocket_progress==1. and not w.pull.active,"Door pull did not finish")
	camera(Lens.View.EYES)
	await walk(77,Vector2.UP)
	check(w.position.x<2.24,"Missed doorway "+str(w.position))
	camera(Lens.View.FRONT)
	await walk(27,Vector2(-.72,-.71))
	await walk(32,Vector2.UP)
	camera(Lens.View.SIDE)
	await walk(52,Vector2.ZERO)
	await walk(44,Vector2.DOWN)
	camera(Lens.View.HIGH)
	await walk(49,Vector2.LEFT,true)
	await walk(46,Vector2.ZERO)
	camera(Lens.View.ORBIT)
	room.lens.pan.x = 1.85
	await walk(49,Vector2.RIGHT)
	await walk(32,Vector2.ZERO)
	camera(Lens.View.FACE)
	await walk(48,Vector2.ZERO)
	camera(Lens.View.HANDS)
	await walk(47,Vector2.ZERO)
	camera(Lens.View.FEET)
	await walk(56,Vector2.UP)
	await walk(40,Vector2.ZERO)
	camera(Lens.View.AUTO)
	print("Stopped ",w.position," width ",width," peak ",peak)
	room.command("guide_sofa")
	var count: int = 0
	while w.roam.active and count<940:
		await walk(1,Vector2.ZERO)
		count += 1
		if count%120==0:
			print("Guiding ",count," at ",w.position," path ",w.roam.path," angle ",w.yaw)
		if w.roam.active and not w.roam.to_sofa:
			break
	print("Reached ",w.position," after ",count," width ",width," peak ",peak)
	check(width>.105 and peak<.115,"Foot crossing or abrupt joint movement")
	check(w.lounge.active and not w.roam.active,"Did not reach the sofa")
	if w.lounge.active:
		await walk(158,Vector2.ZERO)
		check(w.lounge.time==Room.Wardrobe.Lounge.SETTLED and w.choice=="Sundress","Seat transition failed")
		camera(Lens.View.EYES)
		await walk(45,Vector2.ZERO)
		camera(Lens.View.FRONT)
		room.command("liya_walk")
		for i: int in 170:
			await physics_frame
			room._physics_process(STEP)
		check(w.roam.active and w.position.distance_to(last)<.05,"Walk resumed at wrong point")
		await walk(43,Vector2.UP)
	camera(Lens.View.EYES)
	room.command("walk")
	check(room.mode=="walk" and room.lens.hidden.is_empty(),"Did not restore room viewer")
	room.command("wardrobe")
	check(w.active and w.choice=="Sundress" and w.position.distance_to(initial)<.001,"Wardrobe restore failed")
	if not film:
		await extra_checks()
	print("ROOM WALK passed ",not failed)
	quit(int(failed))
