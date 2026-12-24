extends Node3D

# Review an optional local export without changing the companion's rig or IPC.
var actor: Node3D
var clips: AnimationPlayer
var view: Camera3D
var clock: float = 0
var stage: int = -1

func start(camera: Camera3D) -> void:
	view = camera
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var path: String = ProjectSettings.globalize_path("res://../.local/ara/candidate.glb")
	if doc.append_from_file(path,state)!=OK:
		push_error("Candidate GLB missing or invalid")
		get_tree().quit(2)
		return
	actor = doc.generate_scene(state)
	add_child(actor)
	actor.position = Vector3(0,0.035,0.65)
	var players: Array[Node] = actor.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		get_tree().quit(3)
		return
	clips = players[0]
	var rigs: Array[Node] = actor.find_children("*","Skeleton3D",true,false)
	var shapes: int = 0
	for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		shapes += mesh.get_blend_shape_count()
	print("CAST ",clips.get_animation_list()," bones ",rigs[0].get_bone_count() if rigs.size()>0 else 0," morphs ",shapes)
	view.fov = 42

func _process(dt: float) -> void:
	if not clips:
		return
	clock += dt
	var next: int = mini(3,int(clock/3))
	if stage!=next:
		stage = next
		var want: String = ["idle","wave","walk","turn_left_90"][stage]
		for label: String in clips.get_animation_list():
			if label.to_lower().replace(" ","_").begins_with(want):
				var anim: Animation = clips.get_animation(label)
				if stage==0 or stage==2:
					anim.loop_mode = Animation.LOOP_LINEAR
				clips.play(label,0.23)
				break
	var angle: float = 0.17+1.08*smoothstep(5,10,clock)
	var zoom: float = smoothstep(0.6,2.4,clock)*smoothstep(6,4.4,clock)
	var center: Vector3 = actor.position+Vector3.UP*lerpf(0.93,1.47,zoom)
	view.position = center+Vector3(sin(angle),0.04,cos(angle))*lerpf(2.72,1.08,zoom)
	view.look_at(center)
