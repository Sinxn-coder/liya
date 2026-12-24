extends SceneTree
const Room = preload("res://bedroom.gd")
const Lounge = Room.Wardrobe.Lounge
var room: Room
var failed: bool = false

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func step() -> void:
	room.wardrobe.advance(1./60.)
	room.sofa.advance(1./60.)
	room.update_view()

func back_overlap() -> float:
	var mesh: MeshInstance3D = room.sofa.find_child("Backs",true,false) as MeshInstance3D
	var samples: PackedVector3Array = room.sofa.backs[0].get_shader_parameter("contact")
	var depth: float = 0.
	for section: int in mesh.mesh.get_surface_count():
		var points: PackedVector3Array = mesh.mesh.surface_get_arrays(section)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in points:
			if p.z<=-.18:
				continue
			for q: Vector3 in samples:
				var d: Vector3 = p-q
				depth = maxf(depth,d.z-3.9*(d.x*d.x+d.y*d.y))
	return depth

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	room.wardrobe.wear("Original")
	room.command("sofa")
	room.command("sofa_liya")
	var a: Lounge = room.wardrobe.lounge
	if not a.active:
		push_error("Sofa needs the reviewed LIYA model")
		quit(1)
		return
	var last: Array[Vector3] = []
	var feet: Array[Vector3] = []
	var ids: Array[int] = [0,5,7,8,11,12,14,15,18,19]
	var peak: float = 0.
	var slipped: float = 0.
	var reach: float = 0.
	var width: float = INF
	var low: float = INF
	var premature: bool = false
	var previous: float = 0.
	for tick: int in 386:
		a.reach_error = 0.
		step()
		for i: int in ids.size():
			var p: Vector3 = a.to_global(a.joint(ids[i]))
			if tick==0:
				last.append(p)
			peak = maxf(peak,last[i].distance_to(p))
			last[i] = p
		if a.time<1.24 and room.sofa.weight>.0001:
			premature = true
		if a.time>0.:
			width = minf(width,a.joint(14).x-a.joint(7).x)
			for i: int in 2:
				var foot: Vector3 = a.joint(8+i*7)
				if feet.size()<2:
					feet.append(foot)
				if a.time<1.5:
					slipped = maxf(slipped,feet[i].distance_to(foot))
				low = minf(low,foot.y-feet[i].y)
			if a.time>1.32:
				reach = maxf(reach,a.reach_error)
		verify(room.sofa.weight>=previous,"Seat rebounded during descent")
		previous = room.sofa.weight
	print("SOFA peak mm ",peak*1000.," slip mm ",slipped*1000.," arm error mm ",reach*1000.," knees ",width)
	verify(peak<.081 and width>.15,"Discontinuous motion or crossed knees")
	verify(slipped<.001 and low>-.001,"The planted feet moved")
	verify(reach<.003,"Hands cannot reach the thighs")
	verify(not premature and a.time==Lounge.SETTLED and room.sofa.weight==1. and not room.sofa.seated,"Seat timing failed")
	var w: Room.Wardrobe = room.wardrobe
	verify(w.shorts_mesh.get_surface_override_material(w.shorts_surface)==w.shorts_original and not w.tee.bottoms.cloth.visible,"Expected only the original shorts")
	verify(room.sofa.fitting and back_overlap()==0.,"Backrest pressed before contact")
	var hip: Vector3 = a.joint(0)
	room.adjust("lean",0.)
	for tick: int in 110:
		step()
	verify(back_overlap()==0.,"Backrest loaded across a gap")
	room.adjust("lean",1.)
	room.adjust("side",1.)
	for tick: int in 100:
		step()
	var depth: float = back_overlap()
	print("Backrest overlap at full recline mm ",1000.*depth)
	verify(depth>.001 and depth<.065,"Recline missed or clipped through the back cushion")
	verify(a.joint(0).x>hip.x+.055 and a.joint(0).z>hip.z+.05,"Seated weight shift missing")
	verify(absf(a.to_global(a.joint(0)).x-room.sofa.global_position.x+room.sofa.loading.x)<.002,"Pressure off centre")
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	room.shortcut(space)
	for tick: int in 160:
		step()
	verify(a.time==0. and room.sofa.weight==0. and a.joint(0).y>.8,"Did not stand")
	room.shortcut(space)
	for tick: int in 90:
		step()
	verify(room.sofa.weight>.5,"Could not sit again")
	room.command("walk")
	verify(not a.active and not room.wardrobe.active and not room.sofa.actor_load,"Did not exit")
	verify(not w.tee.bottoms.cloth.visible and not w.actor.body_skin.get_shader_parameter("under_shorts"),"Sofa outfit leaked into Walk")
	verify(room.wardrobe.choice=="Original","Lost previous wardrobe choice")
	room.eye.position = Room.SOFA_CENTER+Vector3(.29,1.35,-1.67)
	var target: Vector3 = Room.SOFA_CENTER+Vector3(-.15,.445,-.17)
	room.eye.look_at(target)
	room.click_object(room.eye.unproject_position(target))
	verify(a.active and room.mode=="sofa" and a.mark.x<Room.SOFA_CENTER.x,"Walk did not pick the left seat")
	for tick: int in 366:
		step()
	verify(a.time==Lounge.SETTLED and room.sofa.weight==1.,"Side seat failed")
	room.command("wardrobe")
	verify(room.resume_walk and a.active,"Skipped standing up from the side seat")
	for tick: int in 1200:
		await physics_frame
		room._physics_process(1./60.)
		if room.mode=="wardrobe":
			break
	verify(room.mode=="wardrobe" and w.position.distance_to(w.CENTER)<.01,"Did not walk back to the wardrobe")
	verify(not a.active and room.sofa.weight==0. and not room.sofa.seat[0].get_shader_parameter("fitted"),"Wardrobe interruption failed")
	room.command("walk")
	room.command("sofa")
	room.command("sit")
	for tick: int in 95:
		room.sofa.advance(1./60.)
	verify(room.sofa.blend==1. and room.sofa.weight>.99,"Lost the first-person seat")
	print("SOFA LIYA passed ",not failed)
	quit(int(failed))
