extends SceneTree
## Record the same action as the sofa panel, including standing up and sitting again.
const Room = preload("res://bedroom.gd")
var room: Room
var tick: int = 0
var settled: int = -1
var fabric: bool = "--fabric" in OS.get_cmdline_user_args()
var pace_demo: bool = "--pace-demo" in OS.get_cmdline_user_args()

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(sample)

func sample() -> void:
	if not room.is_node_ready():
		return
	if tick==0:
		room.set_clock_hour(15.5)
		room.controls.visible = pace_demo
		room.command("wardrobe")
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--outfit="):
				room.wardrobe.wear(arg.trim_prefix("--outfit="))
	# Optional close view of the same fitted garment under the mirror lights.
	if fabric and tick<210:
		var close: float = smoothstep(18.,76.,tick)-smoothstep(127.,194.,tick)
		room.eye.fov = lerpf(66.,28.,close)
		tick += 1
		return
	if tick==(210 if fabric else 0):
		room.command("sofa")
		room.command("sofa_liya")
	if pace_demo:
		var slider: HSlider = room.controls.sliders["walk_speed"]
		var t: float = tick/float(Engine.physics_ticks_per_second)
		slider.value = 1.+.4*smoothstep(1.7,2.6,t)-.6*smoothstep(3.7,4.7,t)
	if settled<0 and room.wardrobe.lounge.time==Room.Wardrobe.Lounge.SETTLED:
		settled = tick
	if settled<0:
		tick += 1
		return
	var pose: int = tick-settled
	if fabric:
		var detail: float = smoothstep(4.,63.,pose)-smoothstep(76.,132.,pose)
		room.eye.fov = lerpf(48.,27.,detail)
	if pose==42:
		room.adjust("lean",.94)
	if pose==133:
		room.command("sit")
	if pose==303:
		room.adjust("lean",.18)
		room.command("sit")
	if pose>21:
		room.angle_view.x = 2.39-.63*smoothstep(21.,144.,pose)+1.355*smoothstep(150.,401.,pose)
	tick += 1
