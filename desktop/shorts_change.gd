extends "res://shorts_seat.gd"
## The fitted and loose pairs share the original pattern and skin weights.
const Pants = preload("res://pants.gd")
const FIRST_PANTS: int = 6
const TITLES: Array[String] = ["Snow white","Berry pink","Sky blue","Mint green","Lilac","Midnight","Bunny joggers","Kitten denim","Moon pajamas"]
const COLORS: Array[Color] = [Color.WHITE,Color("f58eaa"),Color("72b9ee"),Color("70d4ae"),Color("b89bef"),Color("383b79"),Color("fa9ebd"),Color("78ade6"),Color("b9a3ef")]
const END: float = 8.44
const SHELF: Vector3 = Vector3(4.194,.616,-2.163)
var selected: int = 0
var wanted: int = 0
var dock: Vector3
var fitted: ShaderMaterial
var slots: Array[MeshInstance3D] = []
var base: MeshInstance3D
var layers: Array[ShaderMaterial] = []
var last_center: Vector3
var previous_velocity: Vector2
var lag: Vector2
var lag_rate: Vector2
var active: bool = false
var pending: bool = false
var cloth: MeshInstance3D
var bundle: MeshInstance3D
var fabric: ShaderMaterial
var pad_error: float = 0.
var panels: MeshInstance3D
var cuts: Array[ArrayMesh] = []
var skin_finish: ShaderMaterial
var wearing: bool = false

static func slot(index: int) -> Vector3:
	if index>=FIRST_PANTS:
		return SHELF+Vector3(-.393,.126*(2-index+FIRST_PANTS),0.)
	return SHELF+Vector3(-.131 if index%2==0 else .131,.126*(1-floori(index*.5)),0.)

func pick(eye: Camera3D, screen: Vector2) -> int:
	var origin: Vector3 = eye.project_ray_origin(screen)
	var ray: Vector3 = eye.project_ray_normal(screen)
	for i: int in slots.size():
		var box: AABB = AABB(slot(i)-Vector3(.112,.049,.107),Vector3(.224,.098,.214))
		if box.intersects_ray(origin,ray)!=null:
			return i
	return -1

func build(body: MeshInstance3D, surface: int, studio: Node3D, skin: ShaderMaterial) -> void:
	# Keep the source surface and skin unchanged. The additional channel
	# identifies each cuff and the rolled waist even after leg skinning.
	var data: Array = body.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var flat: PackedFloat32Array = PackedFloat32Array()
	flat.resize(points.size()*4)
	for i: int in points.size():
		var p: Vector3 = points[i]
		flat[4*i] = p.x
		flat[4*i+1] = p.y
		flat[4*i+2] = p.z
		flat[4*i+3] = smoothstep(-.028,.028,p.x)
	data[Mesh.ARRAY_CUSTOM0] = flat
	var shorts: ArrayMesh = ArrayMesh.new()
	var format: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	shorts.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},format)
	var rolls: Array = preload("res://shorts_fold.gd").surface()
	var shelf_mesh: ArrayMesh = ArrayMesh.new()
	shelf_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rolls,[],{},format)
	fabric = ShaderMaterial.new()
	fitted = body.get_surface_override_material(surface) as ShaderMaterial
	fabric.shader = preload("res://shorts_change.gdshader")
	var source: StandardMaterial3D = body.mesh.surface_get_material(surface) as StandardMaterial3D
	fabric.set_shader_parameter("paint",source.albedo_texture)
	fabric.set_shader_parameter("frame",Transform3D.IDENTITY)
	shorts.surface_set_material(0,fabric)
	shelf_mesh.surface_set_material(0,fabric)
	cloth = MeshInstance3D.new()
	cloth.name = "HeldShorts"
	cloth.mesh = shorts
	cloth.skin = body.skin
	cloth.skeleton = body.skeleton
	cloth.transform = body.transform
	cloth.extra_cull_margin = 3.4
	cloth.hide()
	body.get_parent().add_child(cloth)
	skin_finish = skin
	panels = MeshInstance3D.new()
	panels.name = "Pants"
	panels.skin = body.skin
	panels.skeleton = body.skeleton
	panels.transform = body.transform
	panels.extra_cull_margin = 3.4
	panels.hide()
	body.get_parent().add_child(panels)
	for style: int in Pants.HEMS.size():
		cuts.append(Pants.make(data,body.skin,body.get_node(body.skeleton) as Skeleton3D,style))
	# Keep the unskinned rolls separate from the skeletal surface. Only
	# the loose pair needs bone weights during the handoff at the waist.
	bundle = MeshInstance3D.new()
	bundle.name = "RolledShorts"
	bundle.skeleton = NodePath("")
	bundle.mesh = shelf_mesh
	bundle.transform = body.transform
	bundle.extra_cull_margin = 3.4
	bundle.hide()
	body.get_parent().add_child(bundle)
	for i: int in TITLES.size():
		var item: MeshInstance3D = MeshInstance3D.new()
		item.name = "Shorts"+str(i)
		item.mesh = shelf_mesh
		item.position = slot(i)
		item.custom_aabb = AABB(Vector3(-.12,-.05,-.11),Vector3(.24,.1,.22))
		item.extra_cull_margin = .065
		var folded: ShaderMaterial = fabric.duplicate() as ShaderMaterial
		folded.set_shader_parameter("phase",END)
		folded.set_shader_parameter("packet",Transform3D(Basis.IDENTITY,slot(i)))
		pattern(folded,i)
		item.material_override = folded
		studio.add_child(item)
		slots.append(item)
	park(false)

func show_fit(on: bool) -> void:
	wearing = on
	sync_panels()

func sync_panels() -> void:
	var finish: ShaderMaterial = fabric if active else fitted
	var index: int = finish.get_shader_parameter("design")
	var style: int = index-FIRST_PANTS
	panels.visible = (active or wearing) and style>=0 and style<cuts.size() and cuts[style]!=null
	if panels.visible:
		panels.mesh = cuts[style]
		panels.material_override = finish
		panels.extra_cull_margin = 3.4
	# The original upper pattern carries the waistband for both cuts.
	if active:
		cloth.visible = true
	cover_legs()

func cover_legs() -> void:
	if not skin_finish:
		return
	var limits: Vector2 = Vector2.ZERO
	if panels.visible:
		var style: int = int(panels.material_override.get_shader_parameter("design"))-FIRST_PANTS
		limits = Vector2(Pants.HEMS[style]+.012,.85)
		if active:
			# The waist passes the thighs first and the kneecaps later.
			# Stop masking as soon as the first heel starts to rise.
			limits.x += .057*at(1.07,1.80)
			limits.y -= .235*at(.68,1.66)+.239*at(1.69,2.27)
			limits = limits.lerp(Vector2(limits.x,limits.x),at(2.33,2.41))
	skin_finish.set_shader_parameter("pants_cover",limits)

func prepare_base(top: MeshInstance3D, source: ArrayMesh, index: int) -> void:
	# Keep the existing top. Extract the cabinet set's waist and lower
	# panels in bind space so crouching cannot move a seam past a mask.
	if not base:
		base = MeshInstance3D.new()
		base.name = "CabinetBase"
		base.skin = top.skin
		base.skeleton = top.skeleton
		base.hide()
		top.get_parent().add_child(base)
		var cut: ArrayMesh = ArrayMesh.new()
		for i: int in source.get_surface_count():
			var data: Array = source.surface_get_arrays(i)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var kept: PackedInt32Array = PackedInt32Array()
			var mat: ShaderMaterial = source.surface_get_material(i) as ShaderMaterial
			var waist: bool = mat.get_shader_parameter("finish")==35
			var limit: float = 1.077 if waist else 1.
			for j: int in range(0,faces.size(),3):
				if maxf(vertices[faces[j]].y,maxf(vertices[faces[j+1]].y,vertices[faces[j+2]].y))<limit:
					kept.append(faces[j])
					kept.append(faces[j+1])
					kept.append(faces[j+2])
			if kept.is_empty():
				continue
			# Ease the top of the elastic under the sweater as the spine
			# folds. Match the adjoining waist panel at the same height.
			for j: int in vertices.size():
				var p: Vector3 = vertices[j]
				var inset: float = smoothstep(.866,.907,p.y)*smoothstep(.012,.094,p.z)
				p.z -= .012*inset
				var tuck: float = 1.-.092*smoothstep(.948,1.029,p.y)
				p.x *= tuck
				p.z *= tuck
				vertices[j] = p
			data[Mesh.ARRAY_VERTEX] = vertices
			data[Mesh.ARRAY_INDEX] = kept
			cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			cut.surface_set_material(cut.get_surface_count()-1,mat.duplicate())
		base.mesh = cut
	layers.clear()
	for i: int in base.mesh.get_surface_count():
		var mat: ShaderMaterial = base.mesh.surface_get_material(i) as ShaderMaterial
		layers.append(mat)
		if mat.get_shader_parameter("finish")!=35:
			preload("res://dressing_room.gd").dye_set(mat,index)

func display(missing: int) -> void:
	for i: int in slots.size():
		slots[i].visible = i!=missing

func pattern(mat: ShaderMaterial, index: int) -> void:
	var c: Color = COLORS[index]
	mat.set_shader_parameter("design",index)
	mat.set_shader_parameter("dye",Vector3(c.r,c.g,c.b))

func exchange(index: int) -> void:
	swapping = true
	wanted = index
	pending = true
	putting_on = false

func finish_exchange(complete: bool) -> void:
	if complete:
		selected = wanted
	wanted = selected
	swapping = false
	layers.clear()
	base.hide()

func settle() -> void:
	active = false
	cloth.hide()
	bundle.hide()
	base.hide()
	pattern(fitted,wanted)
	sync_panels()

func park(folded: bool) -> void:
	active = false
	pending = false
	layers.clear()
	display(selected)
	for i: int in slots.size():
		slots[i].position = slot(i)
		slots[i].material_override.set_shader_parameter("packet",Transform3D(Basis.IDENTITY,slot(i)))
	cloth.visible = folded and not wearing
	bundle.visible = folded
	dock = slot(selected)
	pattern(fitted,selected)
	pattern(fabric,selected)
	sync_panels()
	fabric.set_shader_parameter("packet",Transform3D(Basis.IDENTITY,dock))
	fabric.set_shader_parameter("phase",END)

func begin() -> void:
	pending = false
	active = true
	pattern(fabric,selected)
	sync_panels()
	dock = slot(wanted if swapping else selected)
	if swapping:
		base.show()
	pad_error = 0.
	reset_clock()
	previous_velocity = Vector2.ZERO
	lag = Vector2.ZERO
	lag_rate = Vector2.ZERO
	last_center = Vector3.ZERO

func advance(dt: float) -> bool:
	if tick(dt):
		# Both packets are resting beside her. Switch the active mesh only
		# here, leaving each print exactly where the hands released it.
		dock = slot(selected)
		display(wanted)
		pattern(fabric,wanted)
		sync_panels()
	pose(dock)
	return done()

func packet_pose(pads: Array[Vector3]) -> Transform3D:
	# The held fold follows the measured fingers, including small arm
	# corrections made by the wrist solver. Only release it on contact.
	var anchor: Vector3 = (pads[0]+pads[1])*.5+Vector3(0.,-.015,-.078)
	var span: Vector3 = pads[1]-pads[0]
	var basis: Basis = Basis(Vector3.FORWARD,-atan2(span.y,span.x)*.67)
	var compact: float = 0.
	if swapping:
		var side: int = holder()
		var s: float = -1. if side==0 else 1.
		var t: float = clock-(SEATED if clock<HANDOFF else HANDOFF)
		var single: float = smoothstep(.05,.37,t)
		anchor = anchor.lerp(pads[side]+Vector3(s*.037,-.025,.043),single)
		compact = smoothstep(.10,.64,t)
		basis = basis.slerp(Basis.IDENTITY,single)
		anchor = anchor.lerp(stage(side),smoothstep(.72,.79,t))
	var packet: Transform3D = Transform3D(basis.scaled(Vector3(1.-.34*compact,1.,1.-.22*compact)),HOME+travel()+anchor)
	return Transform3D(Basis.IDENTITY,dock).interpolate_with(packet,smoothstep(1.81,1.92,trip))

func packets(pads: Array[Vector3]) -> void:
	if swapping:
		var i: int = selected if putting_on else wanted
		var spare: ShaderMaterial = slots[i].material_override as ShaderMaterial
		var packet: Transform3D
		if clock<START:
			packet = packet_pose(pads)
		else:
			var pos: Vector3 = HOME+STANCE+stage(0 if putting_on else 1)
			packet = Transform3D(Basis.from_scale(Vector3(.66,1.,.78)),pos)
		# Shader displacement alone leaves the visibility bounds on the shelf.
		slots[i].global_position = packet.origin
		spare.set_shader_parameter("packet",packet)
	if bundle.visible:
		fabric.set_shader_parameter("packet",packet_pose(pads))


func update(frame: Transform3D, pads: Array[Vector3], hips: Array[Vector3], knees: Array[Vector3],
		ankles: Array[Vector3], toes: Array[Vector3], dt: float) -> void:
	bundle.visible = time>5.29
	if panels.visible:
		cover_legs()
	packets(pads)
	fabric.set_shader_parameter("left_hip",hips[0])
	fabric.set_shader_parameter("right_hip",hips[1])
	fabric.set_shader_parameter("left_ankle",ankles[0])
	fabric.set_shader_parameter("right_ankle",ankles[1])
	fabric.set_shader_parameter("left_toe",toes[0])
	fabric.set_shader_parameter("right_toe",toes[1])
	fabric.set_shader_parameter("release_cuff",Vector2(cleared(0),cleared(1)))
	fabric.set_shader_parameter("ankle_lift",Vector2(lift(0),lift(1)))
	# Both passes sample the same elastic travel, including the small
	# offset between the hands. The allowance keeps trim under the seam.
	var drop: Vector2 = Vector2(.137,.173)*at(.68,1.28)
	fabric.set_shader_parameter("waist_drop",drop)
	var edge: Vector2 = (Vector2.ONE*.979-drop)*(1.-at(1.30,1.75))
	for mat: ShaderMaterial in layers:
		mat.set_shader_parameter("shorts_edge",edge)
	# Inertial drag at the unsupported cuffs, using actual grip motion.
	var center: Vector3 = (pads[0]+pads[1])*.5
	if dt>0. and dt<.1 and not last_center.is_zero_approx():
		var delta: Vector3 = (center-last_center)/dt
		var velocity: Vector2 = Vector2(delta.y,delta.z)
		var force: Vector2 = ((previous_velocity-velocity)/dt).limit_length(11.)*.42
		previous_velocity = velocity
		var count: int = ceili(dt*120.)
		var h: float = dt/count
		for i: int in count:
			lag_rate += (force-178.*lag-16.*lag_rate)*h
			lag = (lag+lag_rate*h).limit_length(.024)
	last_center = center
	fabric.set_shader_parameter("cloth_lag",lag)
	fabric.set_shader_parameter("grip_weight",Vector2(pinch(0),pinch(1)))
	fabric.set_shader_parameter("phase",time)
	fabric.set_shader_parameter("frame",frame)
	fabric.set_shader_parameter("left_hand",pads[0])
	fabric.set_shader_parameter("right_hand",pads[1])
	fabric.set_shader_parameter("left_knee",knees[0])
	fabric.set_shader_parameter("right_knee",knees[1])
