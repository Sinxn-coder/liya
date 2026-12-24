extends Node3D
## The second half of the local recording softens the sole and board
## resonance for the rugs. See CREDITS.md for the original recordings.
const BANK: String = "res://room_steps.wav"
const VARIANTS: int = 8
const BYTES: int = 8640*2
var players: Array[AudioStreamPlayer3D] = []
var samples: Array[AudioStreamWAV] = []
var count: int = 0
var random: RandomNumberGenerator = RandomNumberGenerator.new()
var recent: Array[int] = []
var last: Vector2 = Vector2(-10.,-10.)

func _ready() -> void:
	random.randomize()
	var bank: AudioStreamWAV
	if FileAccess.file_exists(BANK):
		bank = AudioStreamWAV.load_from_file(BANK)
	else:
		bank = load(BANK) as AudioStreamWAV
	if not bank or bank.stereo or bank.mix_rate!=24000 or bank.format!=AudioStreamWAV.FORMAT_16_BITS or bank.data.size()!=BYTES*2*VARIANTS:
		push_warning("Footstep audio unavailable")
		return
	var pcm: PackedByteArray = bank.data
	for i: int in 2*VARIANTS:
		var sample: AudioStreamWAV = AudioStreamWAV.new()
		sample.mix_rate = bank.mix_rate
		sample.format = bank.format
		sample.data = pcm.slice(i*BYTES,(i+1)*BYTES)
		samples.append(sample)
	for i: int in 4:
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		add_child(player)
		player.top_level = true
		player.unit_size = 1.65
		# Near-camera views should never amplify a slipper into a knock.
		player.max_db = -26.
		player.panning_strength = .58
		players.append(player)

func contact(i: int, point: Vector3, floor_y: float, impact: float, stride: float, now: float, shoe: int) -> void:
	if samples.is_empty() or now-last[i]<.205 or now-last[1-i]<.114 or stride<.077:
		return
	last[i] = now
	var sill: bool = (absf(point.x-2.39)<.225 and absf(point.z+1.30)<.55) or (absf(point.x-1.058)<.50 and absf(point.z+2.689)<.14)
	var rug: bool = not sill and floor_y>.004
	var variant: int = random.randi_range(0,VARIANTS-1)
	while variant in recent:
		variant = (variant+1)%VARIANTS
	recent.append(variant)
	if recent.size()>3:
		recent.pop_front()
	var shuffle: float = 1.-smoothstep(.08,.62,stride)
	var foam: bool = shoe in [1,2]
	var player: AudioStreamPlayer3D = players[count%players.size()]
	player.global_position = point
	player.stream = samples[variant+(VARIANTS if rug else 0)]
	player.pitch_scale = random.randf_range(.975,1.047)+.046*(impact-.5)+.024*i+(.026 if sill else 0.)
	player.volume_db = -31.+5.*impact-8.*shuffle+random.randf_range(-1.3,1.1)
	player.volume_db -= (5. if rug else 0.)+(1.6 if foam else 0.)
	count += 1
	# Retain the soft brush on a pivot, skipping the heel transient.
	if DisplayServer.get_name()!="headless":
		player.play(.078*shuffle)
