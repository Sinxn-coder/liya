extends RefCounted
## A single pull includes anticipation, closing on the binding, carrying
## the load and opening the fingers. Each hand has its own sewn-in source
## point, measured on the turned edge of the actual bed model.
const Linen = preload("res://bed_linen.gd")
const END: float = 3.46
var reach: Vector2
var pinch: Vector2
var source: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var goals: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var pads: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var current: float = 0.
var start: float = 0.
var target: float = 0.
var clock: float = 0.
var active: bool = false
var lean: float = 0.
var lifted: float = 0.
var hems: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var debounce: float = 0.

func cuff(bed: Linen, x: float) -> Vector3:
	var best: float = INF
	var seam: Vector3
	for v: Vector3 in bed.blanket.panels[1]:
		var score: float = absf(v.x-x)*3.+v.z-.17*v.y
		if score<best:
			best = score
			seam = v
	return seam

func setup(bed: Linen) -> void:
	for i: int in 2:
		hems[i] = cuff(bed,.209 if i==0 else -.255)
		source[i] = hems[i]
		pads[i] = Vector3.ZERO
	reach = Vector2.ZERO
	pinch = Vector2.ZERO
	active = false
	clock = 0.
	current = 0.
	lean = 0.
	lifted = 0.
	debounce = 0.


func request(value: float) -> void:
	if active:
		return
	start = current
	target = value
	clock = 0.
	active = true

func advance(dt: float) -> void:
	if not active:
		return
	clock = minf(clock+dt,END)
	var progress: float = smoothstep(1.10,2.49,clock)
	current = lerpf(start,target,progress)
	lifted = .145*sin(PI*progress)
	# Lean up from the pillow only as far as the requested fold requires.
	var sit: float = smoothstep(.0,.97,clock)*(1.-smoothstep(2.56,END,clock))
	lean = (1.-smoothstep(.0,.82,current))*sit
	for i: int in 2:
		var t: float = clock-.072*i
		reach[i] = smoothstep(.18,1.02,t)*(1.-smoothstep(2.62,3.34,t))
		pinch[i] = smoothstep(.88,1.07,t)*(1.-smoothstep(2.52,2.73,t))
		var q: Vector3 = hems[i]
		source[i] = q
		# Lift the two grip points over the knees. The unheld far corner
		# stays on the mattress, and the cuff relaxes when the fingers open.
		var z: float = q.z+maxf(0.,1.107-q.z)*(1.-current)*.816
		var level: float = .743+.101*smoothstep(.06,.60,current)
		goals[i] = Vector3(q.x,level+lifted,z)
		goals[i].y += .086*sin(reach[i]*PI)
	if clock>=END:
		active = false

func update_materials(bed: Linen) -> void:
	for mat: ShaderMaterial in bed.surfaces["Duvet"]:
		mat.set_shader_parameter("hold_a",Vector4(pads[0].x,pads[0].y,pads[0].z,pinch.x))
		mat.set_shader_parameter("hold_b",Vector4(pads[1].x,pads[1].y,pads[1].z,pinch.y))
		mat.set_shader_parameter("seam_a",source[0])
		mat.set_shader_parameter("seam_b",source[1])
		mat.set_shader_parameter("draw_height",lifted)
