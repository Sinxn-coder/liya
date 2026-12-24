extends RefCounted

var rig: Skeleton3D
var tracks: Dictionary
var bones: Array[int] = []
var spring_bones: Array[int] = []
var state: String = ""
var timer: float = 0
var phase: float = 0
var stride_scale: float = 1.
var travelled: float = 0.
var direction: Vector3 = Vector3.FORWARD
var support_lock: bool = true
const DIRECTIONAL: Array[String] = ["backward","left step","right step"]
const GAITS: Array[String] = ["walk","run","low_walk","carry","formal","sprint","backward","left step","right step"]
var previous_state: String = ""
var palm_support: bool = false
var folded: bool = false
var tuck_frame: float = 0.
var prior: Array[Quaternion] = []
var from_pose: bool = false
var origin: Vector3
var spring: Vector2
var impulse: Vector2
var prev_velocity: Vector3
var floor_offset: float = 0
var last_foot: int = -1
var lock: Vector3
var correction: Vector3
var drift: float = 0
var plant_time: float = 0
var release_side: int = -1
var release_offset: Vector3
var settle_height: float = 0
var previous_ankle: Vector3
var contact_error: float = 0
var contacts: int = 0
var slide_start: float
var stance: Array[Vector3] = []

var enhanced: bool = false
var breathing: float = 0.0
var exertion: float = 0.0
var trail: Vector2 = Vector2.ZERO

func _init(skeleton: Skeleton3D, free3: bool = false) -> void:
	rig = skeleton
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	var baked: String = ProjectSettings.globalize_path("res://../.local/world/free3-poses.json")
	if free3 and FileAccess.file_exists(baked):
		var library: Variant = JSON.parse_string(FileAccess.get_file_as_string(baked))
		if library is Dictionary and library.get("base_sha256","")==FileAccess.get_sha256("res://poses.json") and library.get("bones",[])==source.bones and library.get("clips",{}) is Dictionary:
			enhanced = true
			for clip: String in source.clips:
				var samples: Array = library.clips.get(clip,{}).get("samples",[])
				if samples.size()!=source.clips[clip].samples.size():
					enhanced = false
					break
				for row: Array in samples:
					if row.size()!=3+4*source.bones.size():
						enhanced = false
			if enhanced:
				source = library
				print("Free3 Blender actions ",source.clips.size())
	tracks = source.clips
	for name: String in source.bones:
		var idx: int = rig.find_bone(name)
		assert(idx>=0,name)
		bones.append(idx)
	for idx: int in rig.get_bone_count():
		var label: String = rig.get_bone_name(idx)
		if label.begins_with("HairJoint") or label.contains("Hood") or label.begins_with("J_Sec_Hair") or label.contains("CoatSkirt"):
			spring_bones.append(idx)
	print("Motion tracks ",bones.size()," secondary bones ",spring_bones.size())

func change(label: String) -> void:
	if state == label:
		return
	prior.clear()
	if not state.is_empty():
		for idx: int in bones:
			prior.append(rig.get_bone_pose_rotation(idx))
	origin = rig.position
	# Origin already includes the previous support correction. Reapply it
	# only once after blending into the next clip.
	origin.y -= floor_offset
	from_pose = tracks.get(state,{}).get("pose",false)
	previous_state = state
	if not palm_support:
		tuck_frame = 0.
	palm_support = tracks[label].has("palms")
	folded = tracks[label].get("folded",false)
	var match_gait: bool = state in GAITS and label in GAITS and label not in DIRECTIONAL
	timer = 0
	state = label
	if state in GAITS:
		phase = 0.0
		stride_scale = .54 if state=="walk" else .9
		if match_gait:
			phase = nearest_phase(tracks[state].samples)
	stance.clear()
	last_foot = -1
	release_side = -1
	settle_height = 0
	correction = Vector3.ZERO

func nearest_phase(samples: Array) -> float:
	var best: float = INF
	var choice: int = 0
	for frame: int in samples.size()-1:
		var row: Array = samples[frame]
		var cost: float = 0.
		for i: int in [6,7,8,13,14,15,10,17]:
			var k: int = 3+4*i
			var value: Quaternion = Quaternion(row[k],row[k+1],row[k+2],row[k+3]).normalized()
			cost += (1.-absf(value.dot(prior[i])))*(.35 if i==10 or i==17 else 1.)
		if cost<best:
			best = cost
			choice = frame
	return float(choice)/(samples.size()-1)

func duration() -> float:
	return (tracks[state].samples.size()-1)/30.0

func turn_fraction(label: String, phase_time: float) -> float:
	var curve: Array = tracks[label].turn
	var f: float = clampf(phase_time,0,1)*(curve.size()-1)
	return lerpf(curve[int(f)],curve[mini(int(f)+1,curve.size()-1)],f-floorf(f))

func adapt_stride(dt: float, distance: float, remaining: float, yaw_rate: float) -> void:
	travelled += distance
	var speed := distance/maxf(dt,.001)
	var pace := lerpf(.42,1.02,smoothstep(.08,1.52,speed))
	var approach := lerpf(.39,1.,smoothstep(.08,1.48,remaining))
	var corner := lerpf(1.,.48,smoothstep(.32,3.7,absf(yaw_rate)))
	if state=="run":
		pace = lerpf(.78,1.,smoothstep(1.5,2.8,speed))
		approach = maxf(.76,approach)
		corner = maxf(.76,corner)
	# Vary gently across successive contacts without introducing frame noise.
	var rhythm := 1.+.031*sin(travelled*2.43)+.019*sin(travelled*4.19)
	var desired := minf(pace,minf(approach,corner))*rhythm
	stride_scale = lerpf(stride_scale,desired,1.-exp(-dt*8.))

func update(dt: float, distance: float, seated: float, ground: float, on_steps: bool = false, turn_time: float = 0, remaining: float = INF, yaw_rate: float = 0.) -> void:
	timer += dt
	var data: Dictionary = tracks[state]
	var rows: Array = data.samples
	var walk: bool = state in GAITS
	var directional: bool = state in DIRECTIONAL
	if directional:
		phase = fposmod(phase+distance/float(data.stride),1.)
	elif walk:
		var stride: float = 2.45 if state=="run" else (3.1 if state=="sprint" else float(data.stride)*.97)
		if not on_steps:
			adapt_stride(dt,distance,remaining,yaw_rate)
			stride *= stride_scale
		phase = fposmod(phase+distance/stride,1.0)
	var sample: float = fmod(timer*30,rows.size()-1)
	if walk:
		sample = phase*(rows.size()-1)
	elif state in ["left","right"]:
		sample = clampf(turn_time,0,0.99999)*(rows.size()-1)
	elif state=="hello":
		sample = minf(timer*26,rows.size()-1.001)
	elif data.get("one_shot",false) or state in ["sit","stand","reach","rise","lift"]:
		sample = minf(timer*30,rows.size()-1.001)
	var a: Array = rows[int(sample)]
	var b: Array = rows[int(sample)+1]
	var t: float = sample-floorf(sample)
	var closure := smoothstep(.73,1,turn_time) if state in ["left","right"] else (smoothstep(.79,1,phase) if state=="run" else 0.0)
	var first: Array = rows[0]
	var last: Array = rows[-1]
	var overlap: float = 0.32 if state in ["walk","hello"] else 0.24
	if data.get("pose",false) and not data.get("one_shot",false) or from_pose or state=="crouch":
		overlap = .86
	var blend: float = 1.0 if prior.is_empty() else smoothstep(0,overlap,timer)
	# Plant both hands first, then tuck one heel at a time. Unfold the
	# outside leg first on returning to a supported seat.
	var tuck: Array = []
	if tracks.has("tuck") and palm_support and (state=="crossed" or tuck_frame>0.):
		tuck = tracks.tuck.samples
		var seated_before: bool = tracks.get(previous_state,{}).has("palms")
		var delay: float = 0. if seated_before else overlap
		if timer>delay:
			# A reversal halfway into the fold continues from the current key.
			tuck_frame = move_toward(tuck_frame,tuck.size()-1. if state=="crossed" else 0.,30.*minf(timer-delay,dt))
	for i: int in bones.size():
		var k: int = 3+i*4
		var q: Quaternion = Quaternion(a[k],a[k+1],a[k+2],a[k+3]).normalized()
		q = q.slerp(Quaternion(b[k],b[k+1],b[k+2],b[k+3]).normalized(),t)
		if closure>0:
			var start_q := Quaternion(first[k],first[k+1],first[k+2],first[k+3]).normalized()
			var end_q := Quaternion(last[k],last[k+1],last[k+2],last[k+3]).normalized()
			q = q.slerp((start_q*end_q.inverse()*q).normalized(),closure)
		if state=="run" or state=="walk" and i not in [6,7,8,9,13,14,15,16]:
			var pre: Array = rows[posmod(int(sample)-1,rows.size()-1)]
			var post: Array = rows[posmod(int(sample)+2,rows.size()-1)]
			var l := Quaternion(pre[k],pre[k+1],pre[k+2],pre[k+3]).normalized()
			var r := Quaternion(post[k],post[k+1],post[k+2],post[k+3]).normalized()
			q = q.slerp(l.slerp(r,(t+1)/3.0),.52 if state=="run" else .23)
			if state=="run" and i in [6,7,13,14]:
				q = Quaternion.IDENTITY.slerp(q,.83)
		var arm_blend: float = blend
		if not tuck.is_empty() and i in [6,7,8,9,13,14,15,16]:
			var frame: int = mini(int(tuck_frame),tuck.size()-2)
			var first_key: Array = tuck[frame]
			var next_key: Array = tuck[frame+1]
			var start_rot: Quaternion = Quaternion(first_key[k],first_key[k+1],first_key[k+2],first_key[k+3]).normalized()
			var finish_rot: Quaternion = Quaternion(next_key[k],next_key[k+1],next_key[k+2],next_key[k+3]).normalized()
			q = start_rot.slerp(finish_rot,tuck_frame-frame)
			if tracks.get(previous_state,{}).has("palms"):
				arm_blend = 1.
		if not prior.is_empty() and (folded or previous_state=="wait") and (i>=17 or i in [10,11,12]):
			var over: bool = i in [10,11,12] or (i>=20 and i<36)
			var delay: float = .136 if over==folded else 0.
			var finish: float = .83 if folded else (.5 if state=="hello" else .68)
			arm_blend = smoothstep(delay,finish+delay,timer)
		if arm_blend<1.:
			q = prior[i].slerp(q,arm_blend)
		rig.set_bone_pose_rotation(bones[i],q.normalized())
	if enhanced:
		exertion = lerpf(exertion,clampf(distance/maxf(dt,.001)/2.5,0,1),1-exp(-dt*(1.2 if walk else .36)))
		breathing = fmod(breathing+dt*(1.48+1.03*exertion),TAU)
		var lift: float = (.5-.5*cos(breathing+.19*sin(breathing)))*(.014+.011*exertion)
		for segment: int in [2,3,4]:
			var idx: int = bones[segment]
			var bend: float = lift*(-.68 if segment==4 else .44)
			rig.set_bone_pose_rotation(idx,rig.get_bone_pose_rotation(idx)*Quaternion(Vector3.RIGHT,bend))
	var p: Vector3 = Vector3(a[0],a[1],a[2]).lerp(Vector3(b[0],b[1],b[2]),t)
	p += Vector3(first[0]-last[0],first[1]-last[1],first[2]-last[2])*closure
	if state=="run":
		p *= Vector3(.7,.51,.17)
	if not data.get("pose",false):
		p = p*0.87
	p.z = lerpf(p.z,0.54,seated)
	p.y = lerpf(p.y,-0.336,seated)
	rig.position = origin.lerp(p,blend)
	if directional:
		floor_offset = 0.
		return
	if walk and not on_steps:
		# Match swing excursion to the new contact spacing before locking support.
		for slot: int in [8,15]:
			var foot := rig.get_bone_global_pose(bones[slot]).origin
			var hip_z := rig.get_bone_global_pose(bones[slot-2]).origin.z
			foot.z = lerpf(foot.z,hip_z,(1.-stride_scale)*blend)
			solve(bones[slot-2],bones[slot-1],bones[slot],foot,Vector3.FORWARD,1.)
			if direction!=Vector3.FORWARD:
				var side_sign: float = -1. if slot==8 else 1.
				var stride_z: float = foot.z-hip_z
				foot.x = side_sign*maxf(.061,.125-side_sign*direction.x*stride_z*.47)
				foot.z = hip_z-stride_z*direction.z
				solve(bones[slot-2],bones[slot-1],bones[slot],foot,Vector3.FORWARD,1.)
	if palm_support:
		plant_palms(data.palms,ground,blend)
	if data.get("pose",false):
		floor_offset = 0.
		return
	var left: Vector3 = rig.get_bone_global_pose(bones[8]).origin
	var right: Vector3 = rig.get_bone_global_pose(bones[15]).origin
	var side: int = 8 if left.y<right.y else 15
	# Both shoes can be level at heel strike. The captured cycle is centred
	# on left support. Avoid swapping the contact back during double support.
	if state=="walk" and not on_steps:
		side = 8 if phase<0.24 or phase>=0.74 else 15
	var ankle: Vector3 = left if side==8 else right
	var sole: float = minf(ankle.y-0.087,rig.get_bone_global_pose(bones[side+1]).origin.y-0.032)
	var offset: float = clampf(ground-rig.position.y-sole,-0.085,0.085)*(1-seated)
	if state=="run":
		offset = clampf(ground-rig.position.y-sole,-.14,.1)
	floor_offset = lerpf(floor_offset,offset,1-exp(-dt*30))
	rig.position.y += floor_offset
	if state=="walk" and support_lock and (enhanced or blend>0.99) and not on_steps:
		var point: Vector3 = rig.to_global(ankle)
		plant_time += dt
		if last_foot != side:
			if last_foot>=0 and "--stride-close" in OS.get_cmdline_user_args():
				var span := (point+correction-lock).slide(Vector3.UP).length()
				print("Step m ",snappedf(span,.001)," remaining ",snappedf(remaining,.01)," scale ",snappedf(stride_scale,.01)," drift ",drift)
			if last_foot>=0:
				release_side = last_foot
				release_offset = previous_ankle-(rig.to_global(rig.get_bone_global_pose(bones[last_foot]).origin)+correction)
			plant_time = 0
			last_foot = side
			lock = point+correction
			contacts += 1
		var adjustment: Vector3 = lock-point
		adjustment.y = 0
		correction = correction.move_toward(adjustment.limit_length(0.046),dt*0.36)
		rig.global_position += correction
		var target: Vector3 = rig.to_local(lock)
		target.y = ankle.y
		var hip: Vector3 = rig.get_bone_global_pose(bones[side-2]).origin
		var knee: Vector3 = rig.get_bone_global_pose(bones[side-1]).origin
		var reach_limit: float = hip.distance_to(knee)+knee.distance_to(ankle)-0.001
		var horizontal: float = Vector2(hip.x-target.x,hip.z-target.z).length_squared()
		var settle: float = clampf(hip.y-target.y-sqrt(maxf(0,reach_limit*reach_limit-horizontal)),0,.064)
		# A planting leg needs room to flex immediately. Give the pelvis a
		# slower release than the descent to soften the change of support.
		settle_height = move_toward(settle_height,settle,dt*(1.06 if settle>settle_height else .47))
		rig.position.y -= settle_height
		target.y += settle_height
		solve(bones[side-2],bones[side-1],bones[side],target,Vector3.FORWARD,1.0)
		var actual: Vector3 = rig.to_global(rig.get_bone_global_pose(bones[side]).origin)
		previous_ankle = actual
		if release_side>=0 and plant_time<0.19:
			var lifted: Vector3 = rig.get_bone_global_pose(bones[release_side]).origin
			var carry: Vector3 = release_offset*(1-smoothstep(0,0.19,plant_time))
			solve(bones[release_side-2],bones[release_side-1],bones[release_side],rig.to_local(rig.to_global(lifted)+carry),Vector3.FORWARD,1)
		drift = maxf(drift,Vector2(lock.x-actual.x,lock.z-actual.z).length())

# Authored contacts use the model floor, independent of root motion and breathing.
func plant_palms(sockets: Array, ground: float, blend: float) -> void:
	var continuous: bool = tracks.get(previous_state,{}).has("palms")
	var chest: int = bones[2]
	var sway: float = .025*sin(.61*breathing)+.009*sin(1.8*breathing)
	rig.set_bone_pose_rotation(chest,rig.get_bone_pose_rotation(chest)*Quaternion(Vector3.BACK,sway*(1. if continuous else blend)))
	for side: int in 2:
		var row: Array = sockets[side]
		var slot: int = 12+7*side
		var wrist: int = bones[slot]
		var goal: Vector3 = Vector3(row[0],row[1]+ground,row[2])-rig.position
		var pole: Vector3 = Vector3(.36 if side else -.36,0.,1.)
		var pose: Transform3D = rig.get_bone_global_pose(wrist)
		var amount: float = 1. if continuous else smoothstep(.53+.07*side,1.,blend)
		var palm: Basis = Basis(Quaternion(row[3],row[4],row[5],row[6]).normalized())
		# Never drag a hand below the stage on an approach from a low seat.
		var path: Vector3 = pose.origin.lerp(goal,amount)
		path.y = maxf(path.y,goal.y)
		solve(bones[slot-2],bones[slot-1],wrist,path,pole,amount)
		pose.basis = pose.basis.orthonormalized().slerp(palm,amount)
		align_forearm(bones[slot-1],wrist,pose.basis,amount)
		preload("res://joint_rotation.gd").apply(rig,wrist,pose)

func orient(idx: int, current: Vector3, target: Vector3, weight: float) -> void:
	if not target.is_finite() or current.length_squared()<1e-10 or target.length_squared()<1e-10:
		return
	var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(idx)).basis.get_rotation_quaternion()
	var delta: Quaternion = Quaternion(current.normalized(),target.normalized())
	var local: Quaternion = rig.get_bone_pose_rotation(idx)
	rig.set_bone_pose_rotation(idx,local.slerp((parent.inverse()*delta*parent*local).normalized(),weight))

# Align forearm roll to the palm without changing elbow or wrist position.
func align_forearm(lower: int, wrist: int, palm: Basis, weight: float) -> void:
	var forearm := rig.get_bone_global_pose(lower)
	var along := (rig.get_bone_global_pose(wrist).origin-forearm.origin).normalized()
	var roll_axis := Quaternion(palm*rig.get_bone_rest(wrist).origin.normalized(),along)
	forearm.basis = forearm.basis.orthonormalized().slerp(Basis(roll_axis)*palm,weight)
	preload("res://joint_rotation.gd").apply(rig,lower,forearm)

func solve(a: int,b: int,c: int,target: Vector3,pole: Vector3,weight: float) -> void:
	if weight<=0 or not target.is_finite() or not pole.is_finite():
		return
	var start: Vector3 = rig.get_bone_global_pose(a).origin
	var joint: Vector3 = rig.get_bone_global_pose(b).origin
	var end: Transform3D = rig.get_bone_global_pose(c)
	var upper: float = start.distance_to(joint)
	var lower: float = joint.distance_to(end.origin)
	var axis: Vector3 = (target-start).normalized()
	if axis.length_squared()<.5:
		return
	var d: float = clampf(target.distance_to(start),absf(upper-lower)+0.001,upper+lower-0.0001)
	var along: float = (upper*upper-lower*lower+d*d)/(2*d)
	var normal: Vector3 = (pole-axis*pole.dot(axis)).normalized()
	if normal.length_squared()<.5:
		normal = (joint-start).slide(axis).normalized()
		if normal.length_squared()<.5:
			normal = axis.cross(Vector3.UP if absf(axis.y)<.95 else Vector3.RIGHT).normalized()
	var bend: Vector3 = along*axis+normal*sqrt(maxf(0,upper*upper-along*along))
	orient(a,joint-start,bend,weight)
	joint = rig.get_bone_global_pose(b).origin
	orient(b,rig.get_bone_global_pose(c).origin-joint,start+axis*d-joint,weight)
	var adjusted: Quaternion = rig.get_bone_global_pose(b).basis.get_rotation_quaternion().inverse()*end.basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(c,adjusted.normalized())

func tread_pose(root: Vector3, direction: int) -> void:
	# Tread centres and pitch match the eighteen boards in house.gd.
	var station: float = (root.z-5.4)/0.29
	var weight: float = smoothstep(-1.94,-0.68,station)*smoothstep(19.3,17.9,station)
	if weight<=0:
		return
	var sway: float = cos(station*PI)
	var support: float = clampf((station+1)*0.18,0,3.24)
	rig.global_position.y += weight*(support-root.y-0.078+0.018*cos(2*PI*station))
	rig.global_position.x += weight*direction*0.029*sway
	for i: int in 2:
		var side: int = 8 if i==0 else 15
		var board: float = floorf((station-i+0.5)/2)*2+i
		var swing: float = clampf(station-board-0.5,0,1)
		var lift: float = sin(PI*swing)
		var goal: Vector3 = Vector3(8.56+direction*(0.091 if i==0 else -0.091),0,0)
		var clearance: float = .073 if direction>0 else -.036
		var advance: float = smoothstep(.21,.98,swing) if direction>0 else smoothstep(.12,.95,swing)
		goal.z = 5.4+.29*(board+2*advance)-clearance
		# Lift before advancing over each nosing, then settle onto the next board.
		var rise: float = smoothstep(0,.225,swing)+smoothstep(.32,.59,swing)
		var step_height: float = clampf((board+1+rise)*.18,0,3.24)
		goal.y = step_height+.101+.047*lift*lift
		solve(bones[side-2],bones[side-1],bones[side],rig.to_local(goal),Vector3.FORWARD,weight)
		var foot: Vector3 = rig.get_bone_global_pose(bones[side]).origin
		var toe: Vector3 = rig.get_bone_global_pose(bones[side+1]).origin-foot
		var level: Vector3 = Vector3(toe.x,-.062,toe.z)
		orient(bones[side],toe,level,weight*(1-.11*lift))
		var toe_id: int = bones[side+1]
		rig.set_bone_pose_rotation(toe_id,rig.get_bone_pose_rotation(toe_id).slerp(Quaternion(Vector3.RIGHT,.16*lift),weight))
		# The navigation ramp continues past the first and last tread.
		var frame: Transform3D = rig.global_transform*rig.get_bone_global_pose(bones[side])
		var tip: Vector3 = rig.global_transform*rig.get_bone_global_pose(toe_id)*Vector3(0,-.017,-.032)
		var needed: float = 0
		for sample: Vector3 in [frame*Vector3(0,-.083,.008),frame*Vector3(0,-.076,.041),frame*Vector3(0,-.086,-.084),tip,rig.global_transform*rig.get_bone_global_pose(toe_id)*Vector3(0,-.014,-.049)]:
			var surface: float = clampf((floorf((sample.z-5.237)/.29)+1)*.18,0,3.24)
			needed = maxf(needed,surface+.002-sample.y)
		if needed>.0001:
			solve(bones[side-2],bones[side-1],bones[side],rig.to_local(frame.origin+Vector3.UP*needed),Vector3.FORWARD,1)

func slide_steps(x: float, opening: bool) -> void:
	if stance.is_empty():
		slide_start = x
		for index: int in [8,15]:
			stance.append(rig.to_global(rig.get_bone_global_pose(bones[index]).origin))
	var direction: float = 1.0 if opening else -1.0
	var cycles: float = clampf(direction*(x-slide_start)/0.4,0,6)
	var lead: int = 0 if direction*(stance[0].x-stance[1].x)>0 else 1
	for i: int in 2:
		var side: int = 8 if i==0 else 15
		var swing: float = clampf(2*fmod(cycles,1)-(0 if i==lead else 1),0,1)
		var goal: Vector3 = stance[i]
		goal.x += direction*0.4*(floorf(cycles)+smoothstep(0,1,swing))
		goal.y += 0.058*sin(PI*swing)
		solve(bones[side-2],bones[side-1],bones[side],rig.to_local(goal),Vector3.FORWARD,1)
		if swing==0 or swing==1:
			var actual: Vector3 = rig.to_global(rig.get_bone_global_pose(bones[side]).origin)
			drift = maxf(drift,Vector2(goal.x-actual.x,goal.z-actual.z).length())

func reach(handle: Vector3,weight: float, curl: bool = true) -> void:
	var hand: int = rig.find_bone("J_Bip_R_Hand")
	solve(rig.find_bone("J_Bip_R_UpperArm"),rig.find_bone("J_Bip_R_LowerArm"),hand,rig.to_local(handle),Vector3(0.6,-1,0.1),weight)
	if not curl:
		return
	# Curl the ulnar fingers first around the screen pull, leaving the
	# index free until the wrist has nearly reached the contact point.
	for digit: int in 4:
		var amount: float = smoothstep(0.74-0.09*digit,0.98-0.04*digit,weight)
		for joint: int in 3:
			var idx: int = bones[37+digit*3+joint]
			var bend: float = [0.30,0.62,0.34][joint]
			rig.set_bone_pose_rotation(idx,rig.get_bone_pose_rotation(idx)*Quaternion(Vector3.BACK,-bend*amount))
	var thumb: int = bones[49]
	rig.set_bone_pose_rotation(thumb,rig.get_bone_pose_rotation(thumb)*Quaternion(Vector3.UP,0.25*weight))
	if weight>0.98:
		contact_error = maxf(contact_error,rig.to_global(rig.get_bone_global_pose(hand).origin).distance_to(handle))

func secondary(dt: float, velocity: Vector3, yaw_step: float, quality: int) -> void:
	var dv: Vector3 = velocity-prev_velocity
	prev_velocity = velocity
	impulse += (Vector2(-dv.z,dv.x)*0.34+Vector2(0,yaw_step*1.7)).limit_length(0.27)
	impulse -= (spring*89+impulse*12)*dt
	spring = (spring+impulse*dt).limit_length(0.12)
	trail = trail.lerp(spring,1-exp(-dt*12))
	for idx: int in spring_bones:
		if dynamic_hair and rig.get_bone_name(idx).begins_with("J_Sec_Hair"):
			continue
		var amp: float = 0 if quality==0 else (0.42 if rig.get_bone_name(idx).contains("Hood") else 0.61)
		if rig.get_bone_name(idx).contains("CoatSkirt"):
			amp *= 0.4
		var bend: Vector2 = spring
		if enhanced:
			var label: String = rig.get_bone_name(idx)
			var depth: float = .85 if "Hair3" in label else (.5 if "Hair2" in label else .18)
			bend = spring.lerp(trail,depth)*(.64+depth*.68)
		rig.set_bone_pose_rotation(idx,rig.get_bone_rest(idx).basis.get_rotation_quaternion()*Quaternion.from_euler(Vector3(bend.x,0,bend.y)*amp))

var dynamic_hair: bool = false

