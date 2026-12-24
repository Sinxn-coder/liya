extends RefCounted
## A short route in room space. Each footprint records its own location
## and heading. The pelvis keeps travelling during double support.
const OUT: float = .045
const ARRIVE: float = 1.246
const LEAVE: float = 2.56
const HOME: float = 3.61
var destination: Vector3
var rack_yaw: float
var entry: float
var mirror: float
var exit: float
var outward_steps: int
var home_steps: int
var out_seconds: float
var home_seconds: float
var corner: Vector3
var pivot_steps: int
var distance: float
var bend: float
var offset: Vector3
var yaw: float
var look: float
var feet: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var headings: Array[float] = [0.,0.]
var pitch: Vector2
var pulse: float
var load: float
var lift: float
var swing: float
var returning: bool
var active: bool
var outbound: PackedVector3Array
var inbound: PackedVector3Array
var aisle: Curve3D
var stop_at_pull: bool = false
var stride_scale: float = 1.
var drive: float = 0.
var touchdown: int = -1
var impact: float = 0.
var stride_length: float = 0.
var previous_beat: float = 0.
var entry_beats: int = 0
var first_heading: float = 0.
var compression: float = 0.
var descent: float = 0.

func plan(delta: Vector3, facing: float, front: float) -> void:
	entry_beats = 0
	aisle = null
	stop_at_pull = false
	destination = delta
	distance = delta.length()
	rack_yaw = facing
	mirror = front
	entry = facing+angle_difference(facing,atan2(-delta.x,-delta.z))
	outward_steps = maxi(3,ceili(distance/.409)+1)
	out_seconds = .373*outward_steps+.086
	# Back clear of the rail before opening the leading hip on the turn.
	# The closest tops only need two short backward strides and a close.
	pivot_steps = 0 if distance<.83 else 2
	corner = delta+Vector3.BACK.rotated(Vector3.UP,facing)*(.215 if pivot_steps else 0.)
	var course: float = atan2(corner.x,corner.z)
	exit = facing+angle_difference(facing,course)
	if facing>1. and delta.x>-.28:
		# The ottoman is on the east side of the bridal rail.
		exit = course
	if not pivot_steps:
		exit = entry
	home_steps = pivot_steps+maxi(3,ceili(corner.length()/.387)+1)
	home_seconds = .395*(home_steps-pivot_steps)+.316*pivot_steps+.064
	bend = clampf(.067*distance,.025,.096)
	outbound = footprints(false,outward_steps)
	inbound = footprints(true,home_steps)
	clear()

func to_seat(origin: Vector3, mark: Vector3, facing: float, through_door: bool, speed: float, balance: float, stop: bool = false, bedside: bool = false) -> void:
	# Face the gap between the jambs, arc around the bed and approach
	# from beside the cushion. Reserve the final two contacts for turning.
	aisle = Curve3D.new()
	entry_beats = 0
	stop_at_pull = stop
	previous_beat = 0.
	aisle.bake_interval = .018
	destination = mark-origin
	# Sample the initial weight shift once. A brisk walk takes a wider
	# bend, but the doorway and the final stance stay fixed.
	var arc: float = clampf(.073*balance+.09*(speed-1.),-.104,.119)
	if stop:
		aisle.add_point(Vector3.ZERO,Vector3.ZERO,Vector3(-.46,0.,-.11))
		aisle.add_point(destination,Vector3.RIGHT*.44)
		entry = facing
	elif bedside:
		entry = facing
		aisle.add_point(Vector3.ZERO)
		if through_door:
			aisle.add_point(Vector3(2.39,0.,-1.30)-origin,Vector3.RIGHT*.23,Vector3.LEFT*.54)
			aisle.add_point(Vector3(1.02,0.,-1.16+arc)-origin,Vector3.RIGHT*.37,Vector3.LEFT*.35)
		elif origin.z>-.23:
			if origin.x<-.32:
				aisle.add_point(Vector3(.24,0.,.13)-origin,Vector3(-.42,0.,.09),Vector3(.23,0.,-.05))
			aisle.add_point(Vector3(.36,0.,-.55)-origin,Vector3(.03,0.,.27),Vector3(-.03,0.,-.22))
		# A short return should not turn into a loop around the mark.
		var handle: float = minf(.20,destination.length()*.30)
		aisle.add_point(destination,Vector3(.8,0.,.6)*handle)
	elif through_door:
		var room: float = clampf((origin.x-2.39)/1.86,.10,1.)
		aisle.add_point(Vector3.ZERO,Vector3.ZERO,Vector3(-.53,0.,-.11+.56*arc)*room)
		aisle.add_point(Vector3(2.39,0.,-1.30)-origin,Vector3.RIGHT*.66*room,Vector3.LEFT*.67)
		aisle.add_point(Vector3(1.18,0.,-.90+.72*arc)-origin,Vector3(.39,0.,-.34),Vector3(-.44,0.,.38))
		aisle.add_point(Vector3(.34+arc,0.,.17+.53*arc)-origin,Vector3(.31,0.,-.415),Vector3(-.35,0.,.47))
		entry = facing
	else:
		var start: Vector3 = Vector3(-.29,0.,.28)
		aisle.add_point(Vector3.ZERO,Vector3.ZERO,start)
		entry = atan2(-start.x,-start.z)
	if not stop and not bedside:
		aisle.add_point(destination+Vector3(.52,0.,-.30+.60*arc),Vector3(.30,0.,-.124),Vector3(-.27,0.,.112))
		aisle.add_point(destination,Vector3(.055,0.,-.122))
	distance = aisle.get_baked_length()
	rack_yaw = PI*.5 if stop else (-PI*.5 if bedside else 0.)
	stride_scale = clampf(sqrt(speed),.74,1.08)
	var step_length: float = .395 if stop else .45
	outward_steps = ceili(distance/(step_length*stride_scale))+(1 if stop else 2)
	if bedside and not stop:
		outward_steps = maxi(5,outward_steps+1)
		# Unwrap the turn once, including the planted foot angles stored
		# in the route. A turn through PI must not change direction as
		# the tangent moves to the other side of the bedroom.
		var tangent: Vector3 = aisle.sample_baked(minf(.12,distance*.34),true)
		first_heading = rack_yaw+angle_difference(rack_yaw,atan2(-tangent.x,-tangent.z))
		entry = first_heading+angle_difference(first_heading,facing)
		entry_beats = maxi(0,ceili((absf(entry-first_heading)-.85)/.74))
		outward_steps += entry_beats
	elif stop:
		entry = rack_yaw+angle_difference(rack_yaw,facing)
	out_seconds = step_length*outward_steps*stride_scale+.07
	outbound = footprints(false,outward_steps)
	clear()

func clear() -> void:
	active = false
	touchdown = -1
	impact = 0.
	compression = 0.
	descent = 0.
	offset = Vector3.ZERO
	pitch = Vector2.ZERO
	look = 0.
	pulse = 0.
	load = 0.
	swing = 0.
	lift = 0.
	drive = 0.

# Roll around the rubber contact patch before takeoff and after landing.
# The airborne ankle clears the floor less at mid-swing as the toe levels.
const LEAVE_GROUND: float = .112
const LAND: float = .922

static func travel_fraction(phase: float) -> float:
	# Spread travel over more of the free interval at a brisk pace,
	# keeping zero horizontal velocity at toe-off and heel strike.
	var u: float = clampf((phase-LEAVE_GROUND)/(LAND-LEAVE_GROUND),0.,1.)
	var arch: float = u*(1.-u)
	return u*u*(3.-2.*u)+arch*arch*(.72*(1.-2.*u)-1.38*u*u)

# Roll over a fixed heel, then the ball of the sandal. Measure the
# distance in the planted foot's frame so the rocker continues through
# the change of support, including when a step is shortened or reversed.
func ground_pitch(i: int) -> float:
	var behind: float = (feet[i]-offset).rotated(Vector3.UP,-headings[i]).z
	var heel: float = .184*smoothstep(.073,.254,-behind)
	var toe: float = .402*smoothstep(.125,.44,behind)
	return heel-toe

func roll(i: int, phase: float, stride: Vector3, landed: bool, energy: float, turn: float = 0.) -> void:
	var distance_m: float = stride.length()
	var direction: float = clampf(-stride.z/maxf(.145,distance_m),-1.,1.)
	var reach: float = smoothstep(.035,.88,distance_m)
	var drive_off: float = 1.-smoothstep(.256,.625,phase)
	var brake: float = smoothstep(.51,.808,phase)
	var arc: float = sin(PI*travel_fraction(phase))
	var lift_scale: float = .25+.75*smoothstep(.006,.25,distance_m)
	# A foot turning out can travel only centimetres while its toe sweeps
	# a large arc. Lift that shoe clear before changing its heading.
	var pivot: float = smoothstep(.072,.86,turn)
	var side: float = smoothstep(.07,.36,absf(stride.x))*(1.-absf(direction))
	lift_scale = maxf(lift_scale,.92*pivot)
	var fore: float = maxf(0.,direction)
	var back: float = maxf(0.,-direction)
	var swing_pitch: float = ((.16*back-.385*fore)*drive_off+(.16*fore-.223*back)*brake)*(.22+.78*reach)
	swing_pitch += (.105*brake-.137*drive_off)*maxf(side,pivot)*(1.-.7*absf(direction))
	var free: float = smoothstep(.048,.273,phase)*(1.-smoothstep(.72,LAND,phase))
	pitch[1-i] = ground_pitch(1-i)
	pitch[i] = lerpf(ground_pitch(i),swing_pitch,free)
	# Let the toes skim past the planted sandal, then lift the front
	# of the foot for the heel strike. Retain clearance over the sill.
	var passing: float = smoothstep(.30,.536,phase)*(1.-smoothstep(.536,.78,phase))
	var clearance: float = .017+.015*reach+.008*absf(direction)+.012*cos(PI*phase)
	clearance += (.003*sin(phase*PI*2.)+.002*float(i))*reach
	clearance += .012*pivot+.006*side
	feet[i].y = arc*lift_scale*(clearance-.012*passing*fore*reach)
	# Absorb weight after contact, then extend the stance leg as the
	# other foot passes it. Avoid a second dip at the handoff.
	compression = energy*(.001+.0055*sin(PI*smoothstep(.0,.46,phase)))
	# Lower the centre of mass gradually before contact. Use actual
	# spacing at double support so both steps agree on the height.
	var heading: float = lerp_angle(headings[0],headings[1],.5)
	var span: float = absf((feet[1]-feet[0]).rotated(Vector3.UP,-heading).z)
	var airborne: float = smoothstep(.02,.39,phase)*(1.-smoothstep(.73,.985,phase))
	span = lerpf(span,.5*absf(stride.z),airborne)
	# Keep some knee extension for heel contact, especially on the raised
	# rug edge. The bend follows as the new support takes the load.
	var dip: float = lerpf(.071,.117,smoothstep(.46,.56,span))*span*span
	descent = minf(.045,dip)*(.5+.5*cos(TAU*(phase+.088)))
	if landed and distance_m>.052:
		touchdown = i
		stride_length = distance_m
		impact = (.32+.68*reach)*(.48+.52*energy)

static func pivot_z(angle: float) -> float:
	return -.145 if angle<0. else .053

func ankle_offset(i: int, depth: float) -> Vector3:
	var angle: float = pitch[i]
	# The indoor sandal is rigid. Hold its rounded nose or heel still
	# while the ankle travels over it, including when walking backwards.
	var pivot: Vector3 = Vector3(0.,-depth,pivot_z(angle))
	var correction: Vector3 = pivot-Basis(Vector3.RIGHT,angle)*pivot
	return correction.rotated(Vector3.UP,headings[i]+(.10 if i==0 else -.10))

func pace(time: float) -> float:
	if time>=OUT and time<ARRIVE:
		return (ARRIVE-OUT)/out_seconds
	if time>=LEAVE and time<HOME:
		return (HOME-LEAVE)/home_seconds
	return 1.

func progress(t: float, count: int) -> float:
	# Smooth acceleration and braking, continuous velocity between them.
	var edge: float = 1.52 if aisle else .93
	var brake: float = 3.46 if aisle and not stop_at_pull else edge
	var span: float = count-.5*(edge+brake)
	var x: float = clampf(t,0.,float(count))
	var remaining: float = count-x
	var u: float
	if x<edge:
		u = x*x/(2.*edge*span)
	elif remaining<brake:
		u = 1.-remaining*remaining/(2.*brake*span)
	else:
		u = (x-.5*edge)/span
	if aisle and distance>4.:
		# Shorter strides at the door and in the bend. Redistribute the
		# distance on the clear parts of the same continuous path.
		u += .003*sin(TAU*u*2.)+.002*sin(TAU*u*3.)
		# Finish most of the travel before pivoting across the seat.
		# Otherwise the outer foot has to lunge sideways past the hip.
		u += .34*u*u*(1.-u)
	return u

func path(t: float) -> Vector3:
	var start: Vector3 = corner if returning else Vector3.ZERO
	var finish: Vector3 = Vector3.ZERO if returning else destination
	var turns: int = pivot_steps if returning else 0
	var count: int = home_steps if returning else outward_steps
	if turns>0 and t<turns:
		return destination.lerp(corner,smoothstep(0.,float(turns),t))
	var start_beats: int = turns if returning else entry_beats
	var u: float = progress(t-start_beats,count-start_beats)
	if aisle and not returning:
		return aisle.sample_baked(distance*u,true)
	var arc: Vector3 = Vector3(-1. if rack_yaw>1. else 1.,0.,0.)
	return start.lerp(finish,u)+arc*(bend*sin(PI*u)*sin(PI*u))

func direction(t: float) -> float:
	if not returning:
		if stop_at_pull:
			return lerpf(entry,rack_yaw,smoothstep(0.,outward_steps-1.3,t))
		var turn: float = smoothstep(outward_steps-2.29,outward_steps-.24,t)
		if aisle:
			# Behind the hips the curve points towards the seat. The body
			# turns outwards while taking those steps, then stays planted.
			var aim: float = clampf(t,float(entry_beats),outward_steps-3.12)
			var forward: Vector3 = path(aim+.42)-path(aim-.42)
			var heading: float = atan2(-forward.x,-forward.z)
			if not is_zero_approx(rack_yaw):
				heading = first_heading+angle_difference(first_heading,heading)
				heading = lerpf(entry,heading,smoothstep(.0,entry_beats+1.54,t))
				return lerpf(heading,rack_yaw,smoothstep(outward_steps-3.14,outward_steps-.3,t))
			heading = lerpf(entry,heading,smoothstep(.0,1.82,t))
			return heading*(1.-smoothstep(outward_steps-3.59,outward_steps-.32,t))
		return lerpf(entry,rack_yaw,turn)
	var open: float = smoothstep(.04,3.56 if pivot_steps else 1.92,t)
	var face_mirror: float = smoothstep(home_steps-1.83,home_steps,t)
	var finish: float = clampf(angle_difference(exit,mirror),-.76,.76)
	return lerpf(rack_yaw,exit,open)+finish*face_mirror

func contact(index: int, side: int) -> Vector3:
	var count: int = home_steps if returning else outward_steps
	var beat: float = 0. if index<0 else (float(count) if index>=count-2 else index+(1.453 if aisle else 1.49))
	if aisle and not stop_at_pull and index>=0:
		# Bring the feet under the body during the cross-room turn. The
		# inner step should not reach sideways to the final facing pose.
		if index==count-4:
			beat += .12
		elif index==count-3:
			beat -= .22
	var centre: Vector3 = path(beat)
	var s: float = -1. if side==0 else 1.
	var travel: float = smoothstep(0.,1.6,beat)*(1.-smoothstep(count-1.55,count,beat))
	var half_width: float = lerpf(.107,.078,travel)
	var stagger: float = lerpf(.025,.006,travel)
	var turn: float = direction(beat)
	if returning and pivot_steps and index in [0,1]:
		turn = lerpf(rack_yaw,exit,.31 if index==0 else .58)
		half_width = .114
	return centre+Vector3(s*half_width,turn,s*stagger+.017).rotated(Vector3.UP,turn)

func first_foot() -> int:
	if aisle:
		return 1-outward_steps%2
	var opening: float = exit-rack_yaw if returning else rack_yaw-entry
	return 0 if opening>=0. else 1

func footprints(back: bool, count: int) -> PackedVector3Array:
	# Check both feet in the pelvis frame throughout each turn. Spread
	# only future landings, never drag a sole that's already on the floor.
	returning = back
	var first: int = first_foot()
	var points: PackedVector3Array = PackedVector3Array()
	for k: int in range(-2,count):
		points.append(contact(k,(k+2+first)%2))
	for iteration: int in 8:
		var stable: bool = true
		for i: int in count:
			var sign_x: float = -1. if (first+i)%2==0 else 1.
			for j: int in 13:
				var phase: float = j/12.
				var across: Vector3 = (Vector3.RIGHT*sign_x).rotated(Vector3.UP,direction(i+phase))
				var mix: float = travel_fraction(phase) if aisle else smoothstep(.047,.948,phase)
				var gap: float = across.dot(points[i].lerp(points[i+2],mix)-points[i+1])
				if gap>=.133:
					continue
				var w: Vector3 = Vector3(1.-mix,-1.,mix)
				for k: int in 3:
					if i+k<2 or i+k>=count:
						w[k] = 0.
				var correction: Vector3 = across*((.134-gap)/maxf(.15,w.length_squared()))
				for k: int in 3:
					points[i+k] += w[k]*correction
				stable = false
		if stable:
			break
	return points

func sample(time: float) -> void:
	clear()
	returning = time>=LEAVE
	if time<OUT or time>HOME:
		return
	if time>=ARRIVE and not returning:
		offset = destination
		return
	active = true
	var count: int = home_steps if returning else outward_steps
	var u: float = (time-LEAVE)/(HOME-LEAVE) if returning else (time-OUT)/(ARRIVE-OUT)
	var beat: float = minf(u*count,float(count))
	if aisle:
		# Small changes in cadence are continuous across heel strikes.
		beat += .076*sin(TAU*u*2.)-.048*sin(TAU*u*3.)
	var index: int = mini(count-1,floori(beat))
	var phase: float = beat-index
	var free: int = (first_foot()+index)%2
	var side: float = -1. if free==0 else 1.
	offset = path(beat)
	yaw = direction(beat)
	look = clampf(direction(beat+.81)-yaw,-.68,.68)
	var points: PackedVector3Array = inbound if returning else outbound
	var from: Vector3 = points[index]
	var to: Vector3 = points[index+2]
	var support: Vector3 = points[index+1]
	# A brief double support allows the new sole to load before toe-off.
	var pass_foot: float = travel_fraction(phase) if aisle else smoothstep(.047,.948,phase)
	var arc: float = sin(PI*pass_foot)
	var foot: Vector3 = from.lerp(to,pass_foot)
	var stride: float = Vector2(to.x-from.x,to.z-from.z).length()
	var length_scale: float = smoothstep(.06,.68,stride)
	foot += Vector3(.018*side,0.,0.).rotated(Vector3.UP,yaw)*arc
	headings[free] = lerpf(from.y,to.y,smoothstep(LEAVE_GROUND,.882,phase)) if aisle else foot.y
	headings[1-free] = support.y
	foot.y = arc*(.041+.021*length_scale+.007*cos(PI*pass_foot))
	support.y = 0.
	feet[free] = foot
	feet[1-free] = support
	pitch[free] = arc*(-.038-.22*cos(PI*pass_foot))*(.55+.45*length_scale)
	if returning and not pivot_steps:
		pitch[free] *= -.62
	pulse = smoothstep(0.,.73,beat)*(1.-smoothstep(count-.85,count,beat))
	load = -side*sin(PI*(phase+.14))*pulse
	lift = (.017*arc-.011)*pulse
	swing = side*cos(PI*phase)*pulse*(.59+.41*length_scale)
	if aisle:
		drive = smoothstep(0.,1.55,beat)*smoothstep(.26,3.55,count-beat)
		var delta: Vector3 = Vector3(to.x-from.x,0.,to.z-from.z).rotated(Vector3.UP,-yaw)
		roll(free,phase,delta,previous_beat<index+LAND and beat>=index+LAND,drive,absf(to.y-from.y))
		previous_beat = beat
		load *= .84
		lift = (-.006-.009*cos(TAU*(phase-.055)))*pulse*(.34+.66*drive)
		var travel_z: float = clampf(-delta.z/.54,-1.,1.)
		var spread: float = (feet[1]-feet[0]).rotated(Vector3.UP,-yaw).z
		var rhythm: float = side*cos(PI*(phase+.06))*travel_z
		swing = lerpf(clampf(spread/.425,-1.,1.),rhythm,.72)*drive*minf(stride_scale,1.06)
