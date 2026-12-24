extends RefCounted
## Closed set of local room intentions. No arbitrary input reaches command(),
## the desktop computer, the diary, a shell or a conversational provider.
const PLACES: Dictionary[String,String] = {
	"hallway":"hallway", "hall":"hallway", "living room":"living room", "lounge":"living room",
	"bedroom":"bedroom",
	"bed":"bed", "bedside":"bed", "sofa":"sofa", "couch":"sofa",
	"window":"window", "chair":"chair", "gaming chair":"chair",
	"desk":"desk", "computer":"desk", "pc":"desk", "door":"door",
	"sliding door":"door", "switch":"switch", "light switch":"switch",
	"wardrobe":"wardrobe", "closet":"wardrobe", "mirror":"wardrobe", "dressing room":"wardrobe"
}
const TASKS: Dictionary[String,String] = {
	"open door":"open_door", "open bedroom door":"open_door", "open hallway door":"open_door",
	"open that door":"open_door", "open this door":"open_door",
	"sit on sofa":"sofa", "sit down on sofa":"sofa", "sit on couch":"sofa",
	"sit on chair":"chair", "sit in chair":"chair", "sit at desk":"chair",
	"use computer":"desk", "use pc":"desk", "work at desk":"desk",
	"write in diary":"writing", "write in journal":"writing",
	"lie down":"bed", "lie down on bed":"bed", "lie on bed":"bed",
	"lay down on bed":"bed", "lay down":"bed", "get into bed":"bed",
	"open window":"window_on", "close window":"window_off",
	"open curtains":"curtain_on", "close curtains":"curtain_off",
	"turn on lights":"light_on", "turn off lights":"light_off",
	"turn lights on":"light_on", "turn lights off":"light_off",
	"turn on light":"light_on", "turn off light":"light_off",
	"turn on ac":"air_on", "turn off ac":"air_off",
	"get up":"liya_walk", "stand up":"liya_walk",
	"stop":"stop", "stop walking":"stop", "cancel":"stop", "wait":"stop",
	"you decide":"choose", "you choose":"choose", "do something":"choose",
	"take a break":"rest", "relax":"rest", "go somewhere":"wander"
}
const PREFIXES: Array[String] = ["walk over to ","go over to ","walk to ","go to ","head to ",
	"move to ","stand by ","stand beside ","stand near ","walk towards ","come to ","walk up to "]
var recent: Array[String] = []
var alternatives: Array[String] = []

func parse(input: String) -> String:
	if input.length()>128:
		return ""
	var words: PackedStringArray = input.to_lower().strip_edges().replace(","," ").rstrip(".!?").split(" ",false)
	var clean: PackedStringArray = []
	for word: String in words:
		if word not in ["please","liya","the","your","my"]:
			clean.append(word)
	var text: String = " ".join(clean)
	for opener: String in ["can you ","could you ","would you ","i want you to "]:
		text = text.trim_prefix(opener)
	if TASKS.has(text):
		return TASKS[text]
	for prefix: String in PREFIXES:
		if text.begins_with(prefix):
			text = text.trim_prefix(prefix)
			break
	return "near_"+PLACES[text] if PLACES.has(text) else ""

func remember(action: String) -> void:
	alternatives.clear()
	var place: String = action.trim_prefix("near_")
	if place=="guide_sofa":
		place = "sofa"
	elif place in ["writing","chair"]:
		place = "desk"
	recent.erase(place)
	recent.push_front(place)
	if recent.size()>2:
		recent.pop_back()

func rank(intent: String, hour: float, at: Vector3, locations: Dictionary[String,Vector3]) -> Array[String]:
	# An invitation to choose is a single decision, never an idle timer.
	var night: bool = hour>=21. or hour<6.
	var scores: Dictionary[String,float] = {
		"bed": 4. if night else .35, "sofa": 1.9,
		"window": .55 if night else 2.2, "desk": 2.5 if hour>=8. and hour<17. else .68
	}
	var options: Array[String] = []
	var utility: Dictionary[String,float] = {}
	for place: String in scores:
		if intent=="rest" and place not in ["bed","sofa"]:
			continue
		var distance: float = at.distance_to(locations[place])
		var score: float = scores[place]-.12*distance
		if recent.has(place):
			score -= 3. if recent.front()==place else 1.3
		if intent=="wander" and distance<1.4:
			score -= 5.
		var action: String = "near_"+place if intent=="wander" or place=="window" else place
		options.append(action)
		utility[action] = score
	options.sort_custom(func(a: String,b: String) -> bool: return utility[a]>utility[b])
	return options
