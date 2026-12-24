extends SceneTree
## Integration test with the reviewed local avatar and actual UI controls.
const Room = preload("res://bedroom.gd")
const Wardrobe = preload("res://wardrobe.gd")
const TWIRLS: Array[String] = [
	"KnitDress","Sundress","LilacDress","SwimDress","StrawberryDress","StarryDress","WeddingDress"
]
const STRAPS: Array[String] = ["Sundress","StarryDress","SwimDress","Swimsuit","RoseSet"]
var house: Room
var fitting: Wardrobe
var failed: bool = false
var slide: float = 0.
var min_width: float = INF
var clearance: float = INF
var shared_body: Mesh

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func skip_change() -> void:
	if not fitting.changing():
		return
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	house.shortcut(event)

func press(key: String, play: bool = false) -> void:
	house.controls.buttons[key].pressed.emit()
	if key.begins_with("wear_") and not play:
		skip_change()

func visit(page: String) -> void:
	# The chair and diary now share the walking avatar and the selection.
	# Complete the real approach, seat transfer and any diary put-away.
	var identity: int = fitting.actor.get_instance_id()
	var selected: String = fitting.choice
	press(page)
	for tick: int in 2100:
		await physics_frame
		house._physics_process(1./60.)
		if house.mode==page and not house.transfer.busy() and not fitting.roam.active and house.next_visit.is_empty():
			check(fitting.actor.get_instance_id()==identity and fitting.actor.is_visible_in_tree(),"Lost LIYA during "+page)
			check(fitting.choice==selected and fitting.garment.is_visible_in_tree()==(selected!="Original"),"Lost outfit during "+page)
			return
	check(false,"Did not finish walking to "+page)

func verify_item(key: String) -> void:
	var changed: bool = key!="Original"
	check(not fitting.tee.insert,"Temporary shoulder material left active on "+key)
	check(fitting.shorts_mesh.mesh==shared_body,"Changing clothes replaced the body "+key)
	var shorts: Material = fitting.shorts_mesh.get_surface_override_material(fitting.shorts_surface)
	check(shorts==(fitting.hidden_shorts if key in TWIRLS or key in ["Swimsuit","RoseSet"] else fitting.shorts_original),"Shorts visibility "+key)
	check(fitting.tee.bottoms.cloth.visible!=Wardrobe.with_shorts(key),"Folded shorts visibility "+key)
	check(not fitting.tee.bottoms.active and not fitting.tee.bottoms.pending,"Unfinished shorts motion "+key)
	check(fitting.actor.hem.chest.supported==(key=="RoseSet"),"Elastic support mismatch "+key)
	check(fitting.active and fitting.actor.is_visible_in_tree(),"Actor missing")
	check(fitting.choice==key and fitting.garment.is_visible_in_tree()==changed,"Wrong outfit "+key)
	check(fitting.actor.hem.sweater.get_shader_parameter("replaced")==changed,"Original sweater overlapped "+key)
	if changed:
		check(fitting.garment.mesh==fitting.cuts[key] and fitting.garment.skin.get_bind_count()==22,"Bad rig "+key)
		check_skin_mask(key)
	if key!="RoseSet":
		check(fitting.tee.set_key.is_empty() and not fitting.changing(),"Set remained active under "+key)
		if changed:
			for i: int in fitting.garment.mesh.get_surface_count():
				var material: ShaderMaterial = fitting.garment.get_active_material(i) as ShaderMaterial
				check(material.get_shader_parameter("finish")<45 and not material.get_shader_parameter("tee_base"),"Exposed set panel "+key)
	var missing: String = Room.DressingRoom.SET_IDS[fitting.satin_index] if key=="RoseSet" else key
	for other: String in house.dressing.rail:
		var item: MeshInstance3D = house.dressing.rail[other]
		var pick: StaticBody3D = item.get_node("Pick") as StaticBody3D
		var accessible: bool = other not in Room.DressingRoom.SET_IDS or house.dressing.doors_clear()
		var on_rail: bool = other!=missing and other!=fitting.tee.stored
		check(item.visible==on_rail and (item.visible and accessible)==(pick.collision_layer!=0),"Rail mismatch "+key+"/"+other)

func check_satin(index: int) -> void:
	verify_item("RoseSet")
	check(fitting.satin_index==index and not house.rack_open,"Wrong pair or stuck in rack "+str(index))
	var item: MeshInstance3D = house.dressing.rail[Room.DressingRoom.SET_IDS[index]]
	var dye: Color = Room.DressingRoom.SET_COLORS[index]
	for i: int in item.mesh.get_surface_count():
		var fabric: String = item.mesh.surface_get_material(i).resource_name
		var stored: ShaderMaterial = item.get_surface_override_material(i) as ShaderMaterial
		for mat: ShaderMaterial in [stored,fitting.fabrics[fabric]]:
			check(mat.get_shader_parameter("satin_print")==index,"Wrong print "+str(index))
			var color: Vector3 = mat.get_shader_parameter("satin_dye")
			check(color.is_equal_approx(Vector3(dye.r,dye.g,dye.b)),"Wrong color "+str(index))

func check_skin_mask(key: String) -> void:
	var expected: bool = key in ["SailorTop","Sundress","WeddingDress","SwimDress","Swimsuit","StarryDress","RoseSet"]
	var marked: bool = false
	var waist: AABB
	var navel: bool = false
	var cut: Mesh = fitting.garment.mesh
	for i: int in cut.get_surface_count():
		if cut.surface_get_material(i)!=fitting.fabrics.get("ArmInsert"):
			continue
		var arrays: Array = cut.surface_get_arrays(i)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j: int in colors.size():
			if colors[j].r>.995:
				continue
			var p: Vector3 = positions[j]
			if p.y<1.12:
				check(key=="RoseSet" and absf(p.x)<.007 and p.z<-.09 and absf(p.y-.982)<.014,"Waist shading outside insert "+key)
				waist = waist.expand(p) if navel else AABB(p,Vector3.ZERO)
				navel = true
				continue
			check(absf(p.x)<.015 and p.z<-.055 and p.y>1.17 and p.y<1.245,"Tint outside neckline "+key)
			marked = true
	check(marked==expected,"Neckline mask mismatch "+key)
	check(navel==(key=="RoseSet"),"Waist mask mismatch "+key)
	if navel:
		check(waist.size.y>waist.size.x*1.45 and waist.size.x>.003,"Navel shape lost")

func check_waist_profile(key: String) -> void:
	# Compare the sewn version with its original Blender pattern. The
	# fitted sets include the waist in the skin insert, not a dress panel.
	var source: Mesh = (fitting.library.get_node(key) as MeshInstance3D).mesh
	var cut: Mesh = fitting.garment.mesh
	var count: int = 0
	for i: int in source.get_surface_count():
		var fabric: String = source.surface_get_material(i).resource_name
		var sewn: int = -1
		for k: int in cut.get_surface_count():
			if cut.surface_get_material(k)==fitting.fabrics.get(fabric):
				sewn = k
				break
		if sewn<0:
			continue
		var pattern: PackedVector3Array = source.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var current: PackedVector3Array = cut.surface_get_arrays(sewn)[Mesh.ARRAY_VERTEX]
		for j: int in pattern.size():
			var p: Vector3 = pattern[j]
			if p.y<.918:
				var seat: Vector3 = p
				seat.z += preload("res://hip_fit.gd").offset(p,key not in Wardrobe.FITTED_BOTTOMS)
				if current[j].distance_to(seat)>.00001:
					check(false,"Changed hip or skirt edge on "+key)
					return
			elif absf(p.y-1.015)<.012 and absf(p.x)>.065:
				var ratio: float = current[j].x/p.x
				if ratio<.86 or ratio>.92:
					check(false,"Inconsistent waist panel on "+key)
					return
				count += 1
	check(count>12,"No waist samples on "+key)

func check_panel_weights(key: String) -> void:
	var cut: Mesh = fitting.garment.mesh
	var covered: Array[int] = [0,0]
	for side: int in 2:
		var tip: int = fitting.actor.hem.chest.tips[side]
		check(fitting.garment.skin.get_bind_name(20+side)==fitting.actor.rig.get_bone_name(tip),"Wrong upper-body attachment "+key)
	for i: int in cut.get_surface_count():
		var arrays: Array = cut.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for j: int in vertices.size():
			var p: Vector3 = vertices[j]
			var k: int = j*4
			var secondary: float = weights[k+2]+weights[k+3]
			if absf(weights[k]+weights[k+1]+secondary-1.)>.0001:
				check(false,"Unnormalised garment weights "+key)
				return
			if secondary<=0.:
				continue
			if p.y>=1.242 or p.y<=1.061 or p.z>-.023 or absf(p.x)>.141:
				check(false,"Motion reached a fixed seam "+key)
				return
			var side: int = int(p.x>0.)
			if secondary>.8 and absf(p.x)>.045 and bones[k+2+side]==20+side and weights[k+2+side]>.8:
				covered[side] += 1
	check(mini(covered[0],covered[1])>8,"Missing panel response "+key)

func relative_pose(slot: int) -> Array[Transform3D]:
	# Remove rigid motion before comparing the deformed surfaces.
	var rig: Skeleton3D = fitting.actor.rig
	var skin: Skin = fitting.garment.skin
	var torso: int = fitting.actor.motion.bones[slot]
	var to_rest: Transform3D = rig.get_bone_global_rest(torso)*rig.get_bone_global_pose(torso).affine_inverse()
	var pose: Array[Transform3D] = []
	for i: int in skin.get_bind_count():
		var bone: int = rig.find_bone(skin.get_bind_name(i))
		pose.append(to_rest*rig.get_bone_global_pose(bone)*skin.get_bind_pose(i))
	return pose

func check_straps() -> void:
	# Cast against the actual imported shoulder triangles, including the
	# upper arm overlap. Both sides of the ribbon must stay within its thickness.
	var cut: Mesh = fitting.garment.mesh
	var skin: TriangleMesh = TriangleMesh.new()
	var ribbon: PackedVector3Array = PackedVector3Array()
	var pose: Array[Transform3D] = relative_pose(3)
	var waist: PackedVector3Array = PackedVector3Array()
	for i: int in cut.get_surface_count():
		var arrays: Array = cut.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var insert: bool = cut.surface_get_material(i)==fitting.fabrics["ArmInsert"]
		for j: int in vertices.size():
			var p: Vector3 = vertices[j]
			if not insert and p.y<=1.246:
				continue
			var current: Vector3 = Vector3.ZERO
			for slot: int in 4:
				var k: int = j*4+slot
				current += (pose[bones[k]]*p)*weights[k]
			if insert:
				vertices[j] = current
				if p.y<1.12 and colors[j].r<.995:
					waist.append(current)
			else:
				ribbon.append(current)
		if insert:
			var faces: PackedVector3Array = PackedVector3Array()
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				# Work in millimetres so the narrow triangles don't fall
				# below the segment intersection precision threshold.
				faces.append(vertices[index]*1000.)
			check(skin.create_from_faces(faces),"Missing shoulder triangles")
		if insert and fitting.choice=="RoseSet":
			if waist.is_empty():
				check(false,"Missing waist detail")
				return
			var bounds: AABB = AABB(waist[0],Vector3.ZERO)
			for p: Vector3 in waist:
				bounds = bounds.expand(p)
			check(bounds.size.y>bounds.size.x*1.3 and bounds.size.y<.035,"Waist detail distorted during movement")
	var counts: Array[int] = [0,0]
	var maximum: float = 0.
	for p: Vector3 in ribbon:
		var center: Vector3 = Vector3(p.x,1.253,.019)
		var ray: Vector3 = center.direction_to(p)
		var hit: Dictionary = skin.intersect_segment(p*1000.+ray*50.,center*1000.)
		if hit.is_empty():
			check(false,"Missing shoulder under "+fitting.choice+str(p))
			return
		var gap: float = (p*1000.-Vector3(hit.position)).dot(ray)
		maximum = maxf(maximum,gap)
		if gap>1.:
			counts[int(p.x>0.)] += 1
	check(maximum<4. and mini(counts[0],counts[1])>100,"Strap fit "+fitting.choice)
	print(fitting.choice," strap outer face mm ",snappedf(maximum,.01))

func check_leg_bindings(key: String) -> void:
	var suit: Mesh = fitting.garment.mesh
	var trim: String = "RoseBinding" if key=="RoseSet" else "SwimsuitTrim"
	var rims: Array[int] = [0,0]
	var lower_arcs: Array[int] = [0,0,0,0]
	var rear: float = 0.
	for i: int in suit.get_surface_count():
		var surface: Array = suit.surface_get_arrays(i)
		var positions: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = surface[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
		for j: int in positions.size():
			var p: Vector3 = positions[j]
			if p.y>.845 and p.y<.889:
				rear = maxf(rear,p.z)
			if suit.surface_get_material(i)==fitting.fabrics[trim] and p.y<.90:
				# Inspect both complete trim loops. The higher side seam is
				# shared with the hip, the lower front and back follow the thigh.
				var side: int = int(p.x>0.)
				var k: int = j*4
				if bones[k]==0 and bones[k+1]==6+side*7 and weights[k+1]>0. and absf(weights[k]+weights[k+1]-1.)<.001:
					rims[side] += 1
					if p.y<.802 and absf(p.x)>.032:
						check(weights[k+1]>.65,"Loose lower binding "+str(p))
						lower_arcs[side*2+int(p.z>0.)] += 1
				else:
					check(false,key+" edge detached from thigh at "+str(p))
					return
	check(mini(rims[0],rims[1])>=720,"Missing leg binding "+key)
	for count: int in lower_arcs:
		check(count>0,"Missing lower arc")
	check(rear>.117 and rear<.127,key+" and source proportions differ")

func joint(slot: int) -> Vector3:
	var rig: Skeleton3D = fitting.actor.rig
	return rig.to_global(rig.get_bone_global_pose(fitting.actor.motion.bones[slot]).origin)

func space(echo: bool = false) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	key.echo = echo
	house._unhandled_input(key)

func check_top_panels() -> void:
	# The print and cuffs can share a material. Check individual weights
	# on the imported mesh, including the separate trim and pocket.
	var cut: Mesh = fitting.garment.mesh
	var moving: int = 0
	for i: int in cut.get_surface_count():
		var surface: Array = cut.surface_get_arrays(i)
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = surface[Mesh.ARRAY_COLOR]
		for j: int in vertices.size():
			var y: float = vertices[j].y
			var fall: float = colors[j].b
			if y>=1.008 or colors[j].g>.5:
				if fall>.001:
					check(false,"Loose collar or sleeve "+fitting.choice)
					return
			elif y<.955:
				if fall<.08 or (y<.89 and fall<.74):
					check(false,"Pinned lower edge or trim "+fitting.choice)
					return
				moving += 1
	check(moving>600,"Missing loose hem "+fitting.choice)

func check_jump() -> void:
	var left: Vector3 = joint(8)
	var right: Vector3 = joint(15)
	var hips: float = joint(0).y
	var origin: Vector3 = fitting.global_position
	var heading: float = fitting.yaw
	var peak: float = 0.
	var low: float = 0.
	var airborne: int = 0
	var shoe_gap: float = 0.
	var response: float = 0.
	var top: bool = Wardrobe.TOPS.has(fitting.choice)
	var drop: float = 0.
	var lift: float = 0.
	if top:
		check_top_panels()
	space()
	for tick: int in 90:
		if tick==25:
			space()
		if tick%6==0:
			space(true)
		fitting.advance(1./60.)
		if top:
			if tick<30:
				drop = minf(drop,fitting.drape.y)
			elif tick<47:
				lift = maxf(lift,fitting.drape.y)
			if tick in [19,37,50]:
				for i: int in fitting.garment.mesh.get_surface_count():
					var mat: ShaderMaterial = fitting.garment.mesh.surface_get_material(i) as ShaderMaterial
					var motion: Vector4 = mat.get_shader_parameter("top_motion")
					check(absf(motion.y-fitting.drape.y)<.00001,"Hem layer lagged one frame "+fitting.choice)
		if tick in [11,29,47] and fitting.choice in STRAPS:
			check_straps()
		for delta: Vector3 in fitting.actor.hem.chest.offset:
			response = maxf(response,delta.length())
		var delta_y: float = joint(0).y-hips
		peak = maxf(peak,delta_y)
		low = minf(low,delta_y)
		var rise: float = minf(joint(8).y-left.y,joint(15).y-right.y)
		shoe_gap = maxf(shoe_gap,rise)
		if rise>.05:
			airborne += 1
		check(rise>-.002,"Shoes dipped below rug")
		check(fitting.global_position==origin and fitting.yaw==heading,"Jump left the fitting spot")
	check(peak>.17 and peak<.22 and low<-.05 and low>-.10,"Invalid jump arc")
	check(airborne>=18 and airborne<=25 and shoe_gap>.20,"Incorrect shoe clearance")
	check(joint(8).distance_to(left)<.001 and joint(15).distance_to(right)<.001,"Landing slid")
	check(not fitting.jump.active() and not fitting.jump.pending and fitting.jump.camera==0.,"Jump did not settle")
	if top:
		check(drop<-.006 and lift>.008 and lift-drop<.046,"Incorrect jump follow-through "+fitting.choice)
		check(absf(fitting.drape.y)<.002,"Top failed to settle "+fitting.choice)
		print(fitting.choice," hem down/up mm ",snappedf(drop*1000.,.1)," / ",snappedf(lift*1000.,.1))
	check(response>.006 and response<=.0121,"Torso response out of range "+fitting.choice)
	for speed: Vector3 in fitting.actor.hem.chest.velocity:
		check(speed.length()<.012,"Torso did not settle after landing "+fitting.choice)
	print(fitting.choice," jump cm ",snappedf(peak*100.,.1)," foot lift cm ",snappedf(shoe_gap*100.,.1))

func check_twirl() -> float:
	var start: float = fitting.yaw
	var flare: float = 0.
	var lag: float = 0.
	var bend: float = 0.
	var speed: float = 0.
	var rig: Skeleton3D = fitting.actor.rig
	var contacts: int = 0
	var foot: int = -1
	var settled: float = 0.
	var skirt: Mesh = fitting.garment.mesh
	var panels: int = 0
	for i: int in skirt.get_surface_count():
		var arrays: Array = skirt.surface_get_arrays(i)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for j: int in positions.size():
			if colors[j].b>.15:
				var fabric: ShaderMaterial = skirt.surface_get_material(i) as ShaderMaterial
				check(fabric.get_shader_parameter("has_skirt") and fabric.get_shader_parameter("skirt")==fitting.gown.texture,"Unbound trim "+fitting.choice)
				var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
				var y: float = clampf((1.008-positions[j].y)/fitting.gown.length,0.,1.)
				check(absf(coords[j].y-(y*7.+.5)/8.)<.002,"Panel scale "+fitting.choice)
				panels += 1
				break
	check(panels>0,"Missing skirt "+fitting.choice)
	press("twirl")
	for frame: int in 330:
		var prev: float = fitting.yaw
		advance(1)
		if fitting.swing>=0 and fitting.swing!=foot:
			contacts += 1
			foot = fitting.swing
		speed = maxf(speed,absf(fitting.yaw-prev)*60.)
		check(fitting.yaw>=prev-.0001,"Spin reversed")
		flare = maxf(flare,fitting.gown.peak)
		lag = maxf(lag,absf(fitting.gown.lag[-1]))
		if frame>295:
			settled = maxf(settled,fitting.gown.peak)
		for slot: int in [12,19]:
			var hand: int = fitting.actor.motion.bones[slot]
			var neutral: Quaternion = rig.get_bone_rest(hand).basis.get_rotation_quaternion()
			bend = maxf(bend,neutral.angle_to(rig.get_bone_pose_rotation(hand)))
	check(absf(fitting.yaw-start-TAU)<.001 and fitting.spin_time<0.,"Incomplete twirl")
	check(contacts==8 and speed<3. and bend<.54,"Unsafe footfall or wrist rotation")
	check(flare>.025 and flare<=.166*fitting.gown.length and lag>.08 and lag<.7,"Rigid or unstable "+fitting.choice)
	check(settled<.009 and absf(fitting.gown.lag[-1])<.01,"Did not settle "+fitting.choice)
	print(fitting.choice," steps ",contacts," rad/s ",speed," wrist degrees ",rad_to_deg(bend)," peak flare mm ",flare*1000.," settled mm ",settled*1000.)
	return flare

func advance(frames: int) -> void:
	for i: int in frames:
		var a: Vector3 = joint(8)
		var b: Vector3 = joint(15)
		fitting.advance(1./60.)
		var left: Vector3 = joint(8)
		var right: Vector3 = joint(15)
		slide = maxf(slide,minf(left.distance_to(a),right.distance_to(b)))
		min_width = minf(min_width,fitting.to_local(right).x-fitting.to_local(left).x)
		clearance = minf(clearance,minf(left.y,right.y))
		check(fitting.drape.is_finite() and joint(12).is_finite() and joint(19).is_finite(),"Unstable pose")

func check_cabinet() -> void:
	var cabinet: Room.DressingRoom = house.dressing
	press("rack")
	await physics_frame
	check(not cabinet.satin_display.is_visible_in_tree() and not cabinet.doors_clear(),"Rack exposed at startup")
	var panel: Vector2 = house.eye.unproject_position(Vector3(2.83,1.38,-1.98))
	check(house.pick(panel).get("collider") in cabinet.cabinet_doors,"Cabinet click missed")
	house.click_object(panel)
	check(cabinet.doors_open,"Door did not open on click")
	cabinet.advance_doors(.36)
	var hinge: AnimatableBody3D = cabinet.cabinet_doors[0]
	var halfway: float = hinge.rotation.y
	check(halfway<-.5 and halfway>-1.2 and not cabinet.doors_clear(),"Opening motion or lockout")
	press("cabinet")
	check(is_equal_approx(hinge.rotation.y,halfway),"Door jumped on reversal")
	cabinet.advance_doors(1.)
	check(not cabinet.satin_display.visible and is_zero_approx(hinge.rotation.y),"Reversal failed")
	press("cabinet")
	cabinet.advance_doors(1.)
	check(cabinet.doors_clear() and cabinet.satin_display.visible,"Opening failed")
	check(hinge.rotation.y<-PI*.5 and cabinet.cabinet_doors[1].rotation.y>PI*.5,"Hinges blocked")
	press("rack")
	check(not cabinet.doors_open,"Back left doors open")
	cabinet.advance_doors(1.)
	await physics_frame
	verify_item("Original")
	press("walk")
	house.eye.position = Vector3(3.06,1.51,-1.05)
	house.eye.look_at(Vector3(3.30,1.38,-1.98))
	house.click_object(house.eye.unproject_position(Vector3(3.30,1.38,-1.98)))
	check(house.rack_open and cabinet.doors_open and house.mode=="wardrobe","Walk click missed cabinet")
	press("rack")
	cabinet.advance_doors(1.)

func waist_panel(i: int, pose: Array[Transform3D]) -> TriangleMesh:
	var arrays: Array = fitting.garment.mesh.surface_get_arrays(i)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for j: int in points.size():
		var point: Vector3 = points[j]
		if point.y>1.03:
			continue
		var moved: Vector3 = Vector3.ZERO
		for k: int in range(j*4,j*4+4):
			moved += (pose[bones[k]]*point)*weights[k]
		points[j] = moved*1000.
	var faces: PackedVector3Array = PackedVector3Array()
	for j: int in range(0,indices.size(),3):
		if points[indices[j]].y>800. and points[indices[j]].y<990.:
			for k: int in 3:
				faces.append(points[indices[j+k]])
	var result: TriangleMesh = TriangleMesh.new()
	check(result.create_from_faces(faces),"Missing waist surface")
	return result

func check_waistband() -> float:
	var pose: Array[Transform3D] = relative_pose(0)
	var cut: Mesh = fitting.garment.mesh
	var last: int = cut.get_surface_count()-1
	check(last==fitting.cuts["RoseSet"].get_surface_count(),"Missing turned waistband")
	var band: TriangleMesh = waist_panel(last,pose)
	var skin: TriangleMesh
	for i: int in last:
		if cut.surface_get_material(i)==fitting.fabrics["ArmInsert"]:
			skin = waist_panel(i,pose)
	var gap: float = INF
	for h: float in [934.,946.]:
		var center: Vector3 = Vector3(0.,h,-14.)
		for j: int in 48:
			var ray: Vector3 = Vector3.FORWARD.rotated(Vector3.UP,TAU*(j+.35)/48.)
			var edge: Vector3 = center+ray*200.
			var cloth: Dictionary = band.intersect_segment(edge,center)
			var waist: Dictionary = skin.intersect_segment(edge,center)
			if cloth.is_empty() or waist.is_empty():
				check(false,"Gap in the waistband")
				return 0.
			gap = minf(gap,(Vector3(cloth.position)-Vector3(waist.position)).dot(ray))
	check(gap>1.,"Waist through shorts at "+str(fitting.tee.time))
	return gap

func finish_change(key: String) -> void:
	var change: Wardrobe.TeeChange = fitting.tee
	check(fitting.changing() and change.target==key,key+" bypassed pickup")
	if not fitting.changing():
		return
	check(house.controls.wardrobe_hint.text.contains(Wardrobe.NAMES[key]),"Stale hint "+key)
	var held: bool = false
	var returned: bool = false
	var raised: bool = false
	var seconds: float = 0.
	var peak: float = 0.
	var removing: bool = change.removing
	var lifted_off: bool = false
	var dropped: bool = false
	var covered: bool = false
	var released: bool = false
	var band_gap: float = INF
	var prior: Dictionary[int,Quaternion] = {}
	var rail: MeshInstance3D = house.dressing.rail[key]
	var wood: MeshInstance3D = house.dressing.hangers[key]
	var step_heights: Vector2 = Vector2.ZERO
	var cuff_lifts: Vector2 = Vector2.ZERO
	var expect_shorts: bool = Wardrobe.with_shorts(change.previous)!=Wardrobe.with_shorts(key)
	var shorts_time: float = 0.
	var zip_samples: int = 0
	var access: float = 0.
	var support_error: float = 0.
	var last_pull: float = 1. if removing and change.previous=="Original" else 0.
	var stroke: float = 0.
	var lens_distance: float = INF
	var minimum_width: float = INF
	var forward_ticks: int = 0
	var walk_ticks: int = 0
	for frame: int in 2400:
		var ankle_l: Vector3 = joint(8)
		var ankle_r: Vector3 = joint(15)
		fitting.advance(1./60.)
		var drift: float = minf(ankle_l.distance_to(joint(8)),ankle_r.distance_to(joint(15)))
		check(drift<.002,"Both feet moved during changing at "+str(change.time))
		if not fitting.changing():
			break
		seconds += 1./60.
		if change.aligning:
			continue
		if change.route.active:
			var separation: Vector3 = fitting.to_local(joint(15))-fitting.to_local(joint(8))
			minimum_width = minf(minimum_width,separation.x)
			if not change.route.returning:
				walk_ticks += 1
				if (-fitting.basis.z).dot(change.route.destination.normalized())>.80:
					forward_ticks += 1
		if not change.removing and not change.bottoms.active and change.time>3.15 and change.time<4.21:
			change.frame_view(house.eye)
			var lens: Vector3 = house.eye.global_position-fitting.global_position
			lens_distance = minf(lens_distance,Vector2(lens.x,lens.z).length())
		var cabinet_key: String = Room.DressingRoom.SET_IDS[fitting.satin_index]
		var with_shorts: bool = fitting.shorts_mesh.get_surface_override_material(fitting.shorts_surface)==fitting.shorts_original
		var expected: Mesh = change.shorts_fit if with_shorts else fitting.cuts["RoseSet"]
		check(fitting.garment.mesh==expected and change.set_key==cabinet_key,"Missing collection set")
		if with_shorts and frame%103==0:
			band_gap = minf(band_gap,check_waistband())
		check(not house.dressing.rail[cabinet_key].visible,"Duplicate set during change")
		var hidden: bool = change.insert.get_shader_parameter("covered_shoulders")
		check(not fitting.fabrics["ArmInsert"].get_shader_parameter("covered_shoulders"),"Shared skin material changed")
		if (change.previous if change.removing else key)=="Original":
			if change.time>9.72:
				check(hidden,"Shoulder poked through the original sweater")
				covered = true
			elif change.time<9.66:
				check(not hidden,"Shoulder did not reappear under the open sweater")
				released = true
			if change.time>8.45 and change.time<9.67:
				check(change.zip.slider.visible and change.zip.seam_count>18,"Zipper seam missing")
				access = maxf(access,change.pads[1].distance_to(change.zip.pull))
				support_error = maxf(support_error,change.pads[0].distance_to(change.zip.anchor))
				var travel: float = (change.zip.amount-last_pull)*(-1. if change.removing else 1.)
				check(travel>=0. and travel<.03,"Jump or reversal along zip")
				stroke += travel
				last_pull = change.zip.amount
				zip_samples += 1
		else:
			check(not hidden,"Shoulder mask leaked into another garment")
		var count: int = int(rail.visible)+int(change.hanging.visible)+int(change.carried.visible)
		check(count==1 and rail.visible!=change.handed,"Duplicated or lost "+key)
		if change.hanging.visible:
			check(change.hanging.mesh==rail.mesh and change.time<Wardrobe.TeeChange.GATHER,"Wrong hanging cut "+key)
		var pick: StaticBody3D = rail.get_node("Pick") as StaticBody3D
		check((pick.collision_layer!=0)==rail.visible,"Ghost pickup target")
		for slot: int in [10,11,12,17,18,19]:
			var rot: Quaternion = fitting.actor.rig.get_bone_pose_rotation(fitting.actor.motion.bones[slot])
			if prior.has(slot):
				var angle: float = prior[slot].angle_to(rot)
				if angle>maxf(.31,peak):
					print("Fast arm ",key," slot ",slot," at ",change.time," remove ",change.removing," shorts ",change.bottoms.time," degrees ",rad_to_deg(angle))
				peak = maxf(peak,angle)
			prior[slot] = rot
		if change.bottoms.active:
			shorts_time += 1./60.
			check(expect_shorts and not with_shorts and change.bottoms.cloth.visible,"Duplicate shorts")
			check(not change.handed and not hidden,"Shorts and outer transfer overlapped")
			for side: int in 2:
				cuff_lifts[side] = maxf(cuff_lifts[side],change.foot(side).y)
			continue
		if change.removing:
			check(change.outgoing.visible and not change.outer.is_empty(),"Outgoing cloth missing")
			var from_dress: bool = change.previous in TWIRLS or change.previous=="Swimsuit"
			check(fitting.shorts_mesh.get_surface_override_material(fitting.shorts_surface)==(fitting.hidden_shorts if from_dress else fitting.shorts_original),"Wrong bottom for prior outfit")
			if change.previous=="Original":
				lifted_off = lifted_off or (change.time<6.2 and change.zip.amount==0.)
			elif change.onepiece() and change.elapsed>2.:
				lifted_off = lifted_off or change.foot(0).y>.17
			elif change.time>7. and change.time<7.22:
				lifted_off = lifted_off or minf(joint(12).y,joint(19).y)>joint(5).y+.18
			if change.elapsed>7.:
				var seat: Vector4 = change.outer[0].get_shader_parameter("tee_drop")
				dropped = Vector3(seat.x,seat.y,seat.z).distance_to(Wardrobe.TeeChange.STOOL)<.004
			continue
		if change.time>1.29 and change.time<1.92:
			check(wood.global_position.distance_to(change.pivot)<.0001,"Hook left rail")
			check(rail.to_global(change.pivot).distance_to(change.pivot)<.0001,"Drifting collar "+key)
			check(rail.basis.is_equal_approx(wood.basis),"Detached during swivel "+key)
		if change.time>1.94 and change.time<1.96:
			check(with_shorts==(key=="Original" or key in Wardrobe.TOPS),"Wrong bottom for "+key)
			for side: int in 2:
				var anchor: Vector3 = change.pickup+change.rail_span.rotated(Vector3.UP,change.facing)*(-1. if side==0 else 1.)
				check(change.to_global(change.pads[side]).distance_to(anchor)<.004,"Missed shoulder "+key)
				var contact: Vector3 = rail.to_local(change.to_global(change.pads[side]))
				var gap: float = INF
				for i: int in rail.mesh.get_surface_count():
					var points: PackedVector3Array = rail.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
					for point: Vector3 in points:
						gap = minf(gap,point.distance_squared_to(contact))
				check(sqrt(gap)<.005,"Missed actual fabric "+key+" by "+str(sqrt(gap)*1000.)+" mm")
			held = true
		if change.time>4.9 and change.time<5.1:
			returned = fitting.position.distance_to(Wardrobe.CENTER)<.001
		if key=="Original":
			raised = raised or (change.time>9.7 and change.zip.amount==1.)
		elif change.onepiece():
			for side: int in 2:
				step_heights[side] = maxf(step_heights[side],change.foot(side).y)
			raised = step_heights.x>.17 and step_heights.y>.17
		elif change.time>7. and change.time<7.22:
			raised = raised or minf(joint(12).y,joint(19).y)>joint(5).y+.18
		if frame%60==0:
			space()
			check(not fitting.jump.active() and not fitting.jump.pending,"Jump entered dressing motion")
	check(not fitting.changing() and seconds>10. and seconds<38.,"Dressing timer did not complete")
	print("Walk ",key," min stance ",minimum_width," forward ",forward_ticks,"/",walk_ticks," zip mm ",access*1000.)
	check(forward_ticks>.70*walk_ticks and walk_ticks>30,"Sideways approach "+key)
	check(minimum_width>.08,"Feet crossed during the walk "+key)
	check(is_finite(lens_distance) and lens_distance>.95,"Camera crossed the actor "+key)
	if change.previous=="Original" or key=="Original":
		check(zip_samples>55 and access<.005 and not change.zip.slider.visible,"Lost zipper contact "+key)
		check(support_error<.009 and stroke>.99,"Missed hem support or partial zip stroke "+key)
	if expect_shorts:
		print(key," shorts seconds ",shorts_time," peak finger error mm ",change.bottoms.pad_error*1000.)
		check(change.bottoms.pad_error<.005,"Missed waistband or folded shorts "+key)
		check(shorts_time>8. and cuff_lifts.x>.21 and cuff_lifts.y>.21,"Missed cuff step "+key)
	else:
		check(is_zero_approx(shorts_time),"Unnecessary shorts change "+key)
	if removing:
		check(lifted_off and dropped and change.stored==change.previous,"Missed removal or ottoman landing")
		if change.previous=="Original":
			check(covered and released,"Missing sweater shoulder handoff")
	check(held and returned and raised and not change.carried.visible,"Missing contact, return or sleeve lift")
	check(wood.basis.is_equal_approx(Basis.IDENTITY) and rail.transform.is_equal_approx(Transform3D.IDENTITY),"Hanger did not settle")
	check(change.grip_error<.005 and peak<.31,"Unstable dressing grip or arm flip")
	for i: int in fitting.garment.mesh.get_surface_count():
		check(not fitting.garment.get_surface_override_material(i),"Base material leaked")
	house.refresh_controls()
	verify_item(key)
	if key=="Original" or key in Wardrobe.TOPS:
		check(is_finite(band_gap),"No waistband samples")
	print(Wardrobe.NAMES[key]," seconds ",seconds," grip mm ",change.grip_error*1000.," peak joint degrees ",rad_to_deg(peak)," waistband clearance mm ",band_gap)

func check_interruptions() -> void:
	press("wear_Satin5")
	press("wear_Original")
	press("wear_CatTee",true)
	for i: int in 180:
		fitting.advance(1./60.)
	check(fitting.tee.removing and fitting.tee.outgoing.visible,"Missing original sweater")
	check(fitting.tee.set_key=="Satin5" and not house.dressing.rail["Satin5"].visible,"Forgot the last cabinet selection")
	for layer: ShaderMaterial in fitting.tee.lining.values():
		if layer.get_shader_parameter("finish")>=45:
			check(layer.get_shader_parameter("satin_print")==4,"Changed cabinet print")
	var cancel: InputEventKey = InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	house._unhandled_input(cancel)
	check(not fitting.tee.outgoing and fitting.tee.stored.is_empty(),"Cancellation left a second sweater")
	verify_item("Original")
	press("wear_Hoodie",true)
	for tick: int in 180:
		fitting.advance(1./60.)
		if fitting.tee.zip.slider.visible and fitting.tee.zip.amount<.6:
			break
	check(fitting.tee.zip.slider.visible,"Did not reach mid-zip")
	house._unhandled_input(cancel)
	check(not fitting.tee.zip.slider.visible and not fitting.tee.outgoing,"Detached slider after cancel")
	verify_item("Original")
	press("wear_Satin3",true)
	for tick: int in 720:
		fitting.advance(1./60.)
	check(fitting.tee.bottoms.active and fitting.tee.set_key=="Satin3","Cabinet skipped shorts transfer")
	house._unhandled_input(cancel)
	check(fitting.satin_index==4 and fitting.position==Wardrobe.CENTER,"Cancel lost previous cabinet selection")
	verify_item("Original")
	press("wear_Sundress",true)
	# Include the trip to the ottoman before the opposite rail.
	for tick: int in 1660:
		fitting.advance(1./60.)
		if fitting.tee.hanging.visible:
			break
	check(fitting.tee.hanging.visible,"Failed to reach the opposite bank at %.3f s, yaw %.2f"%[fitting.tee.time,fitting.yaw])
	house._unhandled_input(cancel)
	check(not fitting.tee.hanging.visible and not fitting.tee.carried.visible,"Hanging copy left after cancellation")
	verify_item("Original")
	press("wear_CatTee",true)
	for i: int in 732:
		fitting.advance(1./60.)
	check(fitting.tee.handed,"Test did not reach the carry")
	house._unhandled_input(cancel)
	check(not fitting.changing() and not fitting.tee.carried.visible and fitting.position==Wardrobe.CENTER,"Cancel left a prop")
	verify_item("Original")
	press("wear_CatTee",true)
	cancel.keycode = KEY_ENTER
	house._unhandled_input(cancel)
	verify_item("CatTee")
	press("wear_Hoodie")
	press("wear_CatTee",true)
	press("wear_Sundress")
	check(not fitting.changing(),"Another outfit left the transfer active")
	verify_item("Sundress")
	press("wear_CatTee",true)
	finish_change("CatTee")
	check(fitting.tee.stored=="Sundress","Dress missing from seat")
	house.update_view()
	house.click_object(house.eye.unproject_position(Wardrobe.TeeChange.STOOL-Vector3.UP*.06))
	check(fitting.changing() and fitting.tee.target=="Sundress","Ottoman missed")
	skip_change()
	verify_item("Sundress")
	press("wear_Original")

func run() -> void:
	house = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(house)
	house.set_physics_process(false)
	await physics_frame
	await physics_frame
	press("wardrobe")
	fitting = house.wardrobe
	if not fitting.active:
		push_error("Wardrobe needs reviewed Free3 model")
		quit(1)
		return
	check(house.dressing.rail.size()==Wardrobe.NAMES.size()-1+7,"Missing clothing")
	shared_body = fitting.shorts_mesh.mesh
	press("wear_StarryDress")
	for key: String in Wardrobe.NAMES:
		press("wear_"+key,key!="RoseSet")
		if key!="RoseSet":
			finish_change(key)
		advance(4)
		verify_item(key)
		if key!="Original":
			check_waist_profile(key)
			check_panel_weights(key)
		if key in STRAPS:
			check_straps()
		if key in ["Swimsuit","RoseSet"]:
			check_leg_bindings(key)
		check(house.controls.buttons["twirl"].visible==(key in TWIRLS),"Twirl control mismatch "+key)
		if key=="Swimsuit":
			press("turn_outfit")
			advance(130)
			fitting.turning = Wardrobe.FRONT
			advance(130)
			verify_item(key)
		check(house.controls.buttons["hood"].visible==(key=="Hoodie"),"Hood control leaked")
		if key=="Hoodie":
			var hair: ShaderMaterial = fitting.actor.hair_motion.material
			check(fitting.raised() and hair.get_shader_parameter("hood_up"),"Hair not tucked")
			var up: Mesh = fitting.garment.mesh
			press("turn_outfit")
			advance(130)
			press("hood")
			check(fitting.garment.mesh!=up and not hair.get_shader_parameter("hood_up"),"Hair not restored")
			press("hood")
			check(fitting.garment.mesh==up and hair.get_shader_parameter("hood_up"),"Failed to raise hood")
			fitting.turning = Wardrobe.FRONT
			advance(130)
		else:
			check(not fitting.actor.hair_motion.material.get_shader_parameter("hood_up"),"Hair stayed tucked")
	press("wear_Original")
	await check_cabinet()
	await physics_frame
	await physics_frame
	var hits: int = 0
	for key: String in house.dressing.rail:
		var item: MeshInstance3D = house.dressing.rail[key]
		var centre: Vector3 = item.to_global(item.get_aabb().get_center())
		var camera: Camera3D = house.eye
		var index: int = Room.DressingRoom.SET_IDS.find(key)
		if index>=0:
			# Click both halves through the actual rack camera, then the matching swatch.
			for offset: float in [.060,-.136]:
				press("rack")
				press("cabinet")
				house.dressing.advance_doors(1.)
				await physics_frame
				var screen: Vector2 = camera.unproject_position(centre+Vector3.UP*offset)
				check(house.rack_open and camera.get_viewport().get_visible_rect().has_point(screen),"Offscreen "+key)
				check(not house.controls.pages["wardrobe"].get_global_rect().has_point(screen),"Blocked by controls "+key)
				house.click_object(screen)
				skip_change()
				house.dressing.advance_doors(1.)
				check(not house.dressing.satin_display.visible,"Rack visible after selection")
				check_satin(index)
				press("wear_Original")
			press("wear_"+key)
			check_satin(index)
			press("wear_Original")
			hits += 1
			continue
		# Stand between LIYA and the rack so her body doesn't block a click.
		if key=="Original":
			press("wear_CatTee")
			await physics_frame
		camera.position = Vector3(centre.x-.075,1.49,lerpf(Room.DressingRoom.MID,centre.z,.51))
		camera.look_at(centre)
		house.click_object(camera.unproject_position(centre))
		check(fitting.changing() and fitting.tee.target==key,"Rail missed "+key)
		skip_change()
		if fitting.choice==key:
			hits += 1
		else:
			print("Rail miss ",key," got ",fitting.choice)
		press("wear_Original")
	check(hits==house.dressing.rail.size(),"Rail pick mismatch")
	check_interruptions()
	house.update_view()
	# Browsing preserves the chosen outfit and zoom. A direct switch
	# between two colors must restore the first hanger and its collider.
	house.eye.fov = 60.
	press("rack")
	press("rack")
	check(not house.rack_open and is_equal_approx(house.eye.fov,60.),"Lost mirror view")
	verify_item("Original")
	press("wear_Satin1")
	press("rack")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	house.shortcut(escape)
	check_satin(0)
	press("wear_Satin7")
	check_satin(6)
	house.eye.fov = 66.
	# The hanging set is an exclusive outfit. Each dress must restore the
	# folded shorts, release elastic support and return both pieces.
	for key: String in TWIRLS:
		press("wear_RoseSet")
		press("wear_"+key)
		verify_item(key)
		var dress: Mesh = fitting.garment.mesh
		for i: int in dress.get_surface_count():
			for fabric: String in ["RoseJersey","RoseBinding","RoseBand"]:
				check(dress.surface_get_material(i)!=fitting.fabrics[fabric],"Extra layer on "+key)
	press("wear_StarryDress")
	press("turn_outfit")
	advance(128)
	check(absf(fitting.yaw-Wardrobe.FRONT-PI)<.02 and fitting.swing<0,"Turn failed to settle")
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = Vector2(460.,266.)
	event.relative = Vector2(390.,0.)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	house._unhandled_input(event)
	check(absf(fitting.turning-Wardrobe.FRONT)<.04,"Drag failed")
	advance(14)
	press("wear_WeddingDress")
	verify_item("WeddingDress")
	event.relative.x = -250.
	house._unhandled_input(event)
	advance(145)
	check(fitting.swing<0 and absf(fitting.turning-fitting.yaw)<.02,"Reversal failed")
	var flares: Dictionary[String,float] = {}
	for key: String in TWIRLS:
		press("wear_"+key)
		verify_item(key)
		flares[key] = check_twirl()
	check(flares["KnitDress"]<flares["Sundress"] and flares["SwimDress"]<flares["WeddingDress"],"Skirts respond identically")
	press("twirl")
	advance(99)
	fitting.drag_turn(-.84)
	advance(190)
	check(fitting.swing<0 and absf(fitting.yaw-fitting.turning)<.012,"Could not interrupt spin")
	check(slide<.002 and min_width>.125 and clearance>.11 and clearance<.14,"Unsafe stance")
	print("Rail hits ",hits," support drift mm ",slide*1000.," ankle width ",min_width," height ",clearance)
	for key: String in Wardrobe.NAMES:
		press("wear_"+key)
		check_jump()
		verify_item(key)
	press("wear_WeddingDress")
	press("twirl")
	for tick: int in 75:
		fitting.advance(1./60.)
	space()
	var lifted: bool = false
	for tick: int in 220:
		fitting.advance(1./60.)
		if fitting.jump.active():
			lifted = lifted or fitting.jump.air>.1
			check(fitting.swing<0 and fitting.spin_time<0.,"Jump overlapped a turn")
	check(lifted and not fitting.jump.active(),"Missed jump during twirl")
	press("walk")
	verify_item("WeddingDress")
	press("wardrobe")
	house.seat_liya = true
	press("wear_RoseSet")
	await visit("chair")
	check(house.corner.chair.occupied and fitting.at_desk and fitting.actor.hem.sweater.get_shader_parameter("replaced"),"Chair handoff lost fitted outfit")
	check(fitting.actor.hem.chest.supported,"Seated outfit lost support")
	await visit("wardrobe")
	verify_item("RoseSet")
	press("wear_WeddingDress")
	verify_item("WeddingDress")
	await visit("writing")
	check(house.writer.visible and not fitting.active and fitting.at_desk,"Diary not restored")
	await visit("wardrobe")
	verify_item("WeddingDress")
	check(fitting.actor.get_parent()==fitting and not house.writer.visible,"Duplicate avatar")
	print("WARDROBE passed ",not failed)
	quit(int(failed))
