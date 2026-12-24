extends RefCounted

# Accept only named activities and world-space goals from the local planner.
# A true return means accepted, not completed. Activity.phase reports progress.
var anchors: Dictionary = {}
var interrupted: Dictionary = {}
var watching: float = 0.
var look_point: Vector3
var turning: bool = false
var reach_time: float = 0.
var hand_point: Vector3
var voice: AudioStreamPlayer
var track: Array = []

func submit(a: CharacterBody3D, kind: String, params: Dictionary) -> bool:
	var label: String = str(params.get("name",""))
	var point: Variant = params.get("point")
	if point!=null and (not point is Vector3 or not point.is_finite()):
		return false
	match kind:
		"look","turn":
			if point==null and kind=="turn":
				point = a.camera.global_position
			if point==null or a.position.distance_to(point)<.05:
				return false
			if kind=="turn" and (a.sit>.01 or a.stair_dir!=0 or a.shoes.changing or a.velocity.length()>.08 or (a.activity and a.activity.phase!="complete")):
				return false
			look_point = point
			watching = 3.5
			turning = kind=="turn"
			return true
		"emotion":
			var index: int = a.expressions.POSES.keys().find(label)
			if index<0:
				return false
			a.expressions.selected = index
			return true
		"speak":
			var audio: Variant = params.get("audio")
			var cues: Variant = params.get("events")
			if not audio is AudioStream or not cues is Array or cues.is_empty() or audio.get_length()<=0.:
				return false
			var last: float = -1.
			for row: Variant in cues:
				if not row is Array or row.size()!=3:
					return false
				for n: Variant in row:
					if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(n)):
						return false
				if row[0]<0 or row[0]<last or row[0]>audio.get_length() or row[1]!=int(row[1]) or row[1]<0 or row[1]>21 or row[2]<0:
					return false
				last = row[0]
			if not is_instance_valid(voice):
				voice = AudioStreamPlayer.new()
				a.add_child(voice)
			track = cues.duplicate(true)
			voice.stream = audio
			voice.play()
			a.speaking = audio.get_length()
			return true
		"reach":
			if point==null or not a.free3 or a.sit>.01 or a.stair_dir!=0 or a.shoes.changing or a.velocity.length()>.05 or (a.activity and a.activity.phase!="complete"):
				return false
			var shoulder: Vector3 = a.rig.to_global(a.rig.get_bone_global_pose(a.motion.bones[17]).origin)
			var local: Vector3 = a.to_local(point)
			if local.x<.035 or local.z>-.075 or shoulder.distance_to(point)>.47 or shoulder.distance_to(point)<.15:
				return false
			hand_point = point
			reach_time = 2.
			return true
		"interrupt":
			if not a.activity or not a.activity.interruptible or a.shoes.changing or a.stair_dir!=0 or a.target_name in ["ShoeTray","Pause","KitchenWork"]:
				return false
			interrupted = {"name":a.target_name,"point":a.goal}
			a.travel("Pause",a.position)
			return true
		"resume":
			if interrupted.is_empty():
				return false
			label = interrupted.name
			point = interrupted.point
		"stand":
			if a.sit<.01:
				return false
			a.travel("Pause",a.position)
			return true
		"sit":
			if label not in ["Desk","Sofa"]:
				return false
		"pickup":
			if not a.actions.has(label):
				return false
		"move":
			label = label if label in ["Explore","Visit"] else "Explore"
		"activity":
			if label in a.upper_motion.LABELS:
				if not a.fingers or a.motion.state not in ["rest","wait"] or a.shoes.changing:
					return false
				a.upper_motion.play(a.upper_motion.LABELS.find(label))
				return true
		_:
			return false
	if a.actions.has(label):
		if not is_instance_valid(a.actions[label].object):
			return false
		point = a.actions[label].point
	elif anchors.has(label):
		point = anchors[label]
	elif label=="Screen":
		point = Vector3(a.door.position.x-1.06,0,-3.385)
	elif label not in ["Visit","Explore"]:
		return false
	if point==null or not point.is_finite():
		return false
	var map: RID = a.agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map)==0:
		return false
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map,a.position,point,true)
	if path.is_empty() or path[-1].distance_to(point)>.18:
		return false
	turning = false
	reach_time = 0.
	if kind=="resume":
		interrupted.clear()
	a.travel(label,point)
	return true

func advance(a: CharacterBody3D, dt: float) -> void:
	watching = maxf(0.,watching-dt)
	reach_time = maxf(0.,reach_time-dt)
	if is_instance_valid(voice):
		if voice.playing:
			var time: float = voice.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
			a.expressions.sync_voice(track,maxf(0.,time))
		elif not track.is_empty():
			track.clear()
			a.expressions.sync_voice([], -1.)

func reach(a: CharacterBody3D) -> void:
	if reach_time>0.:
		var blend: float = smoothstep(2.,1.4,reach_time)*smoothstep(0.,.62,reach_time)
		a.motion.reach(hand_point,blend,false)
