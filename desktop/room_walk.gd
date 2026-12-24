extends RefCounted
## Real-time foot contacts for direct control. The bedroom capsule supplies
## the displacement after collision. Only the moving heel can be retargeted.
const Route = preload("res://wardrobe_walk.gd")
const Pull = preload("res://pocket_pull.gd")
var active: bool = false
var velocity: Vector3
var turn_rate: float
var turn_goal: float
var turn_limit: float
var release_velocity: Vector3
var braking_time: float
var braking_duration: float
var stop_offset: Vector3
var heading: float
var mouse_turn: float
var moving: int = -1
var next: int = 0
var phase: float
var start: Vector3
var start_yaw: float
var landing: Vector3
var landing_yaw: float
var rhythm: float
var plants: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var angles: Array[float] = [0.,0.]
var duration: float
var strength: float
var arm_swing: float
var turn_lead: float
var turn_side: float
var face_exit: bool = false
var resting: float
var steps: int
var path: Array[Vector3] = []
var to_sofa: bool = false
var destination: String = ""
var final_heading: float
var aiming: bool = false
var wait: float = 0.
var blocked: bool = false

func stance(i: int, yaw: float) -> Vector3:
	var s: float = -1. if i==0 else 1.
	return Vector3(.107*s,0.,.017+.025*s).rotated(Vector3.UP,yaw)

func begin(pos: Vector3, yaw: float, route: Route) -> void:
	active = true
	heading = yaw
	moving = -1
	velocity = Vector3.ZERO
	turn_rate = 0.
	turn_goal = 0.
	turn_limit = INF
	release_velocity = Vector3.ZERO
	braking_duration = 0.
	stop_offset = Vector3.ZERO
	mouse_turn = 0.
	steps = 0
	strength = 0.
	arm_swing = 0.
	turn_lead = 0.
	resting = 0.
	cancel()
	route.clear()
	route.aisle = null
	for i: int in 2:
		plants[i] = pos+stance(i,heading)
		angles[i] = heading

func cancel() -> void:
	path.clear()
	to_sofa = false
	destination = ""
	turn_side = 0.
	face_exit = false
	aiming = false
	wait = 0.
	blocked = false

func guided() -> bool:
	return to_sofa or not destination.is_empty()

func follow(action: String, points: Array[Vector3], face: float) -> void:
	cancel()
	destination = action
	to_sofa = action=="guide_sofa"
	final_heading = face
	mouse_turn = 0.
	path.assign(points)

func settled(pos: Vector3) -> bool:
	if moving>=0 or not velocity.is_zero_approx() or not is_zero_approx(turn_rate):
		return false
	for i: int in 2:
		if plants[i].distance_to(pos+stance(i,heading))+.084*absf(angles[i]-heading)>.004:
			return false
	return true

func coast(dt: float) -> void:
	# Finish over the supporting leg. A key release just after toe-off
	# leaves more time to brake than one just before the heel lands.
	if braking_duration<=0.:
		if velocity.is_zero_approx():
			return
		release_velocity = velocity
		braking_time = 0.
		var room: float = sin(PI*phase) if moving>=0 else 0.
		braking_duration = .14+.133*velocity.length()+.047*room
	braking_time += dt
	var u: float = minf(1.,braking_time/braking_duration)
	var remaining: float = 1.-u
	var eased: float = 1.-smoothstep(0.,1.,u)
	velocity = release_velocity*eased
	# Integrate the same speed curve for the landing prediction. Do not
	# chase a moving goal with the toes as the body comes to rest.
	stop_offset = release_velocity*(.5*braking_duration*remaining**3*(1.+u))

func arrival_speed(gap: float) -> float:
	# Slow through the last stride without creeping towards the mark.
	return minf(2.24*sqrt(gap),gap*10.)

func update(body: CharacterBody3D, route: Route, axes: Vector2, strafe: bool, speed: float, dt: float, pull: Pull = null, align: bool = false) -> void:
	var pos: Vector3 = body.position
	if guided() and not pull and (not axes.is_zero_approx() or absf(mouse_turn)>.001):
		cancel()
	if absf(axes.x)>.01 or absf(mouse_turn)>.001 or pull or axes.y>.01:
		face_exit = false
	var goal_turn: float = 0. if strafe else -axes.x*2.36
	turn_limit = INF
	var forward: float = -axes.y
	var travel_yaw: float = heading
	var lateral: float = axes.x if strafe else 0.
	if pull:
		# Finish the approach facing the leaf. Let the last swinging foot
		# settle before the upper body takes the load of the pull.
		mouse_turn = 0.
		var facing: float = pull.side*PI*.5
		var error: float = angle_difference(heading,facing)
		turn_limit = absf(error)
		goal_turn = clampf(error*7.,-2.8,2.8) if absf(error)>.006 else 0.
		var delta: Vector3 = pull.stance-pos
		travel_yaw = atan2(-delta.x,-delta.z)
		lateral = 0.
		forward = 0. if delta.length()<.004 else minf(1.,arrival_speed(delta.length())/speed)
		forward *= 1.-smoothstep(1.1,2.7,absf(error))
	elif guided():
		while path.size()>1 and pos.distance_to(path[0])<.055:
			path.pop_front()
		var delta: Vector3 = path[0]-pos
		var gap: float = delta.length()
		if path.size()==1 and gap<.004:
			aiming = true
		travel_yaw = atan2(-delta.x,-delta.z)
		# Look through the bend and shorten the stride before turning.
		# Keep the approach on the collision-tested segment through a door.
		var facing: float = travel_yaw
		var brake: float = 1.
		if path.size()>1:
			var onward: Vector3 = path[1]-path[0]
			var turn_ahead: float = angle_difference(travel_yaw,atan2(-onward.x,-onward.z))
			var approach: float = 1.-smoothstep(.075,.26+.26*speed,gap)
			facing += clampf(turn_ahead,-1.35,1.35)*.38*approach
			brake -= .35*approach*smoothstep(.36,1.72,absf(turn_ahead))
		var turn: float = 1.-smoothstep(.035,.46,gap) if path.size()==1 else 0.
		var finish: float = final_heading
		var wanted: float = finish if aiming else lerp_angle(facing,finish,turn)
		if turn>0. and absf(angle_difference(facing,finish))>2.88:
			# A few millimetres of sideways drift must not reverse a half turn.
			if turn_side==0.:
				turn_side = signf(turn_rate) if absf(turn_rate)>.28 else signf(angle_difference(heading,finish))
			wanted = finish-turn_side*absf(angle_difference(facing,finish))*(1.-turn)
		var error: float = angle_difference(heading,wanted)
		turn_limit = absf(error)
		goal_turn = clampf(error*5.,-2.62,2.62)
		if not aiming:
			forward = brake*smoothstep(.01,.42,cos(error))*minf(1.,arrival_speed(gap)/speed)
			forward *= 1.-.23*turn
		if aiming and absf(error)<.012:
			goal_turn = 0.
	elif face_exit and forward>0.:
		var point: Vector3 = pos-Vector3(2.39,0.,-1.30)
		var error: float = angle_difference(heading,atan2(point.x,point.z))
		turn_limit = absf(error)
		goal_turn = clampf(error*10.,-1.55,1.55)
		if absf(error)<.003 or pos.x<3.25:
			face_exit = false
	elif absf(mouse_turn)>.0005:
		var amount: float = clampf(mouse_turn,-dt*3.8,dt*3.8)
		goal_turn += amount/dt
		mouse_turn -= amount
	# Look ahead first. Rotate through the free step and slow over double
	# support. Ease the last few degrees before a precise interaction.
	turn_lead = lerpf(turn_lead,clampf(goal_turn*.26,-.62,.62),1.-exp(-dt*14.))
	var pivot: float = 1.-smoothstep(.04,.83,velocity.length())
	var release: float = sin(PI*phase) if moving>=0 else 0.
	var mobility: float = 1.+(.26*release*release-.13)*(.32+.68*pivot)
	turn_goal = clampf(goal_turn*mobility,-3.8,3.8)
	var braking: bool = absf(turn_goal)<absf(turn_rate) or turn_rate*turn_goal<0.
	var accel_turn: float = 14. if braking else 10.
	var response: float = 15. if braking else 11.
	var eased: float = lerpf(turn_rate,turn_goal,1.-exp(-response*dt))
	turn_rate = move_toward(turn_rate,eased,accel_turn*dt)
	if absf(turn_goal-turn_rate)<.028:
		turn_rate = turn_goal
	if turn_rate*goal_turn>0. and absf(turn_rate)*dt>turn_limit:
		turn_rate = signf(turn_rate)*turn_limit/dt
	heading += turn_rate*dt
	turn_limit = maxf(0.,turn_limit-absf(turn_rate)*dt)
	var target: Vector3 = Vector3(.68*lateral,0.,-forward*(.68 if forward<0. else 1.))
	target = target.rotated(Vector3.UP,travel_yaw if guided() or pull else heading)*speed
	# Push off the trailing shoe, then coast as the stance leg straightens.
	if moving>=0 and not align and not pull:
		target *= 1.+.023*cos(TAU*(phase-.092))*smoothstep(.25,.86,velocity.length())
	if target.is_zero_approx() and not align and not guided() and not pull:
		coast(dt)
	else:
		braking_duration = 0.
		stop_offset = Vector3.ZERO
		var accel: float = 4.6 if target.length()<velocity.length() else 3.25
		velocity = velocity.move_toward(target,dt*accel)
	if pull:
		velocity = velocity.limit_length(pos.distance_to(pull.stance)/dt)
	elif guided() and path.size()==1:
		velocity = velocity.limit_length(pos.distance_to(path[0])/dt)
	# Collision recovery can move the capsule out of nearby upholstery.
	# That correction must never become momentum on the following step.
	var commanded_speed: float = velocity.length()
	body.velocity = velocity
	body.move_and_slide()
	body.position.y = 0.
	velocity = ((body.position-pos)/dt).limit_length(commanded_speed)
	if braking_duration>0. and velocity.length()+.008<commanded_speed:
		# A collision ends the coast along the blocked direction.
		braking_duration = 0.
		stop_offset = Vector3.ZERO
	if guided() or pull:
		wait = wait+dt if target.length()>.12 and velocity.length()<.04 else 0.
		if wait>.86:
			if pull:
				pull.reset()
			cancel()
			blocked = true
	pose(body.position,route,dt,target,align or guided() or pull!=null)
	if pull and pull.active and not pull.planted:
		pull.planted = moving<0 and velocity.length()<.01 and body.position.distance_to(pull.stance)<.008 and absf(angle_difference(heading,pull.side*PI*.5))<.014

func predict_turn(seconds: float) -> float:
	# Never plant a foot beyond the intended facing. On key release
	# predict only the angle remaining under angular braking.
	# A turn on the spot has less forward travel to carry the next
	# plant. Keep the toe closer to the body heading than on a bend.
	var advance: float = smoothstep(.04,.65,velocity.length())
	var seconds_left: float = minf(seconds*(.76+.24*advance),.25+.07*advance)
	var future: float = turn_rate*seconds_left
	if turn_goal*turn_rate<=0.:
		future = turn_rate*minf(seconds_left,.035+absf(turn_rate)/28.)
	elif absf(turn_goal)<absf(turn_rate):
		future = lerpf(turn_goal,turn_rate,.29)*seconds_left
	return clampf(future,-turn_limit,turn_limit)

func easy_stance(pos: Vector3, i: int) -> bool:
	var foot: Vector3 = (plants[i]-pos).rotated(Vector3.UP,-heading)
	var side: float = -1. if i==0 else 1.
	var width: float = (plants[1]-plants[0]).rotated(Vector3.UP,-heading).x
	# Measure the whole stance. A small lateral offset with both shoes
	# flat is comfortable even if one is closer to the centre than usual.
	return width>.136 and foot.x*side>.047 and foot.x*side<.158 and absf(foot.z-.018)<.137 and absf(angles[i]-heading)<.178

func pose(pos: Vector3, route: Route, dt: float, target: Vector3, align: bool) -> void:
	var speed: float = velocity.length()
	var rotating: bool = absf(turn_rate)>.055
	var turning: bool = rotating and absf(turn_goal)>.12
	if not align and moving<0 and speed<.035 and absf(turn_rate)<.53:
		# A glance or a tap needs only a small twist over planted feet.
		turning = false
	var travelling: bool = speed>(.15 if target.is_zero_approx() else .035) or turning
	var weight: float = clampf(maxf(speed,absf(turn_rate)*.24),0.,1.)
	strength = move_toward(strength,weight,dt*4.)
	var gaps: Vector2 = Vector2.ZERO
	for i: int in 2:
		gaps[i] = plants[i].distance_to(pos+stance(i,heading))+.084*absf(angles[i]-heading)
		# A relaxed stop can keep a stagger. Only the handle and sofa
		# require a precise stance. Leave a comfortable, flat foot alone.
		if not travelling and not align and easy_stance(pos,i):
			gaps[i] = 0.
	if moving<0 and (travelling or maxf(gaps.x,gaps.y)>.004):
		if not travelling:
			next = 0 if gaps.x>gaps.y else 1
		elif resting>.08 or steps==0:
			next = 0 if turn_rate>0. or velocity.rotated(Vector3.UP,-heading).x<-.1 else 1
			if steps>0 and not rotating and speed>.035:
				var lead: float = (plants[1]-plants[0]).dot(velocity.normalized())
				if absf(lead)>.065:
					next = 0 if lead>0. else 1
		moving = next
		next = 1-moving
		start = plants[moving]
		start_yaw = angles[moving]
		# Change cadence over several steps, then shorten the inside step
		# on bends. A small adjustment to the stance takes less time.
		rhythm = 1.+.022*sin(1.29*steps+.36)+.013*cos(.79*steps)
		var inside: float = turn_rate*(1. if moving==0 else -1.)
		duration = clampf((.604-.145*speed-.081*absf(turn_rate)-.012*inside)*rhythm,.258,.55)
		if steps==0 or resting>.08:
			# Transfer weight before the trailing knee reaches full extension.
			duration = minf(duration,.358)
		if not travelling:
			duration = lerpf(.20,.36,smoothstep(.012,.39,gaps[moving]))
		landing = start
		landing_yaw = start_yaw
		phase = 0.
		steps += 1
	route.clear()
	if moving<0:
		arm_swing = lerpf(arm_swing,0.,1.-exp(-dt*12.))
		route.swing = arm_swing
		resting += dt
		return
	resting = 0.
	route.active = true
	var previous_phase: float = phase
	var local: Vector3 = velocity.rotated(Vector3.UP,-heading)
	var pace: float = maxf(speed,minf(target.length(),speed+.62))
	var period: float = minf(duration,maxf(.258,(.604-.145*pace-.051*maxf(0.,pace-1.))*rhythm))
	# A sidestep closes the trailing foot instead of passing the lead
	# foot. Shorten that beat before the planted leg reaches its limit.
	if absf(local.x)>absf(local.z):
		period = minf(period,clampf(.197/absf(local.x),.237,.48))
	if rotating:
		var follow_step: float = maxf(0.,turn_rate*signf(moving-.5))
		var turn_seconds: float = lerpf(.43,.271,smoothstep(.32,2.85,absf(turn_rate)))
		# Take a little longer bringing the outside foot around. This
		# also gives the leg time to clear the opposite ankle.
		turn_seconds += .011*follow_step*(1.-smoothstep(.05,.57,speed))
		period = minf(period,turn_seconds)
	if speed<.3 and not rotating and target.is_zero_approx():
		period = minf(period,lerpf(.325,.43,smoothstep(.02,.30,landing.distance_to(start))))
	phase = minf(1.,phase+dt/period)
	var swing: float = Route.travel_fraction(phase)
	var arc: float = sin(PI*swing)
	var sign_x: float = -1. if moving==0 else 1.
	var across: Vector3 = (Vector3.RIGHT*sign_x).rotated(Vector3.UP,heading)
	# Predict the centre of the NEXT support interval. Stop tracking the
	# moving pelvis before contact so the heel never skates after landing.
	var horizon: float = period*(1.448-phase-.035*smoothstep(1.15,1.78,speed))
	var aim: float = heading+predict_turn(horizon)
	var end: Vector3 = pos+stance(moving,aim)
	var narrow: float = smoothstep(.04,.81,absf(local.z))*(1.-smoothstep(.3,2.6,absf(turn_rate)))
	end -= Vector3(sign_x*.032,0.,.017+sign_x*.025).rotated(Vector3.UP,aim)*narrow
	# Account for the rest of the acceleration while the foot is in
	# flight. Otherwise a brisk start leaves the first plant far behind.
	var travel: Vector3 = velocity
	var gain: float = target.length()-speed
	if gain>0. and not blocked:
		var ramp: float = minf(horizon,gain/3.25)
		var forward: float = smoothstep(.10,.6,-local.z)
		var follow: float = smoothstep(.60,.94,velocity.normalized().dot(target.normalized()))
		travel += velocity.normalized()*3.25*ramp*(1.-.5*ramp/horizon)*forward*follow
	if target.is_zero_approx() and not align:
		end += stop_offset
		# Leave the last heel slightly forward and the other behind.
		# A corrective step closes only the excess gap.
		var support: Vector3 = (plants[next]-pos-stop_offset).rotated(Vector3.UP,-aim)
		var stagger: float = clampf((.017-support.z)*.52,-.061,.061)
		end += Vector3(0.,0.,stagger-.017*sign_x).rotated(Vector3.UP,aim)*(1.-smoothstep(.1,.9,absf(turn_rate)))
	else:
		if align and target.length()<speed and gain<-.025:
			horizon = minf(horizon,.5*speed/2.35)
		end += travel.rotated(Vector3.UP,.45*(aim-heading)).limit_length(1.8)*horizon
	if steps==1 and local.z<-.08 and not target.is_zero_approx():
		# Give the heel room to roll through the first accelerating stride.
		end += velocity.normalized()*.030*smoothstep(.08,.64,-local.z)
	# Leave the next foot room to swing past this one. During a
	# turn the pelvis keeps rotating after the heel has landed.
	var next_axis: Vector3 = across.rotated(Vector3.UP,predict_turn(period*(1.32-phase)))
	var lock: float = 1.-smoothstep(.57,.835,phase)
	# While the sole is still on the floor the whole target is free to
	# change. Limit late retargets only once the foot is in flight.
	var steer: float = dt*lerpf(5.,1.35,smoothstep(.24,.59,phase))
	landing = end if phase<.25 else landing.move_toward(end,steer*lock)
	var settle: float = 1.-smoothstep(.50,.842,phase)
	landing_yaw = move_toward(landing_yaw,aim,dt*settle*5.8)
	if phase<.18:
		landing_yaw = aim
	if phase<Route.LAND:
		var gap: float = next_axis.dot(landing-plants[next])
		landing += next_axis*clampf(.148-gap,0.,dt*1.3)
		landing += across*maxf(0.,.145-across.dot(landing-plants[next]))
	var delta: Vector3 = landing-start
	var amplitude: float = smoothstep(.0,.39,delta.length())
	var pivot: float = smoothstep(.18,1.12,absf(landing_yaw-start_yaw))
	plants[moving] = start.lerp(landing,swing)+across*((.014*amplitude+.022*pivot)*arc)
	angles[moving] = lerpf(start_yaw,landing_yaw,smoothstep(Route.LEAVE_GROUND,.882,phase))
	for i: int in 2:
		route.feet[i] = plants[i]-pos
		route.headings[i] = angles[i]
	route.roll(moving,phase,delta.rotated(Vector3.UP,-landing_yaw),previous_phase<Route.LAND and phase>=Route.LAND,strength,absf(landing_yaw-start_yaw))
	route.drive = strength
	route.look = turn_lead
	var transfer: float = smoothstep(0.,.17,phase)*(1.-smoothstep(.67,1.,phase))
	var placement: float = maxf(smoothstep(.01,.23,delta.length()),pivot)
	route.pulse = maxf(strength,placement*maxf(arc,transfer))
	route.load = -sign_x*sin(PI*(phase+.135))*(.60+.17*amplitude+.48*pivot)
	route.lift = (-.005-.0075*cos(TAU*(phase-.054)))*route.pulse
	# Follow the actual lead leg. A pivot or a crossover into a sidestep
	# should not make the wrists pump like a full stride.
	var spread: float = (plants[1]-plants[0]).rotated(Vector3.UP,-heading).z
	var opposition: float = clampf(spread/.425,-1.,1.)
	var direction: float = clampf(-local.z/.62,-1.,1.)
	# Start the shoulder before heel strike so a trailing elbow and wrist
	# reach the ends of their arcs as the opposite shoe takes the load.
	var anticipation: float = clampf(.062/period,.095,.22)
	var pendulum: float = sign_x*cos(PI*(phase+anticipation))*direction
	var counter: float = lerpf(opposition,pendulum,.72)*(.52+.48*strength)
	counter += .145*sign_x*pivot*sin(PI*phase)*(1.-absf(direction))
	arm_swing = lerpf(arm_swing,counter,1.-exp(-dt*22.))
	route.swing = arm_swing
	if phase>=1.:
		moving = -1
