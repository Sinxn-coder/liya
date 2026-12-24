extends "res://check_room_walk.gd"
## Operate the same leaf from each room and measure the posed finger
## against the moving mortise, independently of the animation clock.
const Pull = Room.Wardrobe.PocketPull
var previous_progress: float = 0.
var strikes: int = 0
var peak_error: float = 0.
var worst_step: float = 0.
var previous_pad: Vector3
var still: Vector3
var was_planted: bool = false
var deepest: float = 0.

func pose() -> void:
	super()
	var w: Room.Wardrobe = room.wardrobe
	var p: Pull = w.pull
	var moved: bool = room.pocket_progress!=previous_progress
	if moved:
		check(p.planted and p.contact,"The door moved without a grip")
		var index: int = int(p.side>0.)
		var pad: Vector3 = p.fingertip(w.actor,index)
		var lip: Vector3 = room.pocket.global_position+Vector3(.015*p.side,.006,.361)
		peak_error = maxf(peak_error,pad.distance_to(lip))
		for d: int in 5:
			var bone: int = w.actor.fingers.bones[index*15+3*d+2]
			var t: Transform3D = w.actor.rig.get_bone_global_pose(bone)
			var tip: Vector3 = w.actor.rig.to_global(t*Vector3(.013*p.side,-.002,0.))
			deepest = maxf(deepest,(room.pocket.position.x-tip.x)*p.side)
		check((room.pocket_progress>previous_progress)==p.opening,"Wrong drag direction")
		strikes += 1
	if p.planted:
		var pad: Vector3 = p.fingertip(w.actor,int(p.side>0.))
		if was_planted:
			check(still.distance_to(w.position)<.0005,"Liya walked during a pull")
			worst_step = maxf(worst_step,pad.distance_to(previous_pad))
		previous_pad = pad
		still = w.position
	was_planted = p.planted
	previous_progress = room.pocket_progress
	check(not p.blocked,"Grip missed the handle")

func finish_pull(open: bool, axes: Vector2) -> void:
	var before: int = strikes
	for tick: int in 480:
		await walk(1,axes)
		if strikes>before and not room.wardrobe.pull.active:
			break
	print("Pull ",open," at ",room.viewer.position," drag frames ",strikes-before," grip mm ",peak_error*1000.," peak pad step ",worst_step," penetration ",deepest)
	check(strikes-before>=60 and room.pocket_progress==float(open),"Incomplete slide")
	check(peak_error<.003 and worst_step<.065,"Hand lost contact or snapped")
	check(deepest<.001,"Finger passed through the door")

func interrupt() -> void:
	var w: Room.Wardrobe = room.wardrobe
	room.command("slide_door")
	for tick: int in 240:
		await walk(1,Vector2.ZERO)
		if room.pocket_progress<.58:
			break
	var hold: float = room.pocket_progress
	check(hold>.45 and hold<.58,"Could not interrupt closing")
	room.command("wardrobe")
	for tick: int in 50:
		await walk(1,Vector2.ZERO)
		check(room.pocket_progress==hold,"Leaf drifted while the hand released")
	check(worst_step<.065,"Hand snapped away from the stopped leaf")
	check(room.pocket_progress==hold and not w.pull.active,"Door kept moving without LIYA")
	room.command("liya_walk")
	last = w.position
	previous.clear()
	was_planted = false
	room.command("slide_door")
	await finish_pull(true,Vector2.ZERO)

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.set_clock_hour(15.5)
	await physics_frame
	room.command("wardrobe")
	var w: Room.Wardrobe = room.wardrobe
	w.wear("Sundress")
	room.command("liya_walk")
	room.controls.hide()
	last = w.position
	camera(Lens.View.AUTO)
	await finish_pull(true,Vector2.UP)
	await walk(60,Vector2.UP)
	await walk(54,Vector2.ZERO)
	check(w.position.x<2.1,"Did not pass into bedroom")
	key(KEY_E)
	await finish_pull(false,Vector2.ZERO)
	camera(Lens.View.HANDS)
	room.command("slide_door")
	await finish_pull(true,Vector2.ZERO)
	camera(Lens.View.AUTO)
	await walk(61,Vector2.UP)
	await walk(53,Vector2.ZERO)
	check(w.position.x>2.67,"Did not return through opening")
	if not film:
		room.click_object(room.eye.unproject_position(room.pocket_closed))
		await finish_pull(false,Vector2.ZERO)
		room.command("guide_sofa")
		await finish_pull(true,Vector2.ZERO)
		check(w.roam.to_sofa,"Lost the guided walk")
		await interrupt()
	print("POCKET PULL passed ",not failed)
	quit(int(failed))
