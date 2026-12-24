extends RefCounted

const Agent = preload("res://liya.gd")
const Home = preload("res://house.gd")
var save_path := "user://life-v1.json"
var needs := {"energy":0.52,"curiosity":0.65,"hunger":0.28,"boredom":0.58,"play":0.48,"affection":0.25,"trust":0.25,"familiarity":0.12}
var recent: Array = []
var interest := ""
var goal := ""
var unfinished := ""
var remaining := 0.0
var credit := 0.0
var mood := "curious"
var stage := "choose"
var target := Vector3.ZERO
var checkpoint := Vector3.ZERO
var stalled := 0.0
var retries := 0
var rng := RandomNumberGenerator.new()
var testing := false
var initialized := false
var wait := 0.0
var saving := 0.0
var costs: Dictionary = {}

func start(test: bool) -> void:
	testing = test
	initialized = true
	if test:
		rng.seed = 955
		return
	rng.randomize()
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is not Dictionary:
		return
	for key: String in needs:
		if typeof(data.get(key)) in [TYPE_INT,TYPE_FLOAT]:
			needs[key] = clampf(data[key],0,1)
	if data.get("recent") is Array:
		recent = data.recent.slice(0,4)
	interest = str(data.get("interest",""))
	unfinished = str(data.get("resume",""))
	credit = clampf(float(str(data.get("seconds",0))),0,90)

func save() -> void:
	if testing or not initialized:
		return
	var state := needs.duplicate()
	state.merge({"recent":recent,"interest":interest,"mood":mood,"resume":goal if goal!="" else unfinished,"seconds":remaining if goal!="" else credit})
	var file := FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(state))
		file.close()
		DirAccess.rename_absolute(save_path+".tmp",save_path)

func conversation(reply: String) -> void:
	needs.familiarity = minf(1,needs.familiarity+.015)
	var topics := {"garden":"Garden","book":"Reading","tea":"Tea","relax":"Sofa","kitchen":"Kitchen"}
	for word: String in topics:
		if reply.to_lower().contains(word):
			interest = topics[word]
			break

func appreciate() -> void:
	needs.affection = minf(1,needs.affection+.023)
	needs.trust = minf(1,needs.trust+.01)
	save()

func pause() -> void:
	if goal!="":
		unfinished = goal
		credit = remaining
		goal = ""
		stage = "choose"
		save()

func distance(nav: RID, origin: Vector3, p: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(nav,origin,p,true)
	if path.size()<2 or path[-1].distance_to(p)>.16:
		return INF
	var cost := 0.0
	for i: int in range(1,path.size()):
		cost += path[i].distance_to(path[i-1])
	return cost

func choose(a: Agent, home: Home, user: Vector3) -> void:
	var nav := a.agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav)==0:
		return
	mood = "tired" if needs.energy<.32 else ("playful" if needs.play>.67 else "curious")
	var weights := {"Sofa":1.38*(1-needs.energy),"Desk":.25+needs.curiosity*.35,"Kitchen":needs.hunger,"Reading":needs.curiosity,"Tea":.4+.35*needs.hunger,"Garden":.33+.65*needs.boredom,"Explore":needs.boredom+.24*needs.play,"Visit":.2+needs.affection*.4+needs.familiarity*.2+needs.trust*.2}
	var slots := home.anchors.duplicate()
	slots.erase("Balcony")
	for key: String in home.actions:
		if is_instance_valid(home.actions[key].object):
			slots[key] = home.actions[key].point
			weights[key] = .34+.46*needs.play
	for i: int in 12:
		var sample := Vector3(rng.randf_range(-5,10),0,rng.randf_range(-8.8,10))
		var p := NavigationServer3D.map_get_closest_point(nav,sample)
		if p.distance_to(sample)<.14 and p.distance_to(a.position)>2 and absf(p.z+4)>1:
			slots.Explore = p
			break
	if user.y<.5:
		var near := user+user.direction_to(a.position)*1.55
		near.y = 0
		if NavigationServer3D.map_get_closest_point(nav,near).distance_to(near)<.12:
			slots.Visit = near
	var best := -INF
	for key: String in slots:
		var p: Vector3 = slots[key]
		if p.distance_to(user)<.78 or p.distance_to(a.position)<.85 or costs.get(key,0)>0:
			continue
		if home.door.position.x<1 and a.position.z < -4 and p.z > -4:
			continue
		var length := distance(nav,a.position,p)
		if not is_finite(length):
			continue
		var score: float = weights[key]-length*.021+rng.randf_range(-.14,.14)
		if key in recent:
			score -= .88-.18*recent.find(key)
		if key==interest:
			score += .28
		if key==unfinished:
			score += .85
		if score>best:
			best = score
			goal = key
			target = p
	if goal=="":
		wait = 2
		return
	remaining = credit if goal==unfinished and credit>0 else rng.randf_range(12,33)
	if goal==unfinished:
		unfinished = ""
		credit = 0
	retries = 0
	a.cruise = clampf(.82+.41*needs.energy+.12*needs.play,.82,1.23)
	stage = "open" if target.z < -4 and home.door.position.x<1 else "travel"
	if testing:
		print("CHOOSE ",goal," ",target," utility ",snappedf(best,.01)," ",mood," ",stage)
	dispatch(a)
	save()

func dispatch(a: Agent) -> void:
	checkpoint = a.position
	stalled = 0
	var name: String = "Screen" if stage=="open" else goal
	var kind: String = "move" if name in ["Explore","Visit"] else "activity"
	if not a.request_intent(kind,{"name":name,"point":target}):
		costs[goal] = 15.
		goal = ""
		stage = "choose"

func tick(dt: float, a: Agent, home: Home, user: Vector3) -> void:
	wait -= dt
	if wait>0:
		return
	wait = .25
	var delta := .25*(6 if testing else 1)
	for key: String in costs:
		costs[key] -= .25
	for key: String in ["curiosity","hunger","boredom","play"]:
		needs[key] = minf(1,needs[key]+delta*(.002 if key=="hunger" else .004))
	needs.energy = maxf(0,needs.energy-delta*.0017)
	saving += .25
	if saving>5:
		save()
		saving = 0
	if goal=="":
		choose(a,home,user)
		return
	if not a.activity or a.stair_dir!=0:
		return
	if goal=="Kitchen" and home.kitchen.worker.busy:
		return
	var kitchen_done := goal=="Kitchen" and stage in ["prepare","enjoy"] and a.target_name=="KitchenWork"
	if a.activity.phase=="complete" and (kitchen_done or a.target_name==("Screen" if stage=="open" else goal)):
		if stage=="open":
			stage = "travel"
			dispatch(a)
			return
		if goal=="Kitchen" and stage=="travel" and a.fingers:
			var options := ["Tumbler","Espresso","Plates"]
			if not home.kitchen.serving:
				options.append("Hob")
			home.kitchen.request(a,options[rng.randi_range(0,options.size()-1)])
			if home.kitchen.worker.busy:
				stage = "prepare"
				return
		if stage!="enjoy":
			stage = "enjoy"
			if goal=="Visit":
				a.greeting = 2.8
			if testing:
				print("ARRIVE ",goal," gap ",a.position.distance_to(target))
		remaining -= delta
		if goal in ["Sofa","Tea","Desk"]:
			needs.energy = minf(1,needs.energy+delta*.034)
		if remaining<=0:
			match goal:
				"Garden","Explore": needs.boredom = .09
				"Reading","Desk": needs.curiosity = .05
				"Kitchen","Tea": needs.hunger = .1
				"Visit","Cup": needs.play = .12
			recent.push_front(goal)
			recent.resize(mini(4,recent.size()))
			if interest==goal:
				interest = ""
			goal = ""
			stage = "choose"
			save()
		return
	if checkpoint.distance_to(a.position)>.18 or not a.activity.interruptible:
		checkpoint = a.position
		stalled = 0
	else:
		stalled += .25
	if stalled>3 or a.activity.phase=="blocked":
		retries += 1
		if retries>1 or a.activity.phase=="blocked":
			if testing:
				print("BLOCKED ",goal," ",a.position)
			costs[goal] = 60
			goal = ""
			stage = "choose"
		else:
			dispatch(a)
