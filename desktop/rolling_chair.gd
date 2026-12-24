extends AnimatableBody3D
const Rug = preload("res://bedroom_rug.gd")

const TRAIL: float = .019
const TYRE_RADIUS: float = .033
const OUTWARD: float = -2.46
const HINGE: Vector3 = Vector3(0.,.488,-.231)
const MAX_TILT: float = PI/3.
const LIFT_MIN: float = -.04
const LIFT_RANGE: float = .10
const ARM_MIN: float = -.052
const ARM_RANGE: float = .10
const CLEARANCE: float = .454

var seat: MeshInstance3D
var back: Node3D = Node3D.new()
var piston: MeshInstance3D
var arms: MeshInstance3D
var forks: Array[MeshInstance3D] = []
var wheels: Array[MeshInstance3D] = []
var headings: Array[float] = []
var spins: Array[float] = []
var home: Vector3
var floor_mat: ShaderMaterial
var sweep: CylinderShape3D = CylinderShape3D.new()
var leg_room: BoxShape3D = BoxShape3D.new()
var base_hit: CollisionShape3D
var upper: Array[CollisionShape3D] = []
var centers: Array[Vector3] = []
var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var spin_input: float = 0.
var angle: float = OUTWARD
var tilt: float = 0.
var height: float = 0.
var arm_height: float = 0.
var want_angle: float = OUTWARD
var want_tilt: float = 0.
var want_height: float = 0.
var want_arms: float = 0.
var direction: Vector3
var velocity: Vector3
var blocked: bool = false
var blocked_time: float = 0.
var turned: bool = false

# The left paddle operates the gas lift, the right releases the backrest.
# Both hands squeeze the paired armrest adjusters.
var occupied: bool = false
var lift_reach: float = 0.
var tilt_reach: float = 0.
var arm_reach: float = 0.
var paddles: Array[MeshInstance3D] = []
const PADDLE: Vector3 = Vector3(.36,.664,.170)

func setup(model: Node3D) -> void:
	sync_to_physics = false
	seat = model.get_node("Swivel") as MeshInstance3D
	home = seat.position
	position = home
	seat.reparent(self)
	(model.get_node("Casters") as MeshInstance3D).reparent(self)
	piston = model.get_node("Lift") as MeshInstance3D
	piston.reparent(self)
	arms = model.get_node("Arms") as MeshInstance3D
	arms.reparent(seat)
	for side: float in [1.,-1.]:
		var paddle: MeshInstance3D = MeshInstance3D.new()
		var key: CapsuleMesh = CapsuleMesh.new()
		key.radius = .012
		key.height = .051
		var finish: StandardMaterial3D = StandardMaterial3D.new()
		finish.albedo_color = Color("e8a85f")
		finish.metallic = .38
		finish.roughness = .34
		paddle.mesh = key
		paddle.material_override = finish
		arms.add_child(paddle)
		paddle.position = Vector3(side*PADDLE.x,PADDLE.y,PADDLE.z)
		paddle.rotation.z = PI*.5
		paddles.append(paddle)
	back.name = "TiltHinge"
	seat.add_child(back)
	back.position = HINGE
	(model.get_node("Back") as MeshInstance3D).reparent(back)
	for i: int in 5:
		var fork: MeshInstance3D = model.get_node("Fork%d"%i) as MeshInstance3D
		var tyre: MeshInstance3D = model.get_node("Tyres%d"%i) as MeshInstance3D
		fork.reparent(self)
		tyre.reparent(fork)
		forks.append(fork)
		wheels.append(tyre)
		headings.append((.4*i+.1)*PI)
		spins.append(0.)
	sweep.radius = CLEARANCE
	leg_room.size = Vector3(.80,.651,.658)
	base_hit = CollisionShape3D.new()
	base_hit.shape = sweep
	add_child(base_hit)
	# Overlapping boxes follow the padded shell, lumbar support and ears.
	add_pad(Vector3(0.,.399,-.013),Vector3(.661,.724,.302))
	add_pad(Vector3(0.,.776,-.087),Vector3(.457,.161,.262))
	add_pad(Vector3(0.,.123,.089),Vector3(.393,.182,.154))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	query.margin = .004
	apply_pose()

func add_pad(center: Vector3, size: Vector3) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var part: CollisionShape3D = CollisionShape3D.new()
	part.shape = shape
	add_child(part)
	upper.append(part)
	centers.append(center)

func hinge_at(yaw: float, recline: float, lift: float) -> Transform3D:
	var swivel: Transform3D = Transform3D(Basis(Vector3.UP,yaw),Vector3.UP*lift)
	return swivel*Transform3D(Basis(Vector3.RIGHT,-recline),HINGE)

func apply_pose() -> void:
	seat.position.y = height
	seat.rotation.y = angle
	back.rotation.x = -tilt
	arms.position.y = arm_height
	piston.position.y = height
	sweep.height = .65+height+arm_height
	base_hit.position.y = .014+sweep.height*.5
	var hinge: Transform3D = hinge_at(angle,tilt,height)
	for i: int in upper.size():
		upper[i].transform = hinge.translated_local(centers[i])

func collides(shape: Shape3D, pose: Transform3D) -> bool:
	query.shape = shape
	query.transform = pose
	return not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

# Check the door and drawer slides before they enter the chair's space.
func touches(shape: Shape3D, pose: Transform3D) -> bool:
	var check: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.transform = pose
	check.collision_mask = 1
	check.margin = .004
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(check):
		if hit.collider==self:
			return true
	return false

func clear_pose(point: Vector3, yaw: float, recline: float, lift: float, arm: float) -> bool:
	var pose: Transform3D = Transform3D(Basis.IDENTITY,point)
	var h: float = .65+lift+arm
	var footprint: CylinderShape3D = sweep
	if not is_equal_approx(h,sweep.height):
		footprint = CylinderShape3D.new()
		footprint.radius = CLEARANCE
		footprint.height = h
	if collides(footprint,pose.translated(Vector3.UP*(.014+h*.5))):
		return false
	if occupied and (point!=global_position or yaw!=angle):
		# Keep room for the shins and shoes, including during a swivel.
		# If the empty chair was parked tightly, still allow backing out.
		var feet: Vector3 = Vector3(0.,.344,.574)
		var next: Transform3D = Transform3D(Basis(Vector3.UP,yaw),point).translated_local(feet)
		if collides(leg_room,next):
			var now: Transform3D = Transform3D(Basis(Vector3.UP,angle),global_position).translated_local(feet)
			if not collides(leg_room,now):
				return false
	var hinge: Transform3D = pose*hinge_at(yaw,recline,lift)
	for i: int in upper.size():
		if collides(upper[i].shape,hinge.translated_local(centers[i])):
			return false
	return true

func shadows() -> void:
	if not floor_mat:
		return
	var patch: PackedVector2Array = PackedVector2Array()
	for i: int in wheels.size():
		var wheel: MeshInstance3D = wheels[i]
		# Each caster crosses the binding separately as the chair rolls.
		forks[i].position.y += TYRE_RADIUS+Rug.elevation(wheel.global_position)-wheel.global_position.y
		patch.append(Vector2(wheel.global_position.x,wheel.global_position.z))
	floor_mat.set_shader_parameter("chair_center",Vector2(global_position.x,global_position.z))
	floor_mat.set_shader_parameter("axles",patch)

func roll(delta: Vector3) -> void:
	# A caster axle trails its vertical kingpin. Cancel lateral velocity at
	# the contact patch, then integrate signed rolling distance around the axle.
	var count: int = maxi(1,ceili(delta.length()/.003))
	var step: Vector2 = Vector2(delta.x,delta.z)/count
	for i: int in forks.size():
		var initial: float = (.4*i+.1)*PI
		var a: float = headings[i]
		for j: int in count:
			var change: float = -step.dot(Vector2(-sin(a),cos(a)))/TRAIL
			var mid: float = a+.5*change
			a -= step.dot(Vector2(-sin(mid),cos(mid)))/TRAIL
			spins[i] -= step.dot(Vector2(cos(mid),sin(mid)))/TYRE_RADIUS
		headings[i] = wrapf(a,-PI,PI)
		forks[i].rotation.y = initial-a
		wheels[i].basis = Basis(Vector3(-sin(initial),0.,cos(initial)),spins[i])
	shadows()

func face_desk() -> void:
	turned = not turned
	var yaw: float = 0. if turned else OUTWARD
	want_angle = angle+angle_difference(angle,yaw)

func set_occupied(on: bool) -> void:
	occupied = on
	lift_reach = 0.
	tilt_reach = 0.
	arm_reach = 0.
	for paddle: MeshInstance3D in paddles:
		paddle.position.y = PADDLE.y

func reach_controls(step: float) -> void:
	# Release only after travel stops, including at a clearance limit.
	lift_reach = move_toward(lift_reach,1. if height!=want_height else 0.,step/.52)
	tilt_reach = move_toward(tilt_reach,1. if tilt!=want_tilt else 0.,step/.52)
	arm_reach = move_toward(arm_reach,1. if arm_height!=want_arms else 0.,step/.52)
	paddles[0].position.y = PADDLE.y-.009*smoothstep(.85,1.,lift_reach)
	paddles[1].position.y = PADDLE.y-.009*smoothstep(.85,1.,tilt_reach)

func reset_chair() -> void:
	set_occupied(occupied)
	position = home
	direction = Vector3.ZERO
	spin_input = 0.
	velocity = Vector3.ZERO
	angle = OUTWARD
	tilt = 0.
	height = 0.
	arm_height = 0.
	want_angle = angle
	want_tilt = tilt
	want_height = height
	want_arms = arm_height
	turned = false
	blocked = false
	blocked_time = 0.
	for i: int in forks.size():
		spins[i] = 0.
		headings[i] = (.4*i+.1)*PI
		forks[i].rotation.y = 0.
		wheels[i].basis = Basis.IDENTITY
	apply_pose()
	shadows()

func move_base(delta: Vector3) -> void:
	var start: Vector3 = global_position
	if clear_pose(start+delta,angle,tilt,height,arm_height):
		global_position += delta
	else:
		blocked = true
		# Slide along furniture instead of stopping both axes on a glancing contact.
		for axis: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
			var part: Vector3 = axis*delta
			if clear_pose(global_position+part,angle,tilt,height,arm_height):
				global_position += part
			else:
				velocity -= axis*velocity
	if start.distance_squared_to(global_position)>.0000000001:
		roll(global_position-start)

func advance(dt: float) -> void:
	blocked = false
	var steps: int = maxi(1,ceili(dt*60.-.00001))
	var step: float = dt/steps
	for i: int in steps:
		velocity = velocity.move_toward(direction.limit_length()*(.53 if occupied else .98),step*(2.45 if occupied else 4.8))
		if not velocity.is_zero_approx():
			move_base(velocity*step)
		if spin_input!=0.:
			want_angle = angle+spin_input*step*1.88
		if occupied:
			reach_controls(step)
		if angle==want_angle and height==want_height and arm_height==want_arms and tilt==want_tilt:
			continue
		var speed: float = 1.88 if spin_input!=0. else minf(2.36,.24+absf(want_angle-angle)*5.)
		if occupied:
			speed = minf(speed,1.39)
		var next_angle: float = move_toward(angle,want_angle,step*speed)
		var next_tilt: float = move_toward(tilt,want_tilt,step*1.01)
		var next_lift: float = move_toward(height,want_height,step*.148)
		var next_arm: float = move_toward(arm_height,want_arms,step*.175)
		if occupied:
			if tilt_reach<1.:
				next_tilt = tilt
			if lift_reach<1.:
				next_lift = height
			if arm_reach<1.:
				next_arm = arm_height
		if clear_pose(global_position,next_angle,next_tilt,next_lift,next_arm):
			angle = next_angle
			tilt = next_tilt
			height = next_lift
			arm_height = next_arm
			apply_pose()
		else:
			blocked = true
			# Keep the last safe pose. Backing off one control must not lock the others.
			want_angle = angle
			want_tilt = tilt
			want_height = height
			want_arms = arm_height
	blocked_time = .7 if blocked else maxf(0.,blocked_time-dt)
