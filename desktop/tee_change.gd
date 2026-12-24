extends "res://seated_rig.gd"
## Wardrobe changes. Grip and foot targets use metres in the
## wardrobe's turning frame. The hook and planted soles stay in room space.
const Studio = preload("res://dressing_room.gd")
# Half-width of the hanging loops. Sleeved garments are held at the seam.
const LOOPS: Dictionary[String,float] = {
	"Sundress":.118,"StarryDress":.118,"SwimDress":.112,"Swimsuit":.112,"WeddingDress":.122
}
var target: String = ""
var pivot: Vector3
var pickup: Vector3
var width: float
const Route = preload("res://wardrobe_walk.gd")
var route: Route = Route.new()
var facing: float
var near_side: int
var contacts: Dictionary[String,PackedVector3Array] = {}
var rail_span: Vector3
const TAKE: float = 1.96
const GATHER: float = 5.26
const RETURN: float = Route.HOME
const END: float = 10.45
const Zipper = preload("res://sweater_zip.gd")
var zip: Zipper = Zipper.new()
const STOOL: Vector3 = Vector3(4.65,.515,-.10)
const Shorts = preload("res://shorts_change.gd")
const FACE_STOOL: float = 3.502
const RELEASE: float = 6.20
const DROP: float = .414
const PUT_AWAY: float = 7.15
const HOLD: Array[Vector4] = [
	Vector4(25,54,34,-3),Vector4(33,59,38,-1),Vector4(38,64,40,3),
	Vector4(44,62,41,6),Vector4(21,26,16,5)
]
var bottoms: Shorts = Shorts.new()
var running: bool = false
var aligning: bool = false
var time: float = 0.
var previous: String
var handed: bool = false
var actor: Actor
var studio: Studio
var worn: MeshInstance3D
var carried: MeshInstance3D
var hanging: MeshInstance3D
var hang_materials: Array[ShaderMaterial] = []
var fabric_weight: float
var outgoing: MeshInstance3D
var outer: Array[ShaderMaterial] = []
var removing: bool = false
var elapsed: float = 0.
var stored: String = ""
var set_key: String
var release_point: Vector3
var pads: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var moving: Array[ShaderMaterial] = []
var lining: Dictionary[int,ShaderMaterial] = {}
var insert: ShaderMaterial
var shorts_fit: ArrayMesh
var shoulder: Vector3
var half_span: float
var grip_error: float
var hem_lag: Vector2
var lag_speed: Vector2
var previous_speed: Vector3
var last_hold: Vector3

func _ready() -> void:
	add_child(zip)

func zip_active() -> bool:
	return (previous if removing else target)=="Original" and (removing or handed) and not bottoms.active

func pattern_data(arrays: Array, sweater: bool) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var flat: PackedFloat32Array = PackedFloat32Array()
	flat.resize(4*vertices.size())
	for j: int in vertices.size():
		var p: Vector3 = vertices[j]
		flat[4*j] = p.x
		flat[4*j+1] = p.y
		flat[4*j+2] = p.z
		flat[4*j+3] = float(absf(p.x)>.142 and p.y>1.17) if sweater else colors[j].g
	arrays[Mesh.ARRAY_CUSTOM0] = flat

func shoulder_contacts(key: String, axis: Basis) -> PackedVector3Array:
	if contacts.has(key):
		return contacts[key]
	# Find a real stitch on the viewer-facing side of the loop or sleeve.
	# A fold on one shoulder can be several centimetres off the plane
	# of the other. Keep both depths when freeing the garment.
	var guess: Vector3 = Vector3(LOOPS[key]-.014,-.050,.023) if key in LOOPS else Vector3(.148,-.073,.024)
	var nearest: Array[Vector3] = [guess,guess]
	var distances: Vector2 = Vector2(INF,INF)
	var mesh: Mesh = studio.rail[key].mesh
	for i: int in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in vertices:
			if point.y<pivot.y-.135:
				continue
			var local: Vector3 = axis*(point-pivot)
			var side: int = 0 if local.x<0. else 1
			local.x = absf(local.x)
			var d: float = local.distance_squared_to(guess)
			if d<distances[side]:
				distances[side] = d
				nearest[side] = local
	nearest[0].x *= -1.
	contacts[key] = PackedVector3Array(nearest)
	return contacts[key]

func bind_actor(source: Actor, room: Studio, fitted: MeshInstance3D, key: String) -> void:
	actor = source
	rig = actor.rig
	motion = actor.motion
	studio = room
	worn = fitted
	target = key
	if carried:
		carried.queue_free()
		carried = null
	if hanging:
		hanging.queue_free()
		hanging = null
	hang_materials.clear()
	moving.clear()

func prepare(source: Actor, room: Studio, fitted: MeshInstance3D, body: MeshInstance3D,
		key: String, pattern: Mesh, center: Vector3, front: float) -> void:
	bind_actor(source,room,fitted,key)
	if key=="RoseSet":
		facing = FACE_STOOL
		return
	pivot = studio.hangers[key].position
	var far_bank: bool = pivot.z>Studio.MID
	facing = PI if far_bank else 0.
	near_side = 1 if far_bank else 0
	var axis: Basis = Basis(Vector3.UP,-studio.angles[key])
	var grip: PackedVector3Array = shoulder_contacts(key,axis)
	var seam: Vector3 = (grip[0]+grip[1])*.5
	rail_span = (grip[1]-grip[0])*.5
	width = rail_span.x
	pickup = pivot+seam.rotated(Vector3.UP,facing)
	var approach: Vector3 = Vector3(pivot.x,0.,pivot.z)+Vector3.BACK.rotated(Vector3.UP,facing)*.480-center
	route.plan(approach,facing,front)
	fabric_weight = 1.42 if key in ["Hoodie","Original","KnitDress","WeddingDress"] else (.77 if key in LOOPS else 1.)
	# Carry the actual hanging panels and prints into the aisle. No rig
	# weights are needed until she threads her arms into the gathered cut.
	var item: MeshInstance3D = studio.rail[key]
	var flat: Transform3D = Transform3D(axis,-(axis*pivot)-seam)
	hanging = MeshInstance3D.new()
	hanging.name = "HeldRailCut"
	hanging.mesh = item.mesh
	hanging.extra_cull_margin = 7.
	hanging.hide()
	add_child(hanging)
	for i: int in item.mesh.get_surface_count():
		var cloth: ShaderMaterial = item.get_active_material(i).duplicate() as ShaderMaterial
		cloth.set_shader_parameter("rail_carry",true)
		cloth.set_shader_parameter("rail_bind",flat)
		cloth.set_shader_parameter("rail_length",pickup.y-item.get_aabb().position.y)
		cloth.set_shader_parameter("rail_span",rail_span)
		cloth.set_shader_parameter("tee_onepiece",key=="Swimsuit")
		hang_materials.append(cloth)
		hanging.set_surface_override_material(i,cloth)
	carried = transfer(key,body if key=="Original" else fitted,pattern,false,moving)
	carried.hide()

func clear_stool() -> void:
	stored = ""
	if outgoing:
		outgoing.hide()
		outgoing.queue_free()
		outgoing = null
	outer.clear()

func transfer(key: String, source: MeshInstance3D, pattern: Mesh, removing_it: bool,
		materials: Array[ShaderMaterial]) -> MeshInstance3D:
	# Both directions use the real fitted surfaces and rig weights. CUSTOM0
	# preserves the garment's flat pattern while its vertices are skinned.
	var sweater: bool = key=="Original"
	var shell: ArrayMesh = ArrayMesh.new()
	var bottom: float = 1.
	var sleeve: float = .241
	for i: int in pattern.get_surface_count():
		var material: Material = source.get_active_material(i) if sweater else pattern.surface_get_material(i)
		var original: ShaderMaterial = material as ShaderMaterial
		if not original or (sweater and original!=actor.hem.sweater):
			continue
		if not sweater and original.get_shader_parameter("finish")==35:
			continue
		var cloth: ShaderMaterial = original.duplicate() as ShaderMaterial
		cloth.set_shader_parameter("tee_removed",removing_it)
		cloth.set_shader_parameter("tee_print",key=="CatTee")
		cloth.set_shader_parameter("tee_loops",key in LOOPS)
		cloth.set_shader_parameter("tee_onepiece",key=="Swimsuit")
		cloth.set_shader_parameter("tee_transfer",true)
		if sweater:
			cloth.set_shader_parameter("replaced",false)
		else:
			cloth.set_shader_parameter("has_skirt",false)
			cloth.set_shader_parameter("top_motion",Vector4.ZERO)
			cloth.set_shader_parameter("top_stride",Vector2.ZERO)
		var arrays: Array = pattern.surface_get_arrays(i)
		pattern_data(arrays,sweater)
		if sweater:
			zip.separate(arrays,source.skin)
		var cut: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		for j: int in range(0,cut.size(),4):
			bottom = minf(bottom,cut[j+1])
			if cut[j+3]>.5:
				sleeve = maxf(sleeve,absf(cut[j]))
		shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		shell.surface_set_material(shell.get_surface_count()-1,cloth)
		materials.append(cloth)
	for mat: ShaderMaterial in materials:
		mat.set_shader_parameter("tee_sleeve",sleeve)
		mat.set_shader_parameter("tee_bottom",bottom)
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = "FoldedOutfit" if removing_it else "CarriedOutfit"
	piece.mesh = shell
	piece.skin = source.skin
	piece.skeleton = NodePath("..")
	piece.extra_cull_margin = 2.7
	rig.add_child(piece)
	return piece

func take_off(body: MeshInstance3D) -> void:
	var source: MeshInstance3D = body if previous=="Original" else worn
	outgoing = transfer(previous,source,source.mesh,true,outer)
	for mat: ShaderMaterial in outer:
		mat.set_shader_parameter("tee_clear_seat",bottoms.pending)
	time = END
	shoulder = Vector3(0.,1.307,-.345)
	half_span = .168
	release_point = STOOL

func goal_yaw(front: float) -> float:
	if bottoms.swapping:
		return 0. if bottoms.pending or bottoms.active else front
	if removing:
		return front
	if bottoms.pending:
		return 0.
	return FACE_STOOL if target=="RoseSet" else route.entry

func start_shorts(source: Actor, room: Studio, fitted: MeshInstance3D, top: String, index: int) -> void:
	bind_actor(source,room,fitted,top)
	start(top,"")
	removing = false
	bottoms.exchange(index)

func start(old: String, studio_hidden_set: String) -> void:
	clear_stool()
	previous = old
	removing = old!="RoseSet"
	elapsed = 0.
	running = true
	aligning = true
	handed = false
	time = 0.
	route.clear()
	grip_error = 0.
	hem_lag = Vector2.ZERO
	lag_speed = Vector2.ZERO
	previous_speed = Vector3.ZERO
	last_hold = pickup
	studio.show_on_rail(old if removing else studio_hidden_set)

func base_layer(index: int) -> void:
	# The wardrobe has fitted and dyed the actual cabinet set. Limit the
	# seam allowance to this take without editing its shared materials.
	set_key = Studio.SET_IDS[index]
	lining.clear()
	for i: int in worn.mesh.get_surface_count():
		var source: ShaderMaterial = worn.mesh.surface_get_material(i) as ShaderMaterial
		var layer: ShaderMaterial = source.duplicate() as ShaderMaterial
		if source.get_shader_parameter("finish")==35:
			insert = layer
			insert.set_shader_parameter("covered_shoulders",false)
		layer.set_shader_parameter("tee_base",true)
		layer.set_shader_parameter("tee_zipped",(previous if removing else target)=="Original")
		layer.set_shader_parameter("tee_onepiece",onepiece())
		layer.set_shader_parameter("tee_time",time)
		if bottoms.active:
			bottoms.layers.append(layer)
		lining[i] = layer
		worn.set_surface_override_material(i,layer)
	studio.show_on_rail(set_key,previous if removing else stored)

func cover_briefs(shorts: MeshInstance3D, surface: int) -> void:
	if shorts_fit==null:
		shorts_fit = preload("res://waistband.gd").new().fit(
			worn.mesh as ArrayMesh,shorts.mesh.surface_get_arrays(surface))
	worn.mesh = shorts_fit
	for i: int in lining:
		lining[i].set_shader_parameter("tee_shorts",true)
		worn.set_surface_override_material(i,lining[i])

func finish() -> void:
	if not running:
		return
	if not set_key.is_empty():
		for i: int in lining:
			worn.set_surface_override_material(i,null)
	set_key = ""
	zip.slider.hide()
	insert = null
	if carried:
		studio.swivel(target,0.)
		carried.hide()
		hanging.hide()
	if stored.is_empty():
		clear_stool()
	running = false
	removing = false
	aligning = false
	route.clear()

func ramp(a: float,b: float) -> float:
	return smoothstep(a,b,time)

func remove_clock(dt: float) -> void:
	# Keep the zip stroke and the flight unchanged. For a trip to the
	# opposite shelf, gather the released sleeves as she turns.
	var gathering: float = smoothstep(1.96,2.46,elapsed)*(1.-smoothstep(5.52,6.11,elapsed))
	elapsed += dt*(1.+.19*gathering if bottoms.pending else 1.)
	# Start at the fitted silhouette, loosen one side of the hem, then
	# draw the collar forward while the second arm slips out of its cuff.
	time = maxf(4.74,END-elapsed*1.095)
	var collect: float = smoothstep(4.57,5.38,elapsed)
	shoulder = Vector3(0.,1.307,-.345).lerp(Vector3(0.,1.156,-.307),collect)
	half_span = lerpf(.168,.134,collect)
	var load: float = smoothstep(5.42,5.93,elapsed)
	var give: float = smoothstep(5.90,6.33,elapsed)
	shoulder += Vector3(0.,-.103,.064)*load+Vector3(0.,.194,-.31)*give
	if elapsed>=RELEASE and elapsed-dt<RELEASE:
		release_point = to_global(shoulder)+Vector3.DOWN*.096
	if elapsed>=PUT_AWAY:
		stored = previous
		removing = false
		aligning = true
		time = 0.

func swivel() -> float:
	# Keep the chrome hook on the rail. The near shoulder comes around
	# first and the empty wooden hanger swings back after release.
	var turn: float = ramp(1.29,1.93)*(1.-ramp(2.52,3.53))
	if time>3.53:
		return .07*sin((time-3.53)*9.)*exp(-5.*(time-3.53))
	return (facing-studio.angles[target])*turn

func clock(dt: float) -> void:
	time = minf(time+dt*route.pace(time),END)
	route.sample(time)
	if time<4.79:
		studio.swivel(target,swivel())
	var anchor: Vector3 = to_local(pickup)
	var free: float = ramp(2.10,2.88)
	shoulder = anchor.lerp(Vector3(0.,1.307,-.345),free)
	# Lift clear of the notches, pull forward, then let the shoulders
	# relax. Finger pressure changes first on the side nearest the hook.
	shoulder.y += .045*ramp(TAKE,2.17)*(1.-ramp(2.17,2.43))
	shoulder.z += .083*ramp(2.03,2.32)*(1.-ramp(2.32,2.75))
	half_span = lerpf(width,.168,free)+.039*sin(PI*ramp(TAKE,2.71))
	var carry: float = ramp(2.72,3.32)*(1.-ramp(4.63,5.27))
	shoulder.y += carry*(.024+.009*cos(12.1*time))
	shoulder.z += carry*.026
	if route.active and route.returning:
		shoulder += Vector3(.012*route.load,route.lift*.67,.005*route.swing)
	if time>=TAKE and not handed:
		handed = true
		hanging.show()
		studio.show_on_rail(target,stored,set_key)
	if handed and time>=GATHER and hanging.visible:
		hanging.hide()
		carried.show()
	if handed and time<5.3:
		var point: Vector3 = to_global(shoulder)
		var speed: Vector3 = (point-last_hold)/maxf(.001,dt)
		var force: Vector3 = global_basis.inverse()*(previous_speed-speed)/maxf(.001,dt)
		previous_speed = speed
		last_hold = point
		var h: float = minf(dt,.033)*.5
		for i: int in 2:
			lag_speed += (Vector2(force.x,force.z).limit_length(6.)*.65-48.*hem_lag/fabric_weight-8.*lag_speed)*h
			hem_lag = (hem_lag+lag_speed*h).limit_length(.082)

func onepiece() -> bool:
	return (previous if removing else target)=="Swimsuit"

func step_in(side: int) -> float:
	var phase: float = time-.66*side
	return smoothstep(5.78,6.09,phase)*(1.-smoothstep(6.12,6.43,phase))

func foot(side: int) -> Vector3:
	if bottoms.active:
		return bottoms.foot(side)
	if onepiece() and time>5.7:
		return Vector3(0.,.185,-.122).rotated(Vector3.UP,global_rotation.y)*step_in(side)
	return Vector3.ZERO

func pose_body() -> void:
	if bottoms.active:
		var lean: float = bottoms.bend
		var turn: float = bottoms.tilt
		actor.desk_pose.rotate_joint(rig,motion.bones[1],Vector3(-lean*.56,.44*turn,-.57*turn))
		actor.desk_pose.rotate_joint(rig,motion.bones[2],Vector3(-lean*.44,.53*turn,-.42*turn))
		var look: float = bottoms.gaze
		var check_seat: float = smoothstep(2.08,2.8,bottoms.trip)*(1.-smoothstep(3.32,4.52,bottoms.trip))
		var glance: float = (-1. if bottoms.holder()==1 else 1.)*bottoms.side_reach()
		for slot: int in [4,5]:
			actor.desk_pose.rotate_joint(rig,motion.bones[slot],Vector3(-.216*look+.14*lean+.068*check_seat,.42*turn+.227*glance-.34*check_seat,0.))
		return
	var reach: float = ramp(.87,1.72)*(1.-ramp(2.,2.72))
	var inspect: float = ramp(2.24,2.94)*(1.-ramp(5.91,6.65))
	var duck: float = ramp(6.02,6.93)*(1.-ramp(7.47,8.17))
	var smooth_down: float = ramp(8.05,8.60)*(1.-ramp(9.49,10.24))
	var tilt: float = -.235*reach-.07*inspect-.26*duck-.16*smooth_down
	if zip_active():
		tilt = -.235*reach-.07*inspect-.106*ramp(5.58,6.42)*(1.-ramp(7.54,8.14))-.079*smooth_down
		duck = .46*ramp(7.85,8.47)*(1.-ramp(9.27,9.93))
	if onepiece():
		tilt = -.235*reach-.10*inspect-.50*ramp(4.79,5.89)*(1.-ramp(7.24,8.51))
	if removing:
		tilt -= .21*smoothstep(5.47,6.05,elapsed)*(1.-smoothstep(6.25,7.1,elapsed))
	var twist: float = .073*sin(5.9*time)*ramp(1.,1.5)*(1.-ramp(2.6,3.1))
	twist += .10*sin(4.*time)*(inspect+smooth_down)
	var lead: float = -1. if near_side==0 else 1.
	var follow: float = lead*ramp(.20,1.08)*(1.-ramp(1.75,2.43))
	var check_hem: float = ramp(8.50,9.01)*(1.-ramp(9.91,10.40))
	twist += .063*follow-.038*check_hem
	if zip_active():
		twist += .159*sin((time-6.49)*4.25)*ramp(5.7,6.35)*(1.-ramp(7.19,7.87))
	tilt -= .057*route.pulse
	twist += .102*route.swing+.22*route.look
	actor.desk_pose.rotate_joint(rig,motion.bones[1],Vector3(tilt*.42,twist*.35,0.))
	actor.desk_pose.rotate_joint(rig,motion.bones[2],Vector3(tilt*.58,twist*.65,0.))
	for j: int in [4,5]:
		var nod: float = .045*reach-.15*inspect-.24*duck-.19*smooth_down
		var gaze: float = .076*follow+.094*check_hem*sin(3.55*(time-9.26))+.24*route.look
		actor.desk_pose.rotate_joint(rig,motion.bones[j],Vector3(nod,gaze-twist*.31,.024*inspect))
	if zip_active():
		zip.move(time,rig)

func hand_path(side: int) -> Vector3:
	var s: float = -1. if side==0 else 1.
	var p: Vector3 = shoulder+Vector3(s*half_span,0.,0.)
	if not removing and time>=TAKE:
		p += s*(rail_span-Vector3.RIGHT*width)*(1.-ramp(TAKE,2.58))
		var first: float = 1. if side==near_side else -1.
		var slip: float = sin(PI*ramp(TAKE,2.52))
		p += Vector3(.008*s,.027*first,.013*first)*slip
		var walk_sway: float = ramp(2.65,2.95)*(1.-ramp(4.08,4.55))
		p += Vector3(.007,.012,.009)*s*sin(7.7*time+.7)*walk_sway
	if time<TAKE and not removing:
		var seam: Vector3 = contacts[target][side]
		p = to_local(pivot+seam.rotated(Vector3.UP,studio.angles[target]+swivel()))
		if side==near_side:
			p = Vector3(.164*s,1.304,-.254).lerp(p,ramp(.88,1.28))
		else:
			p = Vector3(.174*s,1.46,-.238).lerp(p,ramp(1.57,1.95))
	var key: String = previous if removing else target
	var hold: Vector3 = p
	var thread: float = time-(.64 if key in ["Hoodie","Original","KnitDress"] else .48)*side
	# Gather the lower edge with one hand while the other supports the shoulder.
	p = p.lerp(Vector3(.172*s,1.14,-.315),smoothstep(4.79,5.25,thread))
	p = p.lerp(Vector3(.205*s,1.415,-.411),smoothstep(5.25,5.89,thread))
	p = p.lerp(Vector3(.226*s,1.63,-.335),ramp(6.24,6.70))
	p = p.lerp(Vector3(.222*s,1.907,-.166),ramp(6.64,7.12))
	p = p.lerp(Vector3(.216*s,1.779,.028),ramp(7.14,7.57))
	p = p.lerp(Vector3((.194 if removing else .253)*s,1.50,-.143),ramp(7.47,7.94))
	p = p.lerp(Vector3((.172 if removing else .204)*s,1.185,-.117),ramp(7.79,8.34))
	var tug: float = time-.22*side
	p = p.lerp(Vector3(.169*s,1.166,-.108),smoothstep(8.35,8.66,tug))
	p = p.lerp(Vector3(.181*s,.993,-.092),smoothstep(8.66,9.13,tug))
	p += Vector3(.014*s,-.020,-.016)*sin(PI*smoothstep(9.12,9.43,tug))
	p = p.lerp(Vector3(.231*s,.97,-.065),smoothstep(9.42,9.83,tug))
	if key=="Original":
		p = zip.hand(side,time,hold)
	elif key=="Swimsuit":
		p = shoulder+Vector3(s*half_span,0.,0.)
		p = p.lerp(Vector3(.171*s,.83,-.258),ramp(4.76,6.05))
		p += Vector3(.020*s,-.015,.026)*step_in(side)
		p = p.lerp(Vector3(.164*s,.970,-.148),ramp(7.18,8.29))
		p = p.lerp(Vector3(.120*s,1.306,-.085),smoothstep(8.15,9.14,tug))
		p = p.lerp(Vector3(.230*s,.980,-.105),smoothstep(9.25,9.87,tug))
	elif key in LOOPS:
		# Slide the fingers along the loops before smoothing the waist.
		p = p.lerp(Vector3(.123*s,1.314,-.095),smoothstep(7.75,8.19,tug)*(1.-smoothstep(8.2,8.71,tug)))
	if key.ends_with("Dress") or key=="Sundress":
		# Follow the flare of the skirt rather than holding both hands
		# against the hips after the waistband has seated.
		var sweep: float = smoothstep(8.98,9.59,tug)*(1.-smoothstep(9.7,10.3,tug))
		p += Vector3(s*(.062 if key=="WeddingDress" else .027),-.033,.022)*sweep
	if removing:
		var contact: Vector3 = shoulder+Vector3(.134*s,0.,0.)
		contact += Vector3(.064*s,-.098,.105)*smoothstep(RELEASE,6.78,elapsed)
		p = p.lerp(contact,smoothstep(4.42,5.19,elapsed))
	return p

func pose_arm(side: int) -> void:
	var slot: int = 12+side*7
	var s: float = -1. if side==0 else 1.
	var order: int = 0 if side==near_side else 1
	var amount: float = ramp(.79+.32*order,1.27+.43*order)*(1.-ramp(9.59+.10*side,END))
	if bottoms.active:
		amount = bottoms.arm_weight(side)
	if removing:
		amount *= 1.-smoothstep(6.44,7.12,elapsed)
	if amount<=0.:
		return
	var lift: float = ramp(5.24+.36*side,6.58)*(1.-ramp(7.51,8.24))
	var down: float = ramp(7.83,8.55)
	var pinch: float = ramp(1.16+.57*order,1.35+.60*order)*(1.-ramp(4.85+.45*side,5.27+.45*side))
	pinch += ramp(8.41+.22*side,8.69+.22*side)*(1.-ramp(9.27+.22*side,9.64+.22*side))
	if removing:
		pinch = maxf(pinch,.85*ramp(6.92,7.63)*(1.-ramp(8.73,8.99)))
		pinch = maxf(pinch,smoothstep(3.91+.18*side,4.86,elapsed))*(1.-smoothstep(6.09,6.32,elapsed))
	if onepiece():
		lift = 0.
		down = ramp(4.76,6.05)*(1.-ramp(7.87,8.61))+ramp(9.26,9.88)
		pinch = maxf(pinch,ramp(4.5,5.)*(1.-ramp(9.08,9.4)))
	if zip_active():
		var closed: float = ramp(8.05,8.42)*(1.-ramp(9.71,10.33))
		lift = 0.
		down = ramp(5.36,6.12)*(1.-closed*(.26+.65*zip.amount*side))
		pinch = maxf(pinch*(1.-ramp(5.72,6.37)),closed)
		pinch = maxf(pinch,ramp(5.15,5.51)*(1.-ramp(5.98+.36*side,6.44+.36*side)))
	var goal: Vector3
	if bottoms.active:
		lift = 0.
		down = bottoms.wrist_down()
		pinch = bottoms.pinch(side)
		goal = bottoms.hand(side,joint(0),joint(7+7*side),to_local(bottoms.dock))
	else:
		goal = hand_path(side)
	var reach: Vector3 = Vector3(-.29*s,.32,-1.).normalized()
	if zip_active():
		var grasp: float = ramp(7.73,8.34)*(1.-ramp(9.76,10.20))
		reach = reach.lerp(Vector3(-s,.47,.07),grasp).normalized()
	reach = reach.lerp(Vector3(-.14*s,1.,-.27),lift).normalized()
	reach = reach.lerp(Vector3(-.40*s,-1.,-.24),down).normalized()
	var dorsal: Vector3 = Vector3(s,.31,-.11).slide(reach).normalized()
	var palm: Basis = Basis(s*reach,dorsal,s*reach.cross(dorsal))
	var pole: Vector3 = Vector3(s*(.74+.82*lift),-1.+.68*lift,.48-.75*lift)
	if onepiece():
		pole = Vector3(.81*s,-.64,.62)
	if bottoms.active:
		pole = Vector3(.76*s,-.38,.70)
	elif zip_active() and time>5.4:
		pole = pole.lerp(Vector3(.93*s,-.58,.34),ramp(5.4,6.18))
	elif not removing:
		pole = pole.lerp(Vector3(s*.38,-1.,.21),ramp(.56,1.15)*(1.-ramp(2.04,2.87)))
	var pad_offset: Vector3 = Vector3(.105*s,-.033*pinch,0.)
	var hand: Transform3D = supported_hand(slot,Transform3D(palm,goal-palm*pad_offset),pad_offset,pole)
	var old: Array[Quaternion] = []
	for i: int in range(slot-2,slot+1):
		old.append(rig.get_bone_pose_rotation(motion.bones[i]))
	arm(slot,hand.origin,hand.basis,pole)
	pads[side] = joint(slot)+hand.basis*pad_offset
	if bottoms.active and pinch>.94 and amount>.999:
		bottoms.pad_error = maxf(bottoms.pad_error,pads[side].distance_to(goal))
	if amount>.999 and time>=(1.29 if side==near_side else 1.95) and time<=4.78 and not removing:
		grip_error = maxf(grip_error,pads[side].distance_to(goal))
	for i: int in 3:
		var id: int = motion.bones[slot-2+i]
		rig.set_bone_pose_rotation(id,old[i].slerp(rig.get_bone_pose_rotation(id),amount))
	for d: int in 5:
		var light: Vector4 = Vector4(9.+d,12.+2.*d,6.,(d-1.5)*3.) if d<4 else Vector4(10.,8.,8.,4.)
		# Thumb and index take the load, then the remaining fingers curl
		# in succession and release in the opposite order.
		var delay: float = .082*d if d<4 else .0
		var close: float = smoothstep(delay,.91+.09*delay,pinch)
		actor.fingers.set_digit(side,d,light.lerp(HOLD[d],close),amount,8.*close)

func cloth_pose(dt: float) -> void:
	var frame: Transform3D = rig.global_transform.affine_inverse()*global_transform
	if bottoms.active:
		bottoms.update(frame,pads,[joint(6),joint(13)],[joint(7),joint(14)],[joint(8),joint(15)],[joint(9),joint(16)],dt)
		return
	if not handed and not removing:
		return
	if not removing and hanging.visible:
		for material: ShaderMaterial in hang_materials:
			material.set_shader_parameter("tee_time",time)
			material.set_shader_parameter("tee_palm_0",pads[0])
			material.set_shader_parameter("tee_palm_1",pads[1])
			material.set_shader_parameter("tee_lag",hem_lag)
		return
	if insert:
		# The original sweater already supplies its own shoulder silhouette.
		# Release the extra skin under the rising cloth, before it opens.
		insert.set_shader_parameter("covered_shoulders",zip_active() and time>=Zipper.STOP)
	for i: int in lining:
		lining[i].set_shader_parameter("tee_time",time)
	var materials: Array[ShaderMaterial] = outer if removing else moving
	for mat: ShaderMaterial in materials:
		mat.set_shader_parameter("tee_time",time)
		mat.set_shader_parameter("tee_frame",frame)
		mat.set_shader_parameter("tee_grip",Vector4(shoulder.x,shoulder.y,shoulder.z,half_span))
		mat.set_shader_parameter("tee_lag",hem_lag)
		mat.set_shader_parameter("tee_head",joint(5))
		mat.set_shader_parameter("tee_hip",joint(0))
		mat.set_shader_parameter("tee_spine",joint(3))
		if zip_active():
			mat.set_shader_parameter("zip_fraction",zip.amount)
		if removing:
			var flight: float = clampf((elapsed-RELEASE)/DROP,0.,1.)
			var land: float = maxf(0.,elapsed-RELEASE-DROP)
			var drop_at: Vector3 = release_point.lerp(STOOL,flight)
			drop_at.y += 4.905*DROP*DROP*flight*(1.-flight)+.026*sin(land*28.)*exp(-land*8.)
			var squash: float = smoothstep(.79,1.,flight)+.30*sin(land*33.)*exp(-land*7.)
			mat.set_shader_parameter("tee_fold",smoothstep(4.61,5.38,elapsed))
			mat.set_shader_parameter("tee_drop",Vector4(drop_at.x,drop_at.y,drop_at.z,squash))
			mat.set_shader_parameter("tee_flight",smoothstep(0.,.46,flight))
			mat.set_shader_parameter("tee_land",land)
		for side: int in 2:
			var wrist: int = 12+side*7
			mat.set_shader_parameter("tee_palm_"+str(side),pads[side])
			mat.set_shader_parameter("tee_shoulder_"+str(side),joint(wrist-2))
			mat.set_shader_parameter("tee_elbow_"+str(side),joint(wrist-1))
			mat.set_shader_parameter("tee_wrist_"+str(side),joint(wrist))

func frame_view(eye: Camera3D) -> void:
	if bottoms.swapping or (bottoms.pending and not removing) or bottoms.active:
		var moving: float = smoothstep(.02,1.64,absf(angle_difference(global_rotation.y,1.84)))
		var stool: float = 0.
		if bottoms.active:
			stool = smoothstep(Shorts.EMPTY,Shorts.SEATED,bottoms.clock) if bottoms.empty_handed else smoothstep(2.12,Shorts.SEATED,bottoms.trip)
		# Stay inside the door casing throughout the return to the mirror.
		eye.position = Vector3(2.56,1.053,-.34).lerp(Vector3(2.58,1.13,-.94),moving).lerp(Vector3(3.13,1.09,-1.74),stool)
		eye.fov = lerpf(66.+4.*moving,62.,stool)
		var focus: Vector3 = Vector3(4.25,.94,-.98).lerp(Vector3(4.22,.94,-1.39),moving)
		eye.look_at(focus.lerp(Vector3(4.56,1.04-.24*bottoms.seated,-.51),stool))
		return
	if removing:
		var close: float = smoothstep(.0,1.31,elapsed)
		var turn: float = smoothstep(3.73,5.69,elapsed)
		var high: float = 0. if previous=="Original" else smoothstep(1.72,2.76,elapsed)*(1.-smoothstep(3.21,4.47,elapsed))
		eye.position = Vector3(2.56,1.053,-.34).lerp(Vector3(2.76,1.34,-.42),close)
		eye.position = eye.position.lerp(Vector3(2.68,1.24,-.63),turn)
		eye.fov = lerpf(66.,51.+high*4.,close)+8.*turn
		var aim: Vector3 = Vector3(4.25,.94+.28*close+.21*high,-.98)
		eye.look_at(aim.lerp(Vector3(4.32,1.073,-.45),turn))
		return
	# Track the selected hanger from the aisle, staying inside the side
	# walls. Match the mirror view once she has walked back to centre.
	var side: float = 1. if pivot.x<3.83 else -1.
	var bank: float = 1. if facing==0. else -1.
	if aligning or time<.08:
		eye.position = pivot+Vector3(side*.35,-.217,bank*.93)
		eye.fov = 54.
		eye.look_at(pivot+Vector3(0.,-.287,0.))
		return
	var back: float = ramp(3.16,4.06)
	var overhead: float = ramp(5.65,6.84)*(1.-ramp(7.73,8.59)) if not onepiece() and target!="Original" else 0.
	var wide: float = ramp(9.15,END)
	var reach: float = ramp(.75,1.41)*(1.-ramp(2.38,2.91))
	var follow: Vector3 = global_position+Vector3(0.,.936+.421*reach,-bank*(.051+.235*reach))
	var tracking: Vector3 = follow+Vector3(side*(1.74-.59*reach),.32+.074*reach,bank*1.04)
	tracking.x = clampf(tracking.x,2.59,5.32)
	tracking.z = clampf(tracking.z,-1.89,.15)
	var mirror: Vector3 = Vector3(2.87,1.40,-.56)
	var focus: Vector3 = Vector3(4.25,1.284+.192*overhead,-1.015)
	if onepiece():
		focus.y -= .215*ramp(4.76,5.80)*(1.-ramp(7.5,8.51))
	# Opposite sides of the aisle need a cut when she comes to rest.
	# Blending positions there sends the lens straight through her.
	if side>0.:
		back = 0. if time<3.66 else 1.
	eye.position = tracking.lerp(mirror,back).lerp(Vector3(2.56,1.053,-.34),wide)
	var distance: float = Vector2(tracking.x-follow.x,tracking.z-follow.z).length()
	var walk_fov: float = rad_to_deg(2.*atan2(1.09,distance))
	eye.fov = lerpf(lerpf(lerpf(walk_fov,51.,reach),50.+4.*overhead,back),66.,wide)
	eye.look_at(follow.lerp(focus,back).lerp(Vector3(4.25,.94,-.98),wide))
