extends RefCounted

const SIZE: int = 29
const LAST: int = SIZE-1
const ORIGIN: Vector3 = Vector3(-4.16,.73,7.44)
const SHEET: Vector3 = Vector3(2.32,0,2.24)
var pieces: Array[MeshInstance3D] = []
var surfaces: Array[Array] = []
var field: Image = Image.create(SIZE,SIZE,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var current: PackedVector3Array = PackedVector3Array()
var speed: PackedVector3Array = PackedVector3Array()
var anchor: Array[Vector3] = [Vector3.ZERO,Vector3(-3.542,.817,9.924),Vector3(-2.458,.817,9.924)]
var velocity: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var resting: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var held: int = -1
var hit: Vector3
var target: Vector3
var lift: float = .24
var laid: PackedVector3Array = PackedVector3Array()
var touched: PackedVector3Array = PackedVector3Array()
var awake: float = 0
var pressure: Array[float] = [0,0,0]
var pull: Vector3
var grab: Vector3

func setup(studio: Node3D) -> void:
	current.resize(SIZE*SIZE)
	laid.resize(SIZE*SIZE)
	touched.resize(SIZE*SIZE)
	speed.resize(SIZE*SIZE)
	texture = ImageTexture.create_from_image(field)
	for name: String in ["Duvet","PillowWest","PillowEast"]:
		var piece: MeshInstance3D = studio.find_child(name,true,false) as MeshInstance3D
		if not piece:
			pieces.clear()
			return
		var slot: int = pieces.size()
		piece.extra_cull_margin = 1.2
		pieces.append(piece)
		surfaces.append([])
		for j: int in piece.mesh.get_surface_count():
			var original: StandardMaterial3D = piece.mesh.surface_get_material(j)
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = preload("res://bedding.gdshader")
			mat.set_shader_parameter("tint",original.albedo_color)
			mat.set_shader_parameter("fabric",preload("res://surfaces/rough_linen_nor_gl_1k.jpg"))
			mat.set_shader_parameter("quilt",slot==0)
			mat.set_shader_parameter("field",texture)
			mat.set_shader_parameter("center",anchor[slot])
			piece.set_surface_override_material(j,mat)
			surfaces[slot].append(mat)

func project(eye: Camera3D, mouse: Vector2, height: float) -> Vector3:
	var ray: Vector3 = eye.project_ray_normal(mouse)
	return eye.global_position+ray*(height-eye.global_position.y)/minf(-.01,ray.y)

func pick(eye: Camera3D, mouse: Vector2) -> void:
	for i: int in [1,2]:
		var center: Vector3 = anchor[i]+pieces[i].position
		var point: Vector3 = project(eye,mouse,center.y+.078)
		if pow(absf(point.x-center.x)/.515,3)+pow(absf(point.z-center.z)/.34,3)<1:
			start(i,point)
			return
	var nearest: float = 70
	var chosen: Vector3
	for k: int in current.size():
		var p: Vector3 = grid(k)+current[k]
		var gap: float = eye.unproject_position(p).distance_to(mouse)
		if gap<nearest:
			nearest = gap
			chosen = p
	if nearest<70:
		start(0,chosen)

func start(i: int, p: Vector3) -> void:
	held = i
	hit = p
	target = p
	lift = .24
	awake = 3
	grab = p
	if i==0:
		var best: float = INF
		for k: int in current.size():
			var rest: Vector3 = grid(k)
			var distance: float = (rest+current[k]).distance_squared_to(p)
			if distance<best:
				best = distance
				grab = rest
		pull = p-grab
		touched = laid.duplicate()

func grid(k: int) -> Vector3:
	return ORIGIN+SHEET*Vector3(float(k%SIZE)/LAST,0,float(k/SIZE)/LAST)

func release() -> void:
	if held==0:
		# Bed friction retains the new arrangement. Remove the lifted component.
		for k: int in laid.size():
			laid[k] = Vector3(current[k].x,0,current[k].z)
	if held>0:
		resting[held] = pieces[held].position
		resting[held].y = 0
	held = -1
	awake = 3

func reset() -> void:
	held = -1
	laid.fill(Vector3.ZERO)
	awake = 3
	resting.fill(Vector3.ZERO)

func update(dt: float) -> void:
	if pieces.is_empty() or (held<0 and awake<=0):
		return
	awake -= dt
	for i: int in [1,2]:
		var pos: Vector3 = pieces[i].position
		var goal: Vector3 = resting[i]
		if held==i:
			goal = target-hit+resting[i]
			goal.x = clampf(goal.x,-.59-anchor[i].x-3,.59-anchor[i].x-3)
			goal.z = clampf(goal.z,-1.9,.06)
			goal.y = lift
		var across: Vector3 = anchor[3-i]+pieces[3-i].position-anchor[i]
		if absf(goal.z-across.z)<.57 and absf(goal.x-across.x)<.975 and goal.y<.24:
			goal.x = clampf(across.x+(-.984 if i==1 else .984),-3.59-anchor[i].x,-2.41-anchor[i].x)
			if absf(goal.x-across.x)<.96:
				goal.z = across.z+(.6 if across.z<-.57 else -.6)
		var on_top: float = 0
		var pillow: Vector3 = anchor[i]+goal
		for k: int in range(0,current.size(),3):
			var cloth: Vector3 = grid(k)+current[k]
			var distance: float = Vector2(cloth.x-pillow.x,cloth.z-pillow.z).length()
			if distance<.32:
				on_top = maxf(on_top,smoothstep(.32,.155,distance)*(1+minf(.8,current[k].y*8)))
		goal.y += .094*on_top
		velocity[i] += ((goal-pos)*125-velocity[i]*(17 if held==i else 8))*dt
		pos += velocity[i]*dt
		var impact: float = maxf(0,.094*on_top-pos.y)
		if impact>0:
			pos.y += impact*.7
			velocity[i].y = absf(velocity[i].y)*.26
		pieces[i].position = pos
		pressure[i] = lerpf(pressure[i],.38 if held==i else 0.0,1-exp(-dt*13))
		for mat: ShaderMaterial in surfaces[i]:
			mat.set_shader_parameter("touch",hit-resting[i])
			mat.set_shader_parameter("dent",pressure[i])
			mat.set_shader_parameter("compression",minf(.25,impact*6))
			mat.set_shader_parameter("tilt",clampf(velocity[i].z*.14,-.23,.23))
			mat.set_shader_parameter("yaw",clampf(pos.x*.19+velocity[i].x*.09,-.24,.24))
	for k: int in current.size():
		var u: int = k%SIZE
		var v: int = k/SIZE
		var p: Vector3 = grid(k)
		var delta: Vector3 = current[k]
		var neighbors: Vector3 = current[k-int(u>0)]+current[k+int(u<LAST)]+current[k-SIZE*int(v>0)]+current[k+SIZE*int(v<LAST)]-delta*4
		var goal: Vector3 = laid[k]
		var grip: float = 0
		if held==0:
			var gap: Vector3 = (p+touched[k])-(grab+pull)
			gap.y = 0
			var reach: float = .34+.32*minf(1,(target-hit).length())
			grip = exp(-gap.length_squared()/(reach*reach))
			var move: Vector3 = (target-hit).clamp(Vector3(-1.32,0,-1.74),Vector3(1.32,0,1.38))
			goal = touched[k]+move*grip
			goal.y = lift*grip
		var dx: float = current[k+int(u<LAST)].x-current[k-int(u>0)].x
		var dz: float = current[k+SIZE*int(v<LAST)].z-current[k-SIZE*int(v>0)].z
		var bunch: float = clampf(-(dx+dz)*5,0,1)
		goal.y += bunch*(.089+.052*sin(p.z*23+p.x*8)+.025*cos(p.x*24-p.z*5))
		var margin: float = maxf(0,absf(p.x+3)-1.04)
		var toe: float = maxf(0,7.62-p.z)
		goal.y += minf(1,goal.length()*6)*(margin*2.5+toe*1.31)
		goal.x = clampf(goal.x,-4.36-p.x,-1.64-p.x)
		goal.z = clampf(goal.z,7.18-p.z,10.21-p.z)
		speed[k] += (neighbors*196+(goal-delta)*(74+grip*205)-speed[k]*11)*dt
	for k: int in current.size():
		var d: Vector3 = current[k]+speed[k]*dt
		d.y = maxf(0,d.y)
		current[k] = d
		field.set_pixel(k%SIZE,k/SIZE,Color(d.x,d.y,d.z,1))
	texture.update(field)
