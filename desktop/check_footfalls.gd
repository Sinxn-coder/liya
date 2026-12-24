extends SceneTree
## Verify quiet local steps independently of the machine's audio driver.
const Steps = preload("res://footfalls.gd")
var failed: bool

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func run() -> void:
	var steps: Steps = Steps.new()
	root.add_child(steps)
	await process_frame
	steps.random.seed = 6301
	if steps.samples.size()!=16:
		push_error("Incomplete footstep bank")
		quit(1)
		return
	var peak: float
	var loudest: float = -100.
	var rug: float = 0.
	var wood: float = 0.
	var previous: Array[int] = []
	for n: int in 48:
		var on_rug: bool = n%2==0
		var now: float = n*.44
		steps.contact(n%2,Vector3.ZERO,.015 if on_rug else 0.,1.,.82,now,-1)
		var player: AudioStreamPlayer3D = steps.players[n%4]
		var variant: int = steps.samples.find(player.stream)
		verify(on_rug==(variant>=8),"Wrong surface bank")
		verify(variant%8 not in previous,"Repeated a recent contact")
		previous.append(variant%8)
		if previous.size()>3:
			previous.pop_front()
		var gain: float = minf(player.max_db,player.volume_db)
		loudest = maxf(loudest,gain)
		if on_rug:
			rug += gain
		else:
			wood += gain
		var pcm: PackedByteArray = steps.samples[variant].data
		for i: int in range(0,pcm.size(),2):
			var x: float = absf(float(pcm.decode_s16(i))/32768.)
			peak = maxf(peak,x*db_to_linear(gain))
			if i>=12960 and x>.0001:
				verify(false,"Sound extends past 270 ms")
				break
		steps.contact(n%2,Vector3.ZERO,0.,1.,.8,now+.05,-1)
		steps.contact(1-n%2,Vector3.ZERO,0.,.1,.044,now+.16,-1)
		verify(steps.count==n+1,"Duplicate impact or a tiny stance correction was audible")
	verify(loudest<=-26. and peak<.022 and peak>.001,"Footfall level outside quiet range")
	verify((wood-rug)/24.>4.,"Insufficient attenuation on the rug")
	print("Footstep peak dBFS ",linear_to_db(peak)," rug reduction dB ",(wood-rug)/24.)
	print("FOOTFALLS passed ",not failed)
	quit(int(failed))
