extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var time: float = 0.
var index: int = -1
const ORDER: Array[String] = ["Sundress","StarryDress","SwimDress","WeddingDress","SailorTop","CatTee","Hoodie","KnitDress","LilacDress","StrawberryDress","Original","Sundress"]
const TIMES: Array[float] = [0.,2.,7.,9.,13.8,15.2,16.6,18.,19.4,20.8,22.2,23.6]

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func advance() -> void:
	if not room.is_node_ready():
		return
	if time==0.:
		room.show_furniture("wardrobe")
		if not room.wardrobe.active:
			quit(1)
			return
	if time>=25.4:
		quit()
		return
	if index+1<ORDER.size() and time>=TIMES[index+1]:
		index += 1
		room.command("wear_"+ORDER[index])
		# This comparative reel shows each fitted outfit for a short slot.
		# The complete change has its own recording in review_kitten.gd.
		if room.wardrobe.changing():
			room.wardrobe.end_change(true)
			room.refresh_controls()
		print("Wearing ",ORDER[index])
	if index in [1,3]:
		var elapsed: float = time-TIMES[index]
		var turn: float = PI if elapsed>.65 and elapsed<2.88 else 0.
		room.wardrobe.turning = Room.Wardrobe.FRONT+turn*(1. if index==1 else -1.)
	var close: float = smoothstep(.6,1.35,time)-smoothstep(2.25,3.05,time)
	close += smoothstep(7.25,7.9,time)-smoothstep(9.15,9.84,time)
	close += smoothstep(13.68,14.12,time)-smoothstep(14.85,15.35,time)
	room.eye.fov = lerpf(66.,27.,close)
	time += 1./Engine.physics_ticks_per_second
