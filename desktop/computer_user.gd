extends RefCounted
## Seated keyboard and mouse performance. All contacts are measured in the
## writer's chair frame (+X right, -Z toward the monitor), in metres.
const Writer = preload("res://diary_writer.gd")
const Computer = preload("res://computer.gd")
const PAD: Array[float] = [.02556,.02670,.02208,.02014,.02155]
const FINGERS: Array[String] = ["45RTFGVB","3EDC","2WSX","1QAZ","Space",
	"67YUHJNM","8IK,","9OL.","0P;/"]
const SAMPLE: String = "a little sunshine\nfor today"
const KEY_ANGLE: float = .17
var writer: Writer
var pc: Computer
var rig: Skeleton3D
var keys: Array[int] = []
var wrists: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var home: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var initial: Vector3
var destination: Vector3
var active: int = -1
var side: int
var digit: int
var elapsed: float
var travel: float
var pressed: bool
var down: float
var strikes: int
var error: float
var mouse_error: float
var grip: float
var focus: float = 1.
var want_mouse: bool
var gaze: Vector2
var demo: bool
var time: float
var letters: int
var was_writing: bool
var was_spring: bool
var click_pending: int = -1
var scroll_pending: float = 0.
var scroll_contact: float = 0.
var scroll_stroke: float = 0.

func begin(source: Writer) -> void:
	writer = source
	pc = writer.computer
	rig = writer.rig
	pc.operated = true
	pc.strike.connect(queue_key)
	pc.pointing.connect(reach_mouse)
	pc.mouse_pressed.connect(click)
	home[0] = landing(pc.LEGENDS.find("F"),0,0)
	home[1] = landing(pc.LEGENDS.find("J"),1,0)
	for i: int in 2:
		wrists[i] = home[i]
	want_mouse = true
	grip = 1.
	pc.gripping = true
	writer.reach_error = 0.
	advance(.001)

func finish() -> void:
	end_demo()
	pc.operated = false
	pc.gripping = false
	pc.strike.disconnect(queue_key)
	pc.pointing.disconnect(reach_mouse)
	pc.mouse_pressed.disconnect(click)

func start_demo() -> void:
	if demo:
		return
	was_writing = pc.screen.writing
	was_spring = pc.screen.spring
	keys.clear()
	active = -1
	click_pending = -1
	scroll_pending = 0.
	demo = true
	pc.screen.example = true
	pc.screen.writing = false
	pc.screen.sample_text = ""
	time = 0.
	letters = 0
	pc.screen.refresh()
	reach_mouse()

func end_demo() -> void:
	if not demo:
		return
	demo = false
	pc.screen.example = false
	pc.screen.writing = was_writing
	pc.screen.spring = was_spring
	pc.screen.sample_text = ""
	pc.screen.refresh()
	keys.clear()
	click_pending = -1

func sweep(to: Vector2, weight: float) -> void:
	var start: Vector2 = pc.screen.pointer/pc.screen.SIZE
	var uv: Vector2 = start.lerp(to,weight)
	uv.y -= (to-start).length()*.48*weight*(1.-weight)
	pc.point_at(uv)

func demonstration(dt: float) -> void:
	var before: float = time
	time += dt
	var notes: Vector2 = pc.screen.NOTES.get_center()/pc.screen.SIZE
	var wallpaper: Vector2 = pc.screen.ART.get_center()/pc.screen.SIZE
	if time<1.4:
		sweep(notes,minf(1.,dt/maxf(dt,(1.4-time)*.36)))
	elif before<1.4:
		pc.screen.click(notes)
		click(0)
	elif time>1.85 and letters<SAMPLE.length():
		if active<0 and keys.is_empty():
			var c: String = SAMPLE[letters]
			var name: String = "Space" if c==" " else ("Enter" if c=="\n" else c.to_upper())
			queue_key(pc.LEGENDS.find(name))
	elif letters==SAMPLE.length() and active<0:
		if time<10.4:
			return
		if time<11.65:
			sweep(notes,minf(1.,dt*6.))
		elif before<11.65:
			pc.screen.click(notes)
			click(0)
		elif time<12.6:
			sweep(wallpaper,minf(1.,dt/maxf(dt,(12.6-time)*.35)))
		elif before<12.6:
			pc.screen.click(wallpaper)
			click(0)
		elif time<14.:
			sweep(Vector2(.78,.53),minf(1.,dt*4.))
		else:
			end_demo()

func click(button: int) -> void:
	reach_mouse()
	click_pending = button

func scroll(step: float) -> void:
	reach_mouse()
	scroll_pending = clampf(scroll_pending+step*.41,-2.46,2.46)

func reach_mouse() -> void:
	want_mouse = true

func queue_key(index: int) -> void:
	if index<0:
		return
	# The note receives real input immediately. Limit visual backlog on
	# key-repeat so the hands never keep typing for seconds afterwards.
	if keys.size()<6:
		keys.append(index)
	want_mouse = false

func palm_basis(i: int, holding: float) -> Basis:
	var s: float = -1. if i==0 else 1.
	var forward: Basis = Basis(Vector3.UP,s*KEY_ANGLE*(1.-holding))
	return forward*Basis(Vector3.RIGHT,lerpf(-.19,-.075,holding))*Basis(Vector3.FORWARD*s,Vector3.UP,Vector3.RIGHT*s)

func local_point(id: int) -> Vector3:
	return writer.to_local(rig.to_global(rig.get_bone_global_pose(id).origin))

func cap(index: int) -> Vector3:
	var p: Vector3 = writer.to_local(pc.keys[index].global_position)
	p.y = pc.rests[index]+.0051
	if pc.LEGENDS[index]=="Space":
		p.x += .034
	return p

func landing(index: int, i: int, d: int) -> Vector3:
	var pad: Vector3 = cap(index)
	var base: int = writer.actor.fingers.bones[i*15+d*3]
	var mid: int = writer.actor.fingers.bones[i*15+d*3+1]
	var tip: int = writer.actor.fingers.bones[i*15+d*3+2]
	var palm: int = writer.motion.bones[12+7*i]
	var scale: float = rig.global_basis.x.length()
	var joint: Vector3 = rig.get_bone_global_rest(base).origin-rig.get_bone_global_rest(palm).origin
	var offset: Vector3 = palm_basis(i,0.)*joint*scale
	var a: float = rig.get_bone_rest(mid).origin.length()*scale
	var b: float = rig.get_bone_rest(tip).origin.length()*scale
	var height: float = .066
	if d==4:
		return pad+Vector3(.055,height,.059)
	var drop: float = height+offset.y-PAD[d]+.00345
	var reach: float = sqrt(maxf(.0001,a*a+b*b+2.*a*b*cos(.58)-drop*drop))
	var heading: float = KEY_ANGLE*(-1. if i==0 else 1.)
	return pad+Vector3(-offset.x,height,.006-offset.z)+Vector3.BACK.rotated(Vector3.UP,heading)*reach

func start_key() -> void:
	active = keys.pop_front()
	var name: String = pc.LEGENDS[active]
	var finger: int = 3 if cap(active).x<-.07 else 8
	for f: int in FINGERS.size():
		if (name.length()==1 and f!=4 and FINGERS[f].contains(name)) or (name=="Space" and f==4):
			finger = f
			break
	side = 0 if finger<4 else 1
	digit = finger%5
	initial = wrists[side]
	destination = landing(active,side,digit)
	travel = .066+minf(.133,initial.distance_to(destination)*.92)
	elapsed = 0.
	pressed = false

func advance_hands(dt: float) -> void:
	if active<0 and not keys.is_empty():
		start_key()
	var waiting: bool = click_pending>=0 or scroll_pending!=0.
	var moving: bool = (want_mouse or waiting) and keys.is_empty() and active<0
	grip = move_toward(grip,1. if moving else 0.,dt*2.56)
	focus = lerpf(focus,smoothstep(0.,1.,grip),1.-exp(-dt*9.))
	pc.gripping = grip>.997
	var rolling: bool = pc.gripping and scroll_pending!=0. and click_pending<0
	scroll_contact = move_toward(scroll_contact,1. if rolling else 0.,dt*9.)
	if scroll_contact==1. and rolling:
		var delta: float = clampf(scroll_pending,-dt*4.4,dt*4.4)
		pc.wheel.rotate_x(delta)
		scroll_pending -= delta
		scroll_stroke += delta
	else:
		scroll_stroke = move_toward(scroll_stroke,0.,dt*4.)
	if pc.gripping and click_pending>=0 and scroll_contact<.01:
		pc.clicks[click_pending] = .11
		click_pending = -1
	down = 0.
	if active<0:
		for i: int in 2:
			wrists[i] = wrists[i].lerp(home[i],1.-exp(-dt*5.))
		return
	if side==1 and grip>.01:
		return
	elapsed += dt
	var t: float = smoothstep(.0,travel,elapsed)
	wrists[side] = initial.lerp(destination,t)+Vector3.UP*.009*sin(PI*t)
	# Give a thumb room to pass the centre column. The resting hand
	# yields only as far as needed, then floats back towards its home row.
	var other: int = 1-side
	var s: float = 1. if other==1 else -1.
	var safe: Vector3 = home[other]
	safe.x = s*maxf(safe.x*s,destination.x*s+.151)
	wrists[other] = wrists[other].lerp(safe,1.-exp(-dt*19.))
	wrists[other].x = s*maxf(wrists[other].x*s,wrists[side].x*s+.141)
	var beat: float = elapsed-travel
	down = smoothstep(-.023,.032,beat)*(1.-smoothstep(.068,.125,beat))
	if beat>=.022 and not pressed:
		pressed = true
		pc.timers[active] = .054
		strikes += 1
		if demo and letters<SAMPLE.length():
			pc.screen.sample_text += SAMPLE[letters]
			pc.screen.refresh()
			letters += 1
	if beat>=.13:
		active = -1

func pose_hand(i: int) -> void:
	var s: float = -1. if i==0 else 1.
	var hold: float = smoothstep(0.,1.,grip) if i==1 else 0.
	var center: Vector3 = writer.to_local(pc.mouse.global_position)
	var hand: Basis = palm_basis(i,hold)
	var wrist: Vector3 = wrists[i].lerp(center+Vector3(.010,.0553,.1025),hold)
	wrist.y += .052*sin(PI*hold)
	# As a hand crosses towards the middle, draw the elbow in with it so
	# the forearm shares the reach instead of bending the wrist sideways.
	var flare: float = lerpf(.27,.52,smoothstep(.0,.15,s*wrist.x))
	var pole: Vector3 = Vector3(s*flare,-1.,.22)
	writer.arm(12+7*i,wrist,hand,pole)
	var touch: float = smoothstep(.50,1.,hold)
	for d: int in 5:
		var index: int = i*15+3*d
		var base: int = writer.actor.fingers.bones[index]
		var mid: int = writer.actor.fingers.bones[index+1]
		var tip: int = writer.actor.fingers.bones[index+2]
		for bone: int in [base,mid,tip]:
			rig.reset_bone_pose(bone)
		var first: Vector3 = local_point(base)
		var a: float = first.distance_to(local_point(mid))
		var b: float = local_point(mid).distance_to(local_point(tip))
		var arc: float = [.21,.19,.24,.30,.0][d]
		var angle: float = arc+.82
		var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP,s*KEY_ANGLE*(1.-hold))
		var spare: Vector3 = first+Vector3.DOWN*(a*sin(arc)+b*sin(arc+.54))+forward*(a*cos(arc)+b*cos(arc+.54))
		var aim: Vector3 = Vector3.DOWN*sin(angle)+forward*cos(angle)
		if d==4:
			spare = wrist+Vector3(-s*.056,-.024,-.045)
			aim = Vector3(-s*.004,-.014,-.009)
		var hit: bool = active>=0 and side==i and digit==d and down>0.
		if hit:
			var key: Vector3 = cap(active)
			key.y = pc.keys[active].position.y+.0051
			spare = spare.lerp(key+Vector3(0.,PAD[d],.009 if d==4 else .006),down)
			aim = aim.normalized().lerp(Vector3(0.,-.974,-.229),down)
		if touch>0.:
			var contact: Vector3 = [Vector3(-.013,.04325,-.028),Vector3(.009,.04224,-.033),
				Vector3(.031,.035,-.026),Vector3(.044,.034,-.017),Vector3(-.041,.031,.035)][d]
			if d<2:
				contact.y -= pc.buttons[d].rotation.x*absf(contact.z)
			if d==0 and scroll_contact>0.:
				# Clear the button lip and curl the index pad across the wheel.
				contact = contact.lerp(Vector3(-.003,.055,-.014+.005*sin(scroll_stroke*3.)),scroll_contact)
				contact.y += .006*sin(PI*scroll_contact)
			spare = spare.lerp(center+contact,touch)
			aim = aim.normalized().lerp(Vector3(.05,-.57,-.82) if d==4 else Vector3(0.,-.86,-.51),touch)
		var axis: Vector3 = rig.get_bone_global_pose(tip).basis*rig.get_bone_rest(tip).basis.inverse()*rig.get_bone_rest(tip).origin
		writer.motion.solve(base,mid,tip,rig.to_local(writer.to_global(spare)),Vector3.LEFT*s if d==4 else Vector3.UP,1.)
		writer.motion.orient(tip,axis,aim,1.)
		if d==4:
			writer.actor.fingers.set_digit(i,d,Vector4(10.,13.,8.,-3.),1.-maxf(touch,down if hit else 0.),0.)
		if hit and down>.999:
			error = maxf(error,local_point(tip).distance_to(spare))
		if d<2 and touch>.999:
			mouse_error = maxf(mouse_error,local_point(tip).distance_to(spare))

func advance(dt: float) -> void:
	if demo:
		demonstration(dt)
	advance_hands(dt)
	var actor: Writer.Actor = writer.actor
	actor.elapsed += dt
	actor.fingers.reset_palms()
	writer.motion.update(dt,0.,0.,0.)
	var breath: float = sin(actor.elapsed*1.67)
	var cursor: Vector2 = pc.screen.pointer/pc.screen.SIZE-Vector2(.5,.5)
	var look: Vector2 = Vector2(cursor.x*.46,.12+cursor.y*.29)
	if active>=0 and (strikes%7<3 or strikes==0):
		look = Vector2(destination.x,.46)
	gaze = gaze.lerp(look,1.-exp(-dt*5.))
	var bend: Vector3 = Vector3(-.196+.012*breath-.10*gaze.y,-.19*gaze.x,-.018*grip)
	for i: int in 3:
		actor.desk_pose.rotate_joint(rig,writer.motion.bones[i+1],bend*float([.53,.28,.19][i]))
	for i: int in [4,5]:
		actor.desk_pose.rotate_joint(rig,writer.motion.bones[i],Vector3(-gaze.y,-gaze.x,.017*breath)*(.46 if i==4 else .54))
	pose_hand(0)
	pose_hand(1)
	actor.animate_face(dt)
	for label: String in ["L","R"]:
		actor.pose("J_Adj_"+label+"_FaceEye",Vector3(-.46*gaze.y,-.50*gaze.x,0.))
	actor.legs.clear_floor(writer.motion,0.,false)
	actor.deformation.apply()
	actor.hem.update(dt,rig,writer.motion,actor.shorts_material)
	actor.update_hair(dt)
