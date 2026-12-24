extends RefCounted
## View changes never own or restart the character's walk.
const Actor = preload("res://liya.gd")
enum View { AUTO, FOLLOW, EYES, FRONT, SIDE, ORBIT, HIGH, FACE, HANDS, FEET }
const NAMES: Array[String] = ["Auto","Follow","First person","Front","Side","Orbit","Overhead","Face","Hands","Feet"]
const SELF_LAYER: int = 1<<18
var mode: int = View.AUTO
var pan: Vector2
var zoom: float = 1.
var bearing: float
var bearing_rate: float
var orbit_yaw: float
var ready: bool = false
var hidden: Dictionary[VisualInstance3D,int] = {}
var saved_mask: int
var reflected_mask: int
var eye_height: float = 1.42
var clearance: float = 0.
var follow_pos: Vector3
var gap: float = 0.
var seat_blend: float = 0.
var sill_side: float = 0.

func select(index: int, heading: float) -> void:
	mode = clampi(index,0,NAMES.size()-1)
	orbit_yaw = heading+.66
	reset()

func reset() -> void:
	ready = false
	bearing_rate = 0.
	seat_blend = 0.
	sill_side = 0.
	pan = Vector2.ZERO
	zoom = 1.

func restore(eye: Camera3D, mirror: Camera3D) -> void:
	if hidden.is_empty():
		return
	eye.cull_mask = saved_mask
	mirror.cull_mask = reflected_mask
	for obj: VisualInstance3D in hidden:
		if is_instance_valid(obj):
			obj.layers = hidden[obj]
	hidden.clear()

func eyes_only(actor: Actor, eye: Camera3D, mirror: Camera3D) -> void:
	if not hidden.is_empty():
		return
	saved_mask = eye.cull_mask
	reflected_mask = mirror.cull_mask
	for mesh: VisualInstance3D in actor.find_children("*","VisualInstance3D",true,false):
		hidden[mesh] = mesh.layers
		mesh.layers = SELF_LAYER
	eye.cull_mask &= ~SELF_LAYER
	mirror.cull_mask |= SELF_LAYER

func joint(actor: Actor, slot: int) -> Vector3:
	var rig: Skeleton3D = actor.rig
	return rig.to_global(rig.get_bone_global_pose(actor.motion.bones[slot]).origin)

func limit_camera(eye: Camera3D, actor: Actor, viewer: CharacterBody3D, target: Vector3, dir: Vector3, distance: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(target,target+dir*distance,1)
	query.exclude = [viewer.get_rid(),actor.get_rid()]
	var hit: Dictionary = eye.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return distance
	return maxf(.16,target.distance_to(hit.position)-.115)

func frame(eye: Camera3D, mirror: Camera3D, actor: Actor, viewer: CharacterBody3D, heading: float, dt: float) -> void:
	var hip: Vector3 = joint(actor,0)
	var head: Vector3 = joint(actor,5)
	var blend: float = 1. if not ready else 1.-exp(-dt*11.)
	# Let an in-place turn play across the frame in Auto. A critically
	# damped follow resumes when she starts travelling. Explicit angle
	# views still converge on the chosen side while she is standing.
	if not ready:
		bearing = heading
		bearing_rate = 0.
	else:
		var follow: float = smoothstep(.03,.56,viewer.velocity.length()) if mode==View.AUTO else 1.
		var rate: float = 6.3 if mode in [View.AUTO,View.FOLLOW] else 10.
		var delta: float = angle_difference(bearing,heading)*follow
		var decay: float = exp(-rate*dt)
		var change: float = (bearing_rate-rate*delta)*dt
		bearing += clampf(delta+(change-delta)*decay,-dt*3.1,dt*3.1)
		bearing_rate = clampf((bearing_rate-rate*change)*decay,-3.1,3.1)
	var first: bool = mode==View.EYES
	if first:
		eyes_only(actor,eye,mirror)
		eye_height = lerpf(eye_height,head.y+.056,blend)
		eye.position = Vector3(head.x,eye_height,head.z)+Vector3.FORWARD.rotated(Vector3.UP,heading)*.073
		eye.rotation = Vector3(clampf(-.11-pan.y,-1.41,1.36),heading+pan.x,0.)
		eye.fov = clampf(73.*zoom,36.,90.)
		ready = true
		return
	restore(eye,mirror)
	var angle: float = bearing+pan.x
	var elevation: float = .21
	var distance: float = 2.48
	var focus: Vector3 = Vector3(hip.x,.51*head.y+.10,hip.z)
	var detail: bool = mode>=View.FACE
	match mode:
		View.AUTO:
			angle += .36
			# Stay on the room side of the sofa as she turns into her
			# stance, avoiding a sweep through the wall or the backrest.
			angle = lerp_angle(angle,2.39+pan.x,seat_blend)
			# Follow through the hinged doorway along its centre line.
			# Ease the shoulder offset back in once the lens clears the jamb.
			var dz: float = focus.z+2.69
			var depth: float = -dz*signf(cos(bearing))
			var aligned: float = smoothstep(.63,.94,absf(cos(bearing)))
			var crossing: float = smoothstep(-1.29,-.42,depth)*(1.-smoothstep(1.66,2.64,depth))
			crossing *= 1.-smoothstep(.31,.77,absf(focus.x-1.058))
			var axis: float = 0. if cos(bearing)>0. else PI
			angle = lerp_angle(angle,axis+pan.x,crossing*aligned)
		View.FRONT:
			angle += PI
		View.SIDE:
			angle += PI*.5
		View.ORBIT:
			angle = orbit_yaw+pan.x
		View.HIGH:
			elevation = 1.39
			distance = 1.68
		View.FACE:
			focus = head+Vector3.UP*.072
			angle += PI
			distance = .64
			elevation = .045
		View.HANDS:
			focus = (joint(actor,12)+joint(actor,19))*.5
			angle += PI-.40
			distance = .93
		View.FEET:
			focus = (joint(actor,8)+joint(actor,15))*.5+Vector3.UP*.093
			angle += 1.22
			distance = .93
			# As the feet pass between the jambs, sight along the opening
			# before the wall can push the side camera into the ankles.
			var opening: float = 1.-smoothstep(.28,.54,absf(focus.z+1.30))
			var dx: float = focus.x-2.39
			if opening<=0. or absf(dx)>1.31:
				sill_side = 0.
			elif sill_side==0.:
				sill_side = 1. if dx>=0. else -1.
			if sill_side!=0.:
				var limit: float = .34 if sill_side*dx>=0. else .66
				var near_sill: float = 1.-smoothstep(limit,1.30,absf(dx))
				angle = lerp_angle(angle,sill_side*PI*.5,opening*near_sill)
	follow_pos = follow_pos.lerp(focus,blend)
	var at: Vector3 = follow_pos
	elevation = clampf(elevation+pan.y,-.15,1.51)
	var ray: Vector3 = Vector3.BACK.rotated(Vector3.RIGHT,-elevation).rotated(Vector3.UP,angle)
	var want: float = distance*zoom
	var room: float = limit_camera(eye,actor,viewer,at,ray,maxf(distance,want))
	# Lift the camera as the wall closes in. The overhead view keeps the
	# actor visible in the narrow wardrobe aisle without crossing a wall.
	var tight: float = 1.-smoothstep(.43,1.59,room) if not detail else 0.
	clearance = maxf(tight,lerpf(clearance,tight,blend))
	if clearance>.001:
		elevation = lerpf(elevation,1.49,clearance)
		ray = Vector3.BACK.rotated(Vector3.RIGHT,-elevation).rotated(Vector3.UP,angle)
		room = limit_camera(eye,actor,viewer,at,ray,want)
	room = minf(room,want)
	gap = minf(room,lerpf(gap,room,blend))
	eye.position = at+ray*gap
	eye.look_at(at)
	eye.fov = 48. if detail else 57.
	if not detail:
		# The crown is nearer the lens than the soles when looking down.
		# Centre their projected angles inside the space between the bars.
		var crown: Vector3 = eye.to_local(head+Vector3.UP*.23)
		var bottom: Vector3 = eye.to_local(Vector3(hip.x,0.,hip.z))
		var top: float = atan2(crown.y,maxf(.025,-crown.z))
		var low: float = atan2(bottom.y,maxf(.025,-bottom.z))
		var centre: float = (top+low)*.5+.023
		var fit: float = smoothstep(.62,.98,zoom)*(1.-smoothstep(1.09,1.45,elevation))
		eye.rotate_object_local(Vector3.RIGHT,centre*fit)
		eye.fov = lerpf(57.,clampf(rad_to_deg(top-low)*1.39,57.,112.),fit)
	ready = true
