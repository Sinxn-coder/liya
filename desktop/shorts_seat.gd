extends RefCounted
## Wardrobe-local footprints, seated posture and hand contacts. The clock
## runs from the mirror to the seated handoff and back in the other order.
const HOME: Vector3 = Vector3(4.25,0.,-1.16)
const SEAT: Vector3 = Vector3(4.65,.465,-.10)
const STANCE: Vector3 = Vector3(.40,0.,.566)
const AISLE: Vector3 = Vector3(-.056,0.,-.422)
const TAKE: float = 1.88
const SEATED: float = 5.18
const START: float = 6.56
const FOLD: float = 5.89
const HANDOFF: float = START+FOLD
const TURN: float = HANDOFF+1.15
const EMPTY: float = 2.84
var clock: float = 0.
var trip: float = 0.
var time: float = 0.
var swapping: bool = false
var putting_on: bool = false
var seated: float = 0.
var unload: float = 0.
var tilt: float = 0.
var bend: float = 0.
var crouch: float = 0.
var gaze: float = 0.
var balance: float = 0.
var centre: Vector3
var empty_handed: bool = false
var places: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var stride: Vector2

func reset_clock() -> void:
	clock = HANDOFF+SEATED if putting_on else (0. if swapping else EMPTY)

func at(a: float, b: float) -> float:
	return smoothstep(a,b,time)

func lift(side: int) -> float:
	var t: float = time-1.12*side
	return smoothstep(2.41,2.84,t)*(1.-smoothstep(3.04,3.46,t))

func cleared(side: int) -> float:
	var t: float = time-1.12*side
	return smoothstep(2.81,3.24,t)

func tick(dt: float) -> bool:
	var before: bool = putting_on
	var rate: float = 1.-.13*at(2.1,2.52)*(1.-at(4.6,4.9)) if putting_on else 1.
	clock += (-dt if putting_on else dt)*rate
	if swapping and clock>=TURN:
		clock = TURN
		putting_on = true
	time = clampf(clock-START,0.,FOLD)
	empty_handed = not swapping and clock<START
	trip = minf(SEATED,clock) if swapping else SEATED-maxf(0.,clock-HANDOFF)
	return before!=putting_on

func done() -> bool:
	return clock<=(0. if swapping else EMPTY) if putting_on else clock>=HANDOFF+SEATED

func footsteps(a: Vector3, b: Vector3, t: float, count: int) -> void:
	# Alternate planted feet. Close the last half stride before sitting.
	var beat: float = clampf(t,0.,1.)*count
	var n: int = mini(count-1,floori(beat))
	var phase: float = beat-n
	var first: int = 1 if b.x>a.x else 0
	var moving: int = (n+first)%2
	var swing: float = smoothstep(.035,.965,phase)
	stride = Vector2.ZERO
	stride[moving] = sin(PI*swing)
	for side: int in 2:
		var progress: float = float(n)/(count-1)
		if side==moving:
			progress = lerpf(maxf(0.,float(n-1)/(count-1)),minf(1.,float(n+1)/(count-1)),swing)
		places[side] = a.lerp(b,progress)
		places[side].y = .049*stride[side]
	# Keep the pelvis moving through double support, even while the
	# grounded feet have zero velocity. Ease the first and last step.
	var progress_body: float = beat-.5
	if beat<1.:
		progress_body = .5*beat*beat
	elif beat>count-1:
		progress_body = count-1.-.5*(count-beat)*(count-beat)
	centre = a.lerp(b,progress_body/(count-1))
	centre.y = .007*pow(sin(PI*phase),2.)
	balance = (.029 if moving==0 else -.029)*sin(PI*phase)

func pose(shelf: Vector3) -> void:
	# Approach the extra left column with the feet. Keep the same seated
	# anchor for both trips, even if the return cubby is in another column.
	var offset: float = minf(0.,shelf.x-4.063)
	var aisle: Vector3 = AISLE+Vector3.RIGHT*offset
	if empty_handed:
		footsteps(Vector3.ZERO,STANCE,(clock-EMPTY)/1.46,4)
	elif trip<2.44:
		footsteps(Vector3.ZERO,aisle,(trip-.10)/.84,4 if offset<-.1 else 2)
	else:
		footsteps(aisle,STANCE,(trip-2.44)/1.96,8 if offset<-.1 else 6)
	var sit: float = (clock if empty_handed else trip)-4.29
	seated = smoothstep(.02,.87,sit)
	var hinge: float = smoothstep(-.12,.47,sit)*(1.-smoothstep(.53,.92,sit))
	# Lift just enough to pass the back of the elastic, then settle again.
	unload = at(.43,1.09)*(1.-at(1.16,1.83))
	var thread: float = at(1.58,2.43)*(1.-at(4.84,5.75))
	var reach: float = smoothstep(.88,1.65,trip)*(1.-smoothstep(2.,2.63,trip))
	crouch = (.314-.79*(shelf.y-.616))*reach
	var change_side: float = lift(1)-lift(0)
	tilt = balance+.44*(shelf.x-offset-4.194)*reach+.007*change_side
	bend = .56*hinge+.17*seated+.51*unload+.82*thread+1.04*reach
	bend -= .182*(lift(0)+lift(1))
	gaze = smoothstep(.35,1.25,trip) if not empty_handed else seated

func travel() -> Vector3:
	return centre

func seat_hip() -> Vector3:
	return SEAT-HOME-STANCE+Vector3(tilt,.105+.174*unload,-.113-.167*unload)

# Extend a foot, leave its shoe on the rug, then draw the heel back.
# A one-way change finishes with the folded shorts in both hands.
func shoe_time(side: int) -> float:
	var t: float = clock-SEATED
	if not swapping:
		t = minf(t,HANDOFF-clock)
	return clampf(t-.625*side,0.,.625)

func barefoot(side: int) -> float:
	return smoothstep(.39,.615,shoe_time(side))

func heel_pitch(side: int) -> float:
	var t: float = shoe_time(side)
	return -.195*smoothstep(.265,.368,t)*(1.-smoothstep(.398,.556,t))

func remove_shoe(side: int) -> Vector3:
	var t: float = shoe_time(side)
	var reach: float = smoothstep(.0,.225,t)
	var withdraw: float = smoothstep(.285,.59,t)
	var glide: float = sin(PI*reach)
	var heel: float = smoothstep(.263,.39,t)*(1.-smoothstep(.427,.615,t))
	return Vector3((-.05 if side==0 else .05)*(reach-withdraw),.022*glide+.066*heel,-.174*(reach-withdraw))

func foot(side: int) -> Vector3:
	var s: float = -1. if side==0 else 1.
	var up: float = lift(side)
	# When leaving with a folded pair, the slide back into each shoe
	# already closes the stance. Never shift the supporting foot too.
	var start: float = 4.68+.32*side
	var step: float = at(start,start+.30) if swapping else 1.-barefoot(side)
	var tuck: float = cleared(side)*(1.-step)
	# Lead with the toe, then draw the heel through. Bringing the ankle
	# straight up drives the bent knee into the torso and sweater sleeve.
	var toe: float = up*(1.-.115*cleared(side))
	var delta: Vector3 = Vector3(s*.012*up,.218*up,(-.256-.025*s)*toe+.044*tuck)
	if swapping:
		delta.y += .025*sin(PI*step)
	return places[side]-travel()+delta+remove_shoe(side)

func arm_weight(side: int) -> float:
	if empty_handed:
		return smoothstep(4.12+.07*side,5.18,clock)
	return smoothstep(.63+.075*side,1.45,trip)

func pickup() -> float:
	return smoothstep(1.52,TAKE,trip)

func side_reach() -> float:
	if not swapping:
		return 0.
	return smoothstep(SEATED,5.94,clock)*(1.-smoothstep(6.04,START,clock))+smoothstep(HANDOFF,TURN-.47,clock)*(1.-smoothstep(TURN-.35,TURN,clock))

func holder() -> int:
	var right: bool = (clock<HANDOFF)!=putting_on
	return 1 if right else 0

func pinch(side: int) -> float:
	var elastic: float = smoothstep(.26,.61,time-.076*side)
	if clock>=HANDOFF:
		if not swapping:
			return pickup()
		return 1.-smoothstep(TURN-(.39 if side==holder() else .91),TURN-(.13 if side==holder() else .60),clock)
	if clock>=START or empty_handed:
		return elastic
	var release: float = smoothstep(5.91,6.20,clock) if side==holder() else smoothstep(5.23,5.59,clock)
	return pickup()*(1.-release)

func wrist_down() -> float:
	if clock<START:
		return smoothstep(5.32,6.41,clock) if swapping else 1.
	return 1.-.70*at(4.39,5.84)

func rest_hand(side: int) -> Vector3:
	var s: float = -1. if side==0 else 1.
	return Vector3(s*.244,.718,.124)

func stage(side: int) -> Vector3:
	return SEAT-HOME-STANCE+Vector3(-.218 if side==0 else .218,.028,-.064)

func folded_hand(side: int, shelf: Vector3) -> Vector3:
	var s: float = -1. if side==0 else 1.
	var reach: Vector3 = shelf+Vector3(s*.082,.015,.078)
	reach.z += .175*(1.-smoothstep(1.26,1.83,trip))+.21*smoothstep(1.92,2.35,trip)
	var chest: Vector3 = Vector3(s*.096,1.064+.011*balance,-.306)
	chest += Vector3(.26*balance,.008*(stride.x+stride.y),-.022*stride[side])
	var ready: Vector3 = Vector3(s*.25,.885,-.153)
	var hold: Vector3 = ready.lerp(reach,smoothstep(.86,1.76,trip))
	hold = hold.lerp(chest,smoothstep(2.02,2.62,trip))
	hold = hold.lerp(Vector3(s*.096,.735,.026),seated)
	if not swapping:
		return hold
	var stage_time: float = clock-SEATED if clock<HANDOFF else clock-HANDOFF
	var away: float = smoothstep(.08,.79,stage_time)
	if side!=holder():
		return hold.lerp(rest_hand(side),smoothstep(.04,.57,stage_time))
	var on_seat: Vector3 = stage(side)+Vector3(-s*.037,.025,-.043)
	hold = hold.lerp(on_seat,away)
	hold.x += s*.105*sin(PI*away)
	hold.y += .042*sin(PI*away)
	var clear: float = smoothstep(.88,1.35 if clock<HANDOFF else 1.15,stage_time)
	return hold.lerp(rest_hand(side),clear)

func hand(side: int, pelvis: Vector3, knee: Vector3, shelf: Vector3) -> Vector3:
	if (clock<START and not empty_handed) or clock>=HANDOFF:
		return folded_hand(side,shelf)
	var s: float = -1. if side==0 else 1.
	var t: float = time-.071*side
	var waist: Vector3 = pelvis+Vector3(s*.159,.042,-.062)
	var p: Vector3 = rest_hand(side).lerp(waist,smoothstep(0.,.43,t))
	p = p.lerp(pelvis+Vector3(s*.196,-.067,-.126),smoothstep(.61,1.32,t))
	p = p.lerp(knee+Vector3(s*.111,.056,.028),smoothstep(1.28,1.92,t))
	var up: float = lift(side)
	var free: float = cleared(side)
	var cuff: Vector3 = Vector3(s*(.219-.028*free),.467+.035*up+.052*free,-.024-.141*free-.089*up*(1.-free))
	cuff.y += .038*lift(1-side)
	p = p.lerp(cuff,smoothstep(1.87,2.55,t))
	return p.lerp(Vector3(s*.096,.735,.026),smoothstep(4.62,5.87,t))
