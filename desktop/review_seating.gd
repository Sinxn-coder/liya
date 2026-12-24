extends SceneTree
## Exercise the same controls as the Chair panel at a fixed simulation rate.
const Room = preload("res://bedroom.gd")
var room: Room
var tick: int = 0
var side_review: bool = "--arm-side" in OS.get_cmdline_user_args()

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func advance() -> void:
	if not room.is_node_ready():
		return
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = tick*dt
	if tick==0:
		room.set_physics_process(false)
		room.seat_liya = true
		room.corner.chair.position = Vector3(-.46,0.,-1.56)
		room.corner.chair.shadows()
		room.command("chair")
		if not room.sitter:
			quit(1)
			return
		room.controls.hide()
	var seat: Room.Sitter = room.sitter
	if side_review:
		review_arms(seat,dt)
		tick += 1
		return
	match tick:
		78: room.adjust("lift",.97)
		185: room.adjust("arms",.97)
		295: room.command("relaxed")
		430: room.adjust("tilt",1.)
		550: room.command("perch")
		705: room.adjust("lift",.4)
		714: room.adjust("arms",.48)
		806: room.command("ankles")
		940: room.command("mirror")
		1080: room.command("side_sit")
		1092: room.command("hands")
		1160: room.command("hands")
		1218: room.command("hands")
		1220: room.command("stretch")
		1360: room.command("upright")
		1361: room.command("hands")
		1370: room.corner.chair.direction = Vector3.FORWARD*.47
		1437: room.corner.chair.direction = Vector3.ZERO
		1440: room.corner.chair.spin_input = -.76
		1497: room.corner.chair.spin_input = 0.
	room.corner.advance(dt,room.START,room.RADIUS)
	seat.advance(dt)
	var orbit: float = .74-1.41*smoothstep(.2,5.,t)-.60*smoothstep(5.,8.,t)+1.42*smoothstep(9.6,14.,t)-.87*smoothstep(16.5,22.,t)
	orbit += (seat.chair.angle-seat.chair.OUTWARD)*.67
	var close: float = smoothstep(1.,1.9,t)*(1.-smoothstep(3.8,5.4,t))
	var low: float = smoothstep(12.5,14.,t)*(1.-smoothstep(16.2,18.3,t))
	var aim: Vector3 = Vector3(-.175*close,.653-.22*low+.102*close,-.118+.197*seat.chair.tilt-.204*low)
	var at: Vector3 = aim+Vector3(sin(orbit),.252+.26*close,-cos(orbit))*(2.23-1.31*close-.67*low)
	room.eye.position = seat.to_global(at)+Vector3.BACK*.21*smoothstep(22.8,24.1,t)
	room.eye.look_at(seat.to_global(aim))
	room.eye.fov = 44.
	if tick%60==0:
		print(t," ",seat.pose," wrist mm ",seat.reach_error*1000.," knees ",seat.joint(7)," ",seat.joint(14)," foot ",seat.joint(8)," shoulder ",seat.joint(10))
		seat.reach_error = 0.
	tick += 1

func review_arms(seat: Room.Sitter, dt: float) -> void:
	match tick:
		0:
			room.command("hands")
			room.command("hands")
		90: room.adjust("arms",1.)
		173: room.adjust("tilt",.33)
		263: room.command("upright")
		334: room.adjust("arms",0.)
		411: room.command("relaxed")
		510: room.adjust("tilt",1.)
		780: room.command("upright")
	room.corner.advance(dt,room.START,room.RADIUS)
	seat.advance(dt)
	var side: float = -1. if tick<325 else 1.
	var zoom: float = smoothstep(.18,.77,seat.chair.tilt)
	var aim: Vector3 = Vector3(side*.14,.887,-.032+zoom*.126)
	var view: float = smoothstep(625.,705.,tick)*(1.-smoothstep(713.,794.,tick))
	var offset: Vector3 = Vector3(side*1.08,.265,-.537).lerp(Vector3(.286,.89,-.87),view)
	var detail: float = smoothstep(632.,692.,tick)*(1.-smoothstep(730.,782.,tick))
	aim = aim.lerp(seat.abdomen.origin,detail)
	var at: Vector3 = aim+offset*(1.+zoom*.43-.96*detail)
	room.eye.position = seat.to_global(at)
	room.eye.look_at(seat.to_global(aim))
	room.eye.fov = 36.
	if tick%24==0:
		var slot: int = 12 if side<0. else 19
		var back: Transform3D = seat.chair.back.global_transform.affine_inverse()*seat.global_transform
		print(tick," sh ",seat.joint(slot-2)," elbow ",seat.joint(slot-1)," wrist ",seat.joint(slot)," local elbow ",back*seat.joint(slot-1))
