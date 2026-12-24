extends "res://check_room_walk.gd"
## Follow the actual wardrobe jump from the loading crouch through recovery.
const Jump = Room.Wardrobe.Jump
const Response = preload("res://chest_response.gd")

func sample_jump(outfit: String, hz: int) -> void:
	var w: Room.Wardrobe = room.wardrobe
	var dt: float = 1./hz
	w.wear(outfit)
	room.eye.position = w.position+Vector3(-1.39,1.06,.18 if outfit=="Original" else -.66)
	room.eye.look_at(w.position+Vector3.UP*.995)
	room.eye.fov = 82.
	for frame: int in roundi(.6*hz):
		if film:
			await physics_frame
		w.advance(dt)
	key(KEY_SPACE)
	var split: float = 0.
	var travel: float = 0.
	var saturated: int = 0
	var compression: float = INF
	var rebound: float = -INF
	var response: Response = w.actor.hem.chest
	for frame: int in roundi(1.6*hz):
		if film:
			await physics_frame
		w.advance(dt)
		var t: float = (frame+1)*dt
		var left: Vector3 = response.offset[0]
		var right: Vector3 = response.offset[1]
		var y: float = (left.y+right.y)*.5
		var extent: float = maxf(left.length(),right.length())
		travel = maxf(travel,extent)
		split = maxf(split,absf(left.y-right.y))
		if extent>=response.MAX_SHIFT-.000001:
			saturated += 1
		if t>=Jump.TOUCH and t<Jump.RECOVER+.18:
			compression = minf(compression,y)
		if t>=Jump.RECOVER+.18 and t<Jump.END+.12:
			rebound = maxf(rebound,y)
		check(left.is_finite() and right.is_finite(),"Invalid secondary motion")
	print("%s %d Hz, mm: peak %.2f, split %.2f, compression %.2f, rebound %.2f, at limit %d ticks"%
		[outfit,hz,travel*1000.,split*1000.,compression*1000.,rebound*1000.,saturated])
	check(not w.jump.active() and not w.jump.pending,"Jump failed to finish")
	check(w.jump.compliance()==0.,"Jump softness leaked into idle")
	check(split>.0005 and split<.003,"Left and right springs locked together or diverged")
	check(compression<-.006 and rebound>.002,"Missing landing compression or rebound")
	check(saturated==0,"Spring reached the hard stop")
	check(travel>.006 and travel<=response.MAX_SHIFT+.00001,"Travel outside the clothing envelope")
	for v: Vector3 in response.velocity:
		check(v.length()<.012,"Lingering movement after landing")

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	room.set_clock_hour(14.5)
	await physics_frame
	room.command("wardrobe")
	room.controls.hide()
	for outfit: String in ["Original","Hoodie"]:
		await sample_jump(outfit,60)
		if not film:
			await sample_jump(outfit,30)
			await sample_jump(outfit,120)
	print("JUMP MOTION passed ",not failed)
	quit(int(failed))
