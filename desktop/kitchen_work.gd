extends RefCounted

var busy := false
var in_place := false
var scooped := false
var job := ""
var station := Vector3.ZERO
var facing := Vector3.FORWARD
var focus := Vector3.ZERO
var duration := 0.
var reverse := false
var soup_fill := 0.0
var peak := 0.
var pending_work := ""
var k: Node3D
var log_review := "--kitchen" in OS.get_cmdline_user_args()

func begin(room: Node3D, actor: CharacterBody3D, id: String) -> void:
	if busy or not actor.fingers:
		return
	k = room
	if k.opened and id not in ["ColdDoor","Produce","ColdCase"]:
		pending_work = id
		id = "ColdDoor"
	var x := 0.
	facing = Vector3.FORWARD
	reverse = false
	peak = 0
	scooped = false
	match id:
		"ColdDoor","ColdCase","Produce":
			job = "Fridge"
			x = 9.403
			facing = Vector3(.79,0,.61).normalized()
			duration = 3.3
			reverse = k.opened
		"Basin","Faucet","Lever","TapBase","Flow":
			job = "Tap"
			x = 7.85
			duration = 2.35
			reverse = k.running
		"Tumbler":
			job = "Water"
			x = 7.795
			duration = 8.2
		"Hob","Dial","Heat","Pot","Ladle","Bowls":
			job = "Soup"
			x = 8.614
			duration = 10.6
			if k.serving:
				k.message = "Soup already served"
				return
		"Espresso","Mug","BrewSwitch":
			job = "Coffee"
			x = 6.965
			reverse = k.on_tray
			duration = 3.1 if reverse else 8.8
		"Plates","Basket":
			job = "Fruit"
			x = 9.674
			duration = 8.
			reverse = k.fruit
		_:
			return
	station = Vector3(x,0,-2.407 if job!="Fridge" else -2.26)
	if job=="Water":
		station.z -= .012
	k.view = ""
	k.message = "LIYA   •   "+job
	busy = true
	in_place = false
	actor.travel("KitchenWork",station)
	if log_review:
		print("Approach ",job," ",station)

func camera(eye: Camera3D) -> void:
	var offset := Vector3(1.12,.51,.54)
	match job:
		"Fridge": offset = Vector3(-1.49,.67,.33)
		"Water","Tap": offset = Vector3(1.17,.75,.60)
		"Soup","Fruit": offset = Vector3(-1.18,.64,.54)
		"Coffee": offset = Vector3(1.04,.48,.60)
	eye.position = focus+offset
	eye.look_at(focus)
	eye.fov = 49

func window(t: float, a: float, b: float, length: float=.58) -> float:
	return smoothstep(a,a+length,t)*smoothstep(b,b-length,t)

func pose(actor: CharacterBody3D, dt: float) -> void:
	var t: float = actor.activity.elapsed
	if not in_place:
		in_place = true
		actor.activity.interruptible = false
		focus = station+facing*.37+Vector3.UP*1.26
		if job=="Fridge":
			focus = Vector3(9.795,1.19,-1.945)
		if job=="Coffee":
			focus.x += .032
		if job=="Fruit":
			focus.x += .115
		if log_review:
			print("Station ",job," ",actor.position)
	match job:
		"Fridge":
			var p := smoothstep(1.,2.46,t)
			k.angle = 1.-p if reverse else p
			k.parts.ColdDoor.rotation.y = k.angle*1.12
			var handle: Vector3 = k.parts.ColdDoor.to_global(Vector3(-.788,1.17,.19))
			var pull := Basis(Vector3.UP,-1.12*k.angle)*Vector3(-.084,.008,.036)
			var grip := window(t,.57,2.88,.36)
			arm(actor,dt,1,handle+pull,window(t,.12,3.22,.68),grip,"pull",handle)
			k.opened = k.angle>.5
		"Tap":
			tap(actor,dt,t,not reverse)
		"Water":
			var home := Vector3(7.45,1,-2.814)
			var stand := Vector3(7.99,1.025,-2.98)
			if t<2.7:
				carry(actor,dt,t,k.glass,home,stand,false)
			elif t>=5.5:
				carry(actor,dt,t-5.5,k.glass,stand,home,false)
			if t<4.21:
				if t<.3:
					k.water = 0.
					k.under_tap = false
				if t>=2.08:
					k.under_tap = true
					tap(actor,dt,t-2.08,true)
			else:
				tap(actor,dt,t-4.38,false)
				if t>=5.99:
					k.under_tap = false
		"Coffee":
			var base := Vector3(6.86,1.078,-2.967)
			var tray := Vector3(7.25,1,-2.86)
			if reverse:
				carry(actor,dt,t,k.cup,tray,base,true)
				k.on_tray = t<1.52
			elif t<5.73:
				var push := window(t,.79,1.32,.18)
				var switch_pos := Vector3(6.944,1.45,-2.83-.009*push)
				k.parts.BrewSwitch.position.z = switch_pos.z-.012
				arm(actor,dt,1,switch_pos,window(t,.1,2.12,.68),1.,"point",switch_pos)
				if t<.45:
					k.brewed = false
					k.coffee = 0.
				if push>.89 and not k.pouring:
					k.pouring = true
			else:
				carry(actor,dt,t-5.73,k.cup,base,tray,true)
				k.on_tray = t>7.4
		"Soup":
			soup(actor,dt,t)
		"Fruit":
			var index := mini(2,int(t/2.6))
			var local_t := t-index*2.6
			var piece: Node3D = k.plate_food.get_child(index)
			var v := Vector3(.061*cos(index*TAU/3),.05,.061*sin(index*TAU/3))
			var a := Vector3(9.72,1.014,-2.85)+v
			var b := Vector3(9.984,1.081,-2.857)+v
			var p := smoothstep(.79,1.81,local_t)
			var center := b.lerp(a,p) if reverse else a.lerp(b,p)
			center.y += .15*sin(p*PI)
			var wrist := center+Vector3(.019,.069,.068)
			arm(actor,dt,1,wrist,window(local_t,.02,2.58,.65),window(local_t,.44,2.18,.32),"cup",center)
			piece.global_position = center
			if index==2 and local_t>=1.81:
				k.fruit = not reverse
	if t>=duration:
		busy = false
		in_place = false
		actor.activity.interruptible = true
		actor.activity.phase = "complete"
		k.message = job+"   •   Done"
		k.view = "cold" if job=="Fridge" and k.opened else ""
		if pending_work!="" and actor.deferred_label=="":
			var next := pending_work
			pending_work = ""
			begin(k,actor,next)
		else:
			pending_work = ""
		if log_review:
			print("Completed ",job," peak grip error mm ",peak*1000," water ",k.water," coffee ",k.coffee," served ",k.serving)

func tap(actor: CharacterBody3D,dt: float,t: float,opening: bool) -> void:
	if t<0 or t>2.12:
		return
	var p := smoothstep(.84,1.24,t)
	var angle := .87*(p if opening else 1.-p)
	k.parts.Lever.rotation.y = angle
	var knob: Vector3 = k.parts.Lever.to_global(Vector3(0,.009,.056))
	arm(actor,dt,0,knob+Vector3(-.028,.055,.068),window(t,.04,2.1,.66),window(t,.49,1.78,.33),"pull",knob)
	if p>.6:
		k.running = opening

func carry(actor: CharacterBody3D,dt: float,t: float,obj: Node3D,a: Vector3,b: Vector3,mug: bool) -> void:
	var p := smoothstep(.79,1.96,t)
	var pos := a.lerp(b,p)
	if mug:
		var lift := smoothstep(0,.19,p)*smoothstep(1,.83,p)
		var along := smoothstep(.16,.85,p)
		pos = a.lerp(b,along)
		pos.y += .022*lift
		pos.z += .1*sin(along*PI)
	else:
		pos.y += .129*sin(PI*p)
		pos.z += .048*sin(PI*p)
	var offset := Vector3(.123,.09,.057) if mug else Vector3(.073,.085,.059)
	var wrist := pos+offset
	var w := window(t,.03,2.69,.649)
	var actual := arm(actor,dt,1,wrist,w,window(t,.46,2.3,.31),"cup",pos)
	obj.global_position = actual-offset if p>0 and p<1 else pos

func soup(actor: CharacterBody3D,dt: float,t: float) -> void:
	if t<2.1 or t>8.35:
		var u := t if t<2.1 else t-8.35
		var p := smoothstep(.78,1.26,u)
		k.parts.Dial.rotation.y = (p if t<2.1 else 1.-p)*1.64
		var knob := Vector3(8.765,1.072,-2.853)
		arm(actor,dt,1,knob+Vector3(.026,.06,.064),window(u,.03,2.08,.67),window(u,.48,1.77,.3),"pull",knob)
		if p>.56:
			k.cooking = t<2.1
		return
	var p := smoothstep(5.42,6.51,t)*smoothstep(7.61,6.85,t)
	var tip := window(t,6.4,7.08,.28)
	var stir := window(t,2.94,5.34,.6)
	var pos := Vector3(8.84,1.138,-3.022).lerp(Vector3(8.558,1.195,-2.824),p)
	pos += Vector3(.037*cos(t*5)*stir,.139*sin(PI*p),.033*sin(t*5)*stir)
	var ladle: Node3D = k.parts.Ladle
	ladle.rotation.z = .98*tip
	var offset := ladle.basis*Vector3(0,.195,.132)+Vector3(.051,.016,.049)
	var actual := arm(actor,dt,1,pos+offset,window(t,2.13,8.35,.66),window(t,2.49,8.09,.32),"pull",pos)
	ladle.position = actual-offset if t>2.95 and t<7.68 else pos
	scooped = t>5.39 and t<6.7
	soup_fill = smoothstep(6.52,6.85,t)
	if t>6.69:
		k.serving = true

func arm(actor: CharacterBody3D,dt: float,side: int,target: Vector3,w: float,grip: float,shape: String,look: Vector3) -> Vector3:
	if w<=0:
		return target
	var rig: Skeleton3D = actor.rig
	var motion: RefCounted = actor.motion
	var slot := 12+side*7
	var wrist: int = motion.bones[slot]
	var upper: int = motion.bones[slot-2]
	var lower: int = motion.bones[slot-1]
	var s: float = 1 if side==1 else -1
	var rot := actor.global_basis.orthonormalized()
	var local := rig.global_basis.orthonormalized().inverse()
	var palm := Basis(Vector3.FORWARD*s,Vector3.RIGHT*s,Vector3.DOWN)
	if job=="Fridge":
		palm = rot.inverse()*Basis(Vector3.UP,-1.12*k.angle)*Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
	elif shape=="point":
		palm = Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
		target += rot*Vector3(.022,.013,.15)
	elif shape=="pull" and job!="Fridge":
		palm = Basis(Vector3.RIGHT,-.63)*Basis(Vector3.FORWARD*s,Vector3.UP,Vector3.RIGHT*s)
	elif job=="Fruit":
		palm = Basis(Vector3.RIGHT,-.61)*Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
	var hand := rig.get_bone_global_pose(wrist)
	var from := rig.to_global(hand.origin)
	# Shoulder protraction precedes trunk flexion. Keep the neck stable in world space.
	var clavicle := rig.get_bone_parent(upper)
	var collar := rig.get_bone_global_pose(clavicle).origin
	var shoulder_axis := rig.get_bone_global_pose(upper).origin-collar
	var toward := rig.to_local(target)-collar
	var advance := smoothstep(.38,.59,toward.length())*w
	var protract := shoulder_axis.normalized().lerp(toward.normalized(),.56*advance)
	motion.orient(clavicle,shoulder_axis,protract,1.)
	var shoulder := rig.to_global(rig.get_bone_global_pose(upper).origin)
	var reach := shoulder.distance_to(rig.to_global(rig.get_bone_global_pose(lower).origin))+from.distance_to(rig.to_global(rig.get_bone_global_pose(lower).origin))
	var extra := maxf(0,shoulder.distance_to(target)-reach+.04)
	var chest: int = motion.bones[1]
	var spine := rig.get_bone_global_pose(chest)
	var pivot := rig.to_global(spine.origin)
	var lean := (target-shoulder).slide(Vector3.UP).normalized()
	var axis := local*(Vector3.UP.cross(lean))
	if axis.length_squared()>.5:
		# Solve the smallest additional lean that keeps the elbow slightly bent.
		var angle := clampf(.018+extra*1.8,0,.32)
		var shoulder_arm := local*(shoulder-pivot)
		var desired_arm := local*(target-pivot)
		for iteration: int in 6:
			var diff := (Basis(axis.normalized(),angle)*shoulder_arm).distance_to(desired_arm)-reach+.018
			if diff<.0001:
				break
			angle = minf(.388,angle+diff*3.1)
		spine.basis = Basis(axis.normalized(),w*angle)*spine.basis
		preload("res://joint_rotation.gd").apply(rig,chest,spine)
	var head: int = motion.bones[5]
	var gaze := actor.to_local(look)-actor.to_local(rig.to_global(rig.get_bone_global_pose(head).origin))
	var tilt := clampf(atan2(gaze.y,maxf(.18,-gaze.z))*.36,-.245,.055)
	var yaw := clampf(atan2(-gaze.x,maxf(.18,-gaze.z))*.32,-.32,.32)
	var head_pose := rig.get_bone_global_pose(head)
	var head_aim := Basis.from_euler(Vector3(tilt,yaw,0))*rig.get_bone_global_rest(head).basis.orthonormalized()
	head_pose.basis = head_pose.basis.orthonormalized().slerp(head_aim,w)
	preload("res://joint_rotation.gd").apply(rig,head,head_pose)
	var arc := rot*Vector3(.084*s,.115,.115)*sin(w*PI)
	var path := from.lerp(target,w)+arc
	var desired := local*rot*palm
	motion.solve(upper,lower,wrist,rig.to_local(path),Vector3(.56*s,-1,.29),smoothstep(0,.52,w))
	motion.align_forearm(lower,wrist,desired,w)
	hand.origin = rig.get_bone_global_pose(wrist).origin
	hand.basis = hand.basis.orthonormalized().slerp(desired,w)
	preload("res://joint_rotation.gd").apply(rig,wrist,hand)
	actor.fingers.shape(side,shape,w*grip,dt)
	if shape!="point":
		actor.fingers.grip_arch(side,w*grip,shape=="pull")
	var actual := rig.to_global(hand.origin)
	if w>.999:
		var error := actual.distance_to(target)
		if error>peak and log_review and error>peak+.004:
			print("Reach ",job," ",actor.activity.elapsed," gap ",error," target ",target)
		peak = maxf(peak,error)
	return actual
