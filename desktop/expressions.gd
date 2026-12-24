extends RefCounted

# Each row combines independent shapes from Free3's original face mesh.
const POSES: Dictionary = {
	"Automatic": {},
	"Neutral": {},
	"Soft smile": {"BRW_Fun":.4,"EYE_Fun":.28,"MTH_Fun":.72},
	"Delighted": {"BRW_Joy":.85,"EYE_Joy_L":.52,"EYE_Joy_R":.52,"MTH_Joy":.8},
	"Laughing": {"BRW_Joy":.98,"EYE_Joy_L":1.0,"EYE_Joy_R":1.0,"MTH_Joy":.85},
	"Playful wink": {"BRW_Fun":.78,"EYE_Joy_L":1.0,"MTH_Fun":.93},
	"Shy": {"BRW_Sorrow":.44,"EYE_Fun":.31,"MTH_Fun":.52,"MTH_Small":.23},
	"Curious": {"BRW_Surprised":.56,"EYE_Surprised":.32,"MTH_U":.18},
	"Surprised": {"BRW_Surprised":.94,"EYE_Surprised":.9,"MTH_Surprised":.79},
	"Startled": {"BRW_Surprised":.76,"BRW_Sorrow":.22,"EYE_Surprised":.97,"MTH_A":.53},
	"Confused": {"BRW_Sorrow":.65,"EYE_Surprised":.26,"MTH_Down":.34,"MTH_O":.13},
	"Skeptical": {"BRW_Angry":.42,"EYE_Angry":.53,"MTH_Small":.34,"MTH_Down":.23},
	"Focused": {"BRW_Angry":.34,"EYE_Angry":.21,"MTH_Close":.35},
	"Annoyed": {"BRW_Angry":.66,"EYE_Angry":.63,"MTH_Angry":.54,"MTH_Small":.21},
	"Angry": {"BRW_Angry":.98,"EYE_Angry":.87,"MTH_Angry":.91},
	"Worried": {"BRW_Sorrow":.83,"EYE_Close":.13,"MTH_Sorrow":.42},
	"Sad": {"BRW_Sorrow":1.0,"EYE_Close":.34,"MTH_Sorrow":.87},
	"Disappointed": {"BRW_Sorrow":.78,"EYE_Close":.68,"MTH_Angry":.66,"MTH_Down":.25},
	"Sleepy": {"BRW_Sorrow":.34,"EYE_Close":.59,"MTH_U":.12},
	"Yawning": {"BRW_Sorrow":.64,"EYE_Close":.98,"MTH_O":.68,"MTH_A":.28},
	"Peaceful": {"BRW_Fun":.23,"EYE_Close":1.0,"MTH_Fun":.34},
}
const VOWELS: Array[String] = ["MTH_A","MTH_I","MTH_U","MTH_E","MTH_O"]
var selected: int = 0
var indices: Dictionary = {}
var weights: Dictionary = {}
var tilt: float = 0
var nod: float = 0
var blink: float = 0
var smile: float = 0
var speech: float = 0
var time: float = 0
var since: float = 0
var previous: String = ""
var cues: Array = []
var voice_time: float = -1.
var lids: Vector2 = Vector2.ZERO
var visemes: PackedFloat32Array = PackedFloat32Array([0.,0.,0.,0.,0.])
# SAPI groups projected to the five mouth shapes present in Free3.
const MOUTH: Array[int] = [-1,0,0,4,3,0,1,2,4,0,4,0,0,3,1,1,1,1,3,1,3,-1]

func sync_voice(events: Array, seconds: float) -> void:
	cues = events
	voice_time = seconds

func articulate(dt: float, voice: float) -> void:
	var goal: PackedFloat32Array = PackedFloat32Array([0.,0.,0.,0.,0.])
	var closed: bool = false
	if voice_time>=0 and voice>0:
		for cue: Array in cues:
			var t: float = voice_time-float(cue[0])
			if t<-.055:
				break
			var id: int = int(cue[1])
			var duration: float = float(cue[2])
			if id<0 or id>=MOUTH.size() or t>duration+.045:
				continue
			var vowel: int = MOUTH[id]
			if vowel<0:
				closed = closed or (t>=0 and t<duration*.86)
			else:
				var env: float = smoothstep(-.055,.015,t)*smoothstep(duration+.045,duration*.66,t)
				goal[vowel] = maxf(goal[vowel],env*(.72 if id<13 else .23))
	speech = 0.
	for i: int in 5:
		visemes[i] = lerpf(visemes[i],0. if closed else goal[i]*voice,1.-exp(-dt*(44. if closed else 26.)))
		speech += visemes[i]
	if speech>.88:
		for i: int in 5:
			visemes[i] *= .88/speech
		speech = .88

func bind(face: MeshInstance3D) -> void:
	for row: Dictionary in POSES.values():
		for key: String in row:
			indices[key] = face.find_blend_shape_by_name(key)
	for key: String in VOWELS:
		indices[key] = face.find_blend_shape_by_name(key)
	for key: String in ["EYE_Close_L","EYE_Close_R"]:
		indices[key] = face.find_blend_shape_by_name(key)
	for key: String in indices:
		weights[key] = 0.0

func cycle(delta: int) -> String:
	selected = posmod(selected+delta,POSES.size()) if delta else 0
	return POSES.keys()[selected]

func update(dt: float, face: MeshInstance3D, context: String, closure: float, sleep: float, voice: float) -> void:
	time += dt
	var label: String = POSES.keys()[selected] if selected else context
	if sleep>.25:
		label = "Peaceful"
	if previous!=label:
		since = 0
		previous = label
	since += dt
	var targets: Dictionary = POSES[label].duplicate()
	var lean: float = 0
	var pitch: float = 0
	match label:
		"Automatic":
			targets["MTH_Fun"] = .14+.08*sin(time*1.58)
			targets["BRW_Fun"] = .11+.08*cos(time*1.05)
		"Delighted":
			# Brief cheek lift, then hold eye contact and soften the smile.
			var greeting: float = smoothstep(.09,.43,since)*smoothstep(1.34,.61,since)
			targets["EYE_Joy_L"] = .07+.27*greeting
			targets["EYE_Joy_R"] = .09+.23*greeting
			targets["MTH_Joy"] = .28+.31*greeting
			targets["MTH_Fun"] = .31
			targets["BRW_Joy"] = .47+.18*greeting
		"Laughing":
			targets["MTH_Joy"] = .78+.19*sin(time*15)
			pitch = .08+.034*sin(time*15)
		"Playful wink":
			lean = -.13
			targets["EYE_Joy_L"] = smoothstep(.08,.26,since)*smoothstep(1.12,.85,since)
		"Curious","Confused":
			lean = .125
		"Shy","Sad","Disappointed","Sleepy":
			pitch = -.108
			lean = -.058
		"Surprised","Startled":
			pitch = .08*exp(-since*1.4)
		"Yawning":
			pitch = .14
		"Skeptical":
			lean = -.105
	tilt = lerpf(tilt,lean,1-exp(-dt*6))
	nod = lerpf(nod,pitch,1-exp(-dt*7))
	blink = maxf(closure,sleep)
	articulate(dt,voice*(1-sleep))
	lids.x = lerpf(lids.x,blink,1.-exp(-dt*65.))
	lids.y = lerpf(lids.y,blink,1.-exp(-dt*43.))
	var split: bool = indices.EYE_Close_L>=0 and indices.EYE_Close_R>=0
	for key: String in indices:
		var rate: float = 12 if key.begins_with("BRW") else 9
		if key.begins_with("EYE_Joy_"):
			rate = 28
		var amount: float = lerpf(weights[key],targets.get(key,0.0),1-exp(-dt*rate))
		weights[key] = amount
		if key.begins_with("EYE"):
			amount *= 1.-blink
			if split and key in ["EYE_Close_L","EYE_Close_R"]:
				amount += lids.x if key.ends_with("_L") else lids.y
			elif not split and key=="EYE_Close":
				amount += blink
		elif key.begins_with("MTH"):
			var slot: int = VOWELS.find(key)
			amount = amount*(1-speech)+(visemes[slot] if slot>=0 else 0.)
		if indices[key]>=0:
			face.set_blend_shape_value(indices[key],clampf(amount,0,1))
	smile = weights["MTH_Fun"]+weights["MTH_Joy"]
