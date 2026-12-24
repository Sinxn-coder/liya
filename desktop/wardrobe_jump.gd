extends RefCounted
## A two-foot jump in place. Heights and times are metres and seconds.
const GRAVITY: float = 9.81
const SPEED: float = 1.80
const LOAD: float = .20
const TAKEOFF: float = .32
const TOUCH: float = TAKEOFF+2.*SPEED/GRAVITY
const RECOVER: float = TOUCH+.108
const END: float = RECOVER+.34
const PUSH: float = .030
var pending: bool = false
var clock: float = -1.
var rise: float = 0.
var air: float = 0.
var tuck: float = 0.
var pitch: float = 0.
var bend: float = 0.
var backswing: float = 0.
var reach: float = 0.
var camera: float = 0.

func active() -> bool:
	return clock>=0.

func compliance() -> float:
	# Blend the jump response in during loading, then recover normal support
	# as the knees straighten. This changes the spring, never the pose.
	return smoothstep(0.,LOAD*.5,clock)*(1.-smoothstep(RECOVER+.24,END,clock))

func reset() -> void:
	pending = false
	clock = -1.
	rise = 0.
	air = 0.
	tuck = 0.
	pitch = 0.
	bend = 0.
	backswing = 0.
	reach = 0.
	camera = 0.

func advance(dt: float, planted: bool) -> void:
	if pending and planted:
		pending = false
		clock = 0.
	if not active():
		return
	clock += dt
	if clock>=END:
		reset()
		return
	# Match the impulse and landing velocities to the ballistic arc.
	var t: float = clampf(clock-TAKEOFF,0.,TOUCH-TAKEOFF)
	air = maxf(0.,t*(SPEED-.5*GRAVITY*t))
	tuck = sin(PI*t/(TOUCH-TAKEOFF))**2
	var depth: float = .5*SPEED*(TAKEOFF-LOAD)-PUSH
	var compression: float = .5*SPEED*(RECOVER-TOUCH)-PUSH
	if clock<LOAD:
		rise = -depth*smoothstep(0.,LOAD,clock)
	elif clock<TAKEOFF:
		rise = -depth+(depth+PUSH)*((clock-LOAD)/(TAKEOFF-LOAD))**2
	elif clock<TOUCH:
		rise = PUSH+air
	elif clock<RECOVER:
		rise = -compression+(PUSH+compression)*((RECOVER-clock)/(RECOVER-TOUCH))**2
	else:
		rise = -compression*(1.-smoothstep(RECOVER,END,clock))
	bend = maxf(0.,-rise/depth)
	var roll: float = smoothstep(TAKEOFF-.054,TAKEOFF,clock)*(1.-smoothstep(TOUCH,TOUCH+.061,clock))
	pitch = .205*roll+.103*tuck
	backswing = smoothstep(0.,.18,clock)*(1.-smoothstep(.18,.312,clock))
	reach = smoothstep(.185,.43,clock)*(1.-smoothstep(.515,.855,clock))
	camera = .107*smoothstep(.23,.504,clock)*(1.-smoothstep(.504,.78,clock))

func foot_offset(side: float, height: float) -> Vector3:
	# Rotate around the toe contact before takeoff and as the shoe lands.
	var pivot: Vector3 = Vector3(0.,-height,-.176)
	var roll: Vector3 = pivot-pivot.rotated(Vector3.RIGHT,-pitch)
	return roll+Vector3(side*.007*tuck,air+(.041+.006*side)*tuck,.058*tuck)
