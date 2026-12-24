extends "res://check_sofa_liya.gd"
const STEP: float = 1./60.
var w: Room.Wardrobe
var last: Vector3
var worst: float
var current: String
var frame: int = 0
var identity: int
var previous_mode: String
var contacts: int
var max_error: float
var wearing: String

func setup() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.computer.set_process(false)
	await physics_frame
	await physics_frame
	room.set_clock_hour(14.)
	w = room.wardrobe
	room.command("wardrobe")
	w.wear("Sundress")
	identity = w.actor.get_instance_id()
	wearing = w.choice
	last = room.lens.joint(w.actor,0)

func done(action: String) -> bool:
	if w.roam.guided() or w.reach.active() or w.draw.moving or w.pull.active or room.transfer.busy() or room.resume_walk or not room.next_visit.is_empty():
		return false
	match action:
		"desk": return room.pc_user!=null and room.mode=="desk"
		"chair": return room.corner.chair.occupied and room.mode=="chair"
		"wardrobe": return room.mode=="wardrobe" and not w.changing()
		"sofa": return w.lounge.active and w.lounge.time==w.lounge.SETTLED and room.mode=="sofa"
		"bed": return w.lounge.active and w.lounge.sleep.clock==w.lounge.sleep.END and not w.lounge.sleep.pull.active and room.mode=="bed"
		"curtain_pull": return w.draw.at_window
		"window","light","air": return w.roam.active and contacts>0
		"liya_walk": return w.roam.active
	return false

func step_room() -> void:
	await physics_frame
	room.computer._process(STEP)
	room._physics_process(STEP)
	var hip: Vector3 = room.lens.joint(w.actor,0)
	var delta: float = hip.distance_to(last)
	if delta>worst:
		worst = delta
		if worst>.055:
			print("Hip step ",worst," ",current," ",last," -> ",hip," ",room.mode," phase ",room.transfer.phase)
	if w.reach.active() and w.reach.grip>.995:
		contacts += int(w.reach.caught)
		max_error = maxf(max_error,w.reach.error)
	last = hip
	if previous_mode!=room.mode:
		print("Mode ",room.mode," for ",current," hip ",hip)
		previous_mode = room.mode
	frame += 1

func visit(action: String) -> void:
	current = action
	var power: bool = room.comfort.powered
	var air: bool = room.comfort.running
	var open: bool = room.window_open
	contacts = 0
	max_error = 0.
	print("Begin ",action," at ",w.position)
	room.command(action)
	for i: int in 2100:
		await step_room()
		if i%120==119:
			print(action," ",i," ",w.position," heading ",w.yaw," walk ",w.roam.path," pull ",w.pull.active," reach ",w.reach.action," ",w.reach.error," phase ",room.transfer.phase," next ",room.next_visit)
		if done(action) or w.roam.blocked or w.reach.blocked:
			break
	print("End ",action," at ",last," gap ",max_error," contacts ",contacts," blocked ",w.roam.blocked," ",w.reach.blocked)
	verify(done(action),"Unfinished action "+action)
	verify(identity==w.actor.get_instance_id() and w.actor.is_visible_in_tree(),"Lost LIYA")
	verify(w.choice==wearing and (w.garment.visible or wearing=="Original"),"Lost outfit at "+action)
	if action=="window":
		verify(open!=room.window_open and is_equal_approx(room.travel,1. if room.window_open else 0.),"Incomplete slide")
	if action=="light":
		verify(power!=room.comfort.powered,"Light failed")
	if action=="air":
		verify(air!=room.comfort.running,"AC failed")
	if action in ["window","light","air"]:
		verify(max_error<.015 and contacts>0,"Hand missed "+action)

func run() -> void:
	await setup()
	var sequence: PackedStringArray = ["light","air","light","curtain_pull","window","window","sofa","chair","desk","bed","wardrobe"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--actions="):
			sequence = arg.trim_prefix("--actions=").split(",")
	for action: String in sequence:
		await visit(action)
		if failed:
			break
	print("Peak hip step ",worst)
	verify(worst<.09,"Position discontinuity")
	print("ROOM ACTIONS passed ",not failed)
	quit(int(failed))
