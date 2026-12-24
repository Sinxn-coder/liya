extends RefCounted

# Twelve coupled, damped springs around each leg opening. Distances in metres.
const COUNT: int = 12
const STEP: float = 1.0/120
var offset: PackedVector2Array = PackedVector2Array()
var speed: PackedVector2Array = PackedVector2Array()
var points: PackedVector3Array = PackedVector3Array()
var velocities: PackedVector3Array = PackedVector3Array()
var render_data: PackedVector4Array = PackedVector4Array()
var ready: bool = false
var sweater: ShaderMaterial
const ChestResponse = preload("res://chest_response.gd")
var chest: ChestResponse = ChestResponse.new()
var collar_time: float = 0.
var sleeve_points: PackedVector3Array = PackedVector3Array()
var cuff_velocity: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var previous_cuff: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var sleeve_shift: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var sleeve_speed: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var drift: Vector3 = Vector3.ZERO
var drift_speed: Vector3 = Vector3.ZERO
var stride: Vector2 = Vector2.ZERO
var previous_velocity: Vector3 = Vector3.ZERO
var last_center: Vector3 = Vector3.ZERO
var remainder: float = 0
var peak: Vector2 = Vector2.ZERO

func _init() -> void:
	for buffer: Variant in [offset,speed,points,velocities,render_data]:
		buffer.resize(COUNT*2)

func update(dt: float, rig: Skeleton3D, motion: RefCounted, cloth: ShaderMaterial, jump_flex: float = 0.) -> void:
	chest.update(dt,rig,motion.breathing,motion.exertion,jump_flex)
	if dt<=0 or (not cloth and not sweater):
		return
	var target: PackedVector2Array = PackedVector2Array()
	if cloth:
		target.resize(COUNT*2)
	var pelvis: Basis = rig.get_bone_global_pose(motion.bones[0]).basis.orthonormalized()
	var hip_pos: Vector3 = rig.to_global(rig.get_bone_global_pose(motion.bones[0]).origin)
	var linear: Vector3 = ((hip_pos-last_center)/dt).limit_length(4) if ready else Vector3.ZERO
	var inertia: Vector3 = rig.global_basis.inverse()*((previous_velocity-linear)/dt).limit_length(28)
	previous_velocity = linear
	last_center = hip_pos
	var folds: Vector2 = Vector2.ZERO
	sleeve_points.clear()
	for i: int in 2:
		var joint: int = motion.bones[6+7*i]
		var leg: Transform3D = rig.get_bone_global_pose(joint)
		var axis: Vector3 = leg.basis.y.normalized()
		var flex: float = clampf((pelvis.inverse()*axis).z,0,1)
		stride[i] = flex
		var shoulder: Vector3 = rig.get_bone_global_pose(motion.bones[10+7*i]).origin
		var elbow: Vector3 = rig.get_bone_global_pose(motion.bones[11+7*i]).origin
		var wrist: Vector3 = rig.get_bone_global_pose(motion.bones[12+7*i]).origin
		var forearm: Vector3 = elbow.direction_to(wrist)
		folds[i] = smoothstep(.14,2.32,shoulder.direction_to(elbow).angle_to(forearm))
		var now: Vector3 = rig.to_global(elbow.lerp(wrist,.72))
		var vel: Vector3 = ((now-previous_cuff[i])/dt).limit_length(4.) if ready else Vector3.ZERO
		var accel: Vector3 = ((vel-cuff_velocity[i])/dt).limit_length(27.)
		var force: Vector3 = rig.global_basis.inverse()*(Vector3.DOWN*9.81-accel*.63)
		previous_cuff[i] = now
		cuff_velocity[i] = vel
		var goal: Vector3 = force.slide(forearm)*.00056+forearm*clampf(force.dot(forearm)*.0008-.009*folds[i],-.016,.005)
		var h: float = minf(dt,.033)*.5
		for substep: int in 2:
			sleeve_speed[i] += ((goal-sleeve_shift[i])*182.-sleeve_speed[i]*18.)*h
			sleeve_shift[i] = (sleeve_shift[i]+sleeve_speed[i]*h).limit_length(.018)
		sleeve_points.append(shoulder)
		sleeve_points.append(elbow)
		sleeve_points.append(wrist)
		sleeve_points.append(sleeve_shift[i])
		if not cloth:
			continue
		cloth.set_shader_parameter("hip_left" if i==0 else "hip_right",leg.origin)
		cloth.set_shader_parameter("axis_left" if i==0 else "axis_right",axis)
		cloth.set_shader_parameter("across_left" if i==0 else "across_right",leg.basis.x.normalized())
		for j: int in COUNT:
			var k: int = i*COUNT+j
			var angle: float = j*TAU/COUNT
			var radial: Vector3 = Vector3(cos(angle),0,sin(angle))
			var p: Vector3 = rig.to_global(leg*(Vector3.DOWN*.145+radial*.081))
			var velocity: Vector3 = ((p-points[k])/dt).limit_length(5) if ready else Vector3.ZERO
			var acceleration: Vector3 = (velocity-velocities[k])/dt
			var local: Vector3 = (rig.global_basis*leg.basis).inverse()*(Vector3.DOWN*9.81-acceleration.limit_length(42)-velocity*2.2)
			var front: float = maxf(0,-radial.z)
			var rear: float = maxf(0,radial.z)
			var gather: float = flex*(.006+.021*front-.003*rear)
			var flare: float = .006+.007*flex*front+.00089*local.dot(radial)
			target[k] = Vector2(clampf(flare,.0004,.023),clampf(gather+.00057*local.y,-.011,.029))
			points[k] = p
			velocities[k] = velocity
	ready = true
	remainder += minf(dt,.05)
	while remainder>=STEP:
		remainder -= STEP
		drift_speed += (inertia*.18-drift*117.-drift_speed*12.)*STEP
		drift = (drift+drift_speed*STEP).limit_length(.019)
		if not cloth:
			continue
		for k: int in COUNT*2:
			var a: int = k-1 if k%COUNT!=0 else k+COUNT-1
			var b: int = k+1 if k%COUNT!=COUNT-1 else k-COUNT+1
			var tension: Vector2 = (offset[a]+offset[b]-2*offset[k])*112
			speed[k] += ((target[k]-offset[k])*145+tension-speed[k]*11)*STEP
		for k: int in COUNT*2:
			offset[k] = (offset[k]+speed[k]*STEP).clamp(Vector2(0,-.009),Vector2(.024,.030))
	for k: int in target.size():
		var a: int = k-1 if k%COUNT!=0 else k+COUNT-1
		var b: int = k+1 if k%COUNT!=COUNT-1 else k-COUNT+1
		var slope: Vector2 = (offset[b]-offset[a])/.084
		render_data[k] = Vector4(offset[k].x,offset[k].y,slope.x,slope.y)
		peak = peak.max(offset[k].abs())
	if cloth:
		cloth.set_shader_parameter("drape",render_data)
	if sweater:
		var t: float = fmod(motion.timer,motion.duration()) if motion.state=="studio" else collar_time
		var gather: float = smoothstep(2.34,3.09,t)*smoothstep(6.11,5.27,t)
		sweater.set_shader_parameter("collar_reach",gather)
		sweater.set_shader_parameter("drift",drift)
		sweater.set_shader_parameter("stride",stride)
		sweater.set_shader_parameter("sleeves",folds)
		sweater.set_shader_parameter("arm",sleeve_points)
		var spine: Basis = rig.get_bone_global_pose(motion.bones[3]).basis.orthonormalized()
		var arc: Vector3 = (pelvis.inverse()*spine).get_euler()
		sweater.set_shader_parameter("torso",arc.clamp(Vector3(-.65,-.72,-.44),Vector3(.55,.72,.44)))
