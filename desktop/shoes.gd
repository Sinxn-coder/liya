extends RefCounted

var worn: Array[MeshInstance3D] = []
var wardrobe_pair: Array[Mesh] = [null,null]
var stored: Array[Node3D] = []
var outside: bool = false
var leg_motion: RefCounted
var rack: Array[MeshInstance3D] = []
var slots: Array[Vector3] = []
var pending: String = ""
var destination: Vector3
var changing: bool = false
var elapsed: float = 0
var stance: Array[Vector3] = []
const Fit = preload("res://shoe_fit.gd")
const STEP: float = 3.65
const STATION: Vector3 = Vector3(-1.61,0,-3.205)
const TRAY: Vector3 = Vector3(-1.61,0,-3.55)
const INDOOR_FABRICS: Array[String] = ["Petal","Ribbon","Piping","Cream","Berry","Butter","Leaf","Cocoa","Blush"]

func load_model(name: String) -> Node3D:
	var path: String = ProjectSettings.globalize_path("res://../.local/world/"+name+".glb")
	if not FileAccess.file_exists(path):
		return null
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(path,state)!=OK:
		return null
	return doc.generate_scene(state) as Node3D

func fit(rig: Skeleton3D, legs: RefCounted, room: Node) -> void:
	var tray: Node3D = load_model("ShoeTray")
	var indoor: Node3D = load_model("Chappals")
	var outdoor: Node3D = load_model("MaryJanes")
	if not tray or not indoor or not outdoor:
		for part: Node3D in [tray,indoor,outdoor]:
			if part:
				part.free()
		return
	room.add_child(tray)
	tray.position = TRAY
	tray.scale.x = 1.58
	for root: Node3D in [indoor,outdoor]:
		room.add_child(root)
		root.position = TRAY+Vector3(0,.041,.026)
		root.scale = Vector3.ONE*1.115
		stored.append(root)
		attach(root,rig,legs)
	leg_motion = legs
	legs.sole_thickness = .014
	select_pair(false)

func route(label: String, goal: Vector3) -> bool:
	pending = ""
	if worn.size()!=4 or (goal.z< -4)==outside:
		return false
	pending = label
	destination = goal
	return true

func begin(rig: Skeleton3D,motion: RefCounted) -> void:
	changing = true
	elapsed = 0
	stance.clear()
	for i: int in 2:
		stance.append(rig.to_global(rig.get_bone_global_pose(motion.bones[8+i*7]).origin))
	print("Changing at tray ",stance)

func animate(dt: float, rig: Skeleton3D, motion: RefCounted) -> void:
	elapsed += dt
	var part: int = mini(1,int(elapsed/STEP))
	var t: float = clampf(elapsed/STEP-part,0,1)
	var side: float = -1 if part==0 else 1
	var old: int = int(outside)*2+part
	var fresh: int = int(not outside)*2+part
	var balance: float = smoothstep(0,.115,t)*smoothstep(1,.885,t)
	var bend: float = smoothstep(0,.45,elapsed)*smoothstep(STEP*2,STEP*2-.48,elapsed)
	var support: Vector3 = stance[1-part]
	var lateral: float = clampf(support.x-(stance[0].x+stance[1].x)*.5,-.1,.1)
	rig.global_position += Vector3(lateral*.92*balance,-.078*balance,-.066*balance)
	for j: int in [1,2,3,4,5]:
		var id: int = motion.bones[j]
		var pitch: float = [-.16,-.115,-.08,-.18,-.26][j-1]
		rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id)*Quaternion.from_euler(Vector3(pitch*bend,0,.025*side*balance)))
	for i: int in 2:
		var slot: int = 8+7*i
		var ankle: int = motion.bones[slot]
		var point: Vector3 = stance[i]
		var angle: float = 0
		if i==part:
			var start: Vector3 = slots[old]
			var end: Vector3 = slots[fresh]
			# Set down the old shoe, lift the heel out, aim the toes into the
			# other opening and press the heel down before taking weight.
			var put: float = smoothstep(.055,.235,t)
			var leave: float = clampf((t-.25)/.185,0,1)
			var cross: float = smoothstep(.435,.565,t)
			var enter: float = clampf((.785-t)/.22,0,1)
			var home: float = smoothstep(.82,.979,t)
			var exit_pose: Vector3 = Fit.passage(leave,old<2)
			var entry_pose: Vector3 = Fit.passage(enter,fresh<2)
			var pose: Vector3 = exit_pose.lerp(entry_pose,cross)
			var raised: float = sin(PI*put)+sin(PI*home)
			point = point.lerp(start,put).lerp(end,cross).lerp(stance[i],home)
			point += Vector3(.014*side*raised,pose.y+.106*raised+.014*sin(PI*cross),pose.z)
			angle = pose.x
			if old>=2:
				Fit.flex(rack[old],leave)
			if fresh>=2:
				Fit.flex(rack[fresh],enter)
			worn[old].visible = t<.244
			rack[old].visible = t>=.244
			worn[fresh].visible = t>=.804
			rack[fresh].visible = t<.804
		var hip: int = motion.bones[slot-2]
		var knee: int = motion.bones[slot-1]
		motion.solve(hip,knee,ankle,rig.to_local(point),Vector3((-.21 if i==0 else .21) if i==part else (-.075 if i==0 else .075),0,-1),1)
		if i==part and minf(absf(t-.244),absf(t-.804))<dt/STEP*.51:
			print("Tray contact error ",point.distance_to(rig.to_global(rig.get_bone_global_pose(ankle).origin)))
		var shin: Basis = (rig.global_basis*rig.get_bone_global_pose(knee).basis).orthonormalized()
		var flat: Basis = shin.inverse()*Basis(Vector3.RIGHT,angle)*rig.get_bone_global_rest(ankle).basis.orthonormalized()
		var blend: float = smoothstep(0,.35,elapsed)*smoothstep(STEP*2,STEP*2-.32,elapsed)
		rig.set_bone_pose_rotation(ankle,rig.get_bone_pose_rotation(ankle).slerp(flat.get_rotation_quaternion(),blend))
		rig.set_bone_pose_rotation(motion.bones[slot+1],Quaternion.IDENTITY)
		balance_arm(rig,motion,i)
	if elapsed>=STEP*2:
		changing = false
		select_pair(not outside)

func balance_arm(rig: Skeleton3D, motion: RefCounted, i: int) -> void:
	var side: float = -1 if i==0 else 1
	var wrist: int = motion.bones[12+7*i]
	var elbow: int = motion.bones[11+7*i]
	var arm: int = motion.bones[10+7*i]
	var shoulder: Vector3 = rig.get_bone_global_pose(arm).origin
	var joint: Vector3 = rig.get_bone_global_pose(elbow).origin
	var hand: Transform3D = rig.get_bone_global_pose(wrist)
	var length: float = shoulder.distance_to(joint)+joint.distance_to(hand.origin)
	# Lead the weight shift with the support arm. Let the other wrist follow the foot.
	var delay: float = .09 if (i==0)==outside else -.055
	var time: float = elapsed-delay
	var blend: float = smoothstep(0,.5+delay,elapsed)*smoothstep(0,.52-delay,STEP*2-elapsed)
	var lift: float = 0
	var reach: float = 0
	for foot: int in 2:
		var u: float = clampf((time-STEP*foot)/STEP,0,1)
		var load: float = smoothstep(0,.18,u)*smoothstep(1,.79,u)
		var slide: float = smoothstep(.12,.45,u)*smoothstep(.91,.58,u)
		if foot==i:
			lift += load*(.76+.24*cos(TAU*u))
		else:
			reach += load*(.56+.44*slide)
	var sway: float = sin(time*1.76+side*1.2+int(outside))
	var direction := Vector3(side*(.135+.255*lift+.044*reach+.021*sway),-1,-.10-.34*reach+.099*lift+.046*sway)
	var target: Vector3 = shoulder+direction.normalized()*length*(.978-.074*reach-.019*lift)
	var brace: float = 0
	var pole := Vector3(.43*side,-.18,1)
	var contact := Vector3(-1.347,1.009,-3.589)
	if i==1 and elapsed<STEP:
		# Release before her weight transfers away from the fixed jamb.
		brace = smoothstep(.0,.69,elapsed)*smoothstep(.12,.84,STEP-elapsed)
		var arc := Vector3(.045,.157,.115)*sin(PI*brace)
		target = target.lerp(rig.to_local(contact),brace)+arc
		pole = pole.lerp(Vector3(.8,-1,.4),brace)
		blend = maxf(blend,smoothstep(0,.26,elapsed)*smoothstep(0,.26,STEP*2-elapsed))
	motion.solve(arm,elbow,wrist,hand.origin.lerp(target,blend),pole,blend)
	var forearm: Vector3 = (rig.get_bone_global_pose(wrist).origin-rig.get_bone_global_pose(elbow).origin).normalized()
	var down: Vector3 = forearm.lerp(Vector3.DOWN,.38+.07*sway).normalized()
	var x: Vector3 = down*side
	var y: Vector3 = Vector3(side,0,.18+.21*reach+.08*sway).slide(x).normalized()
	hand.origin = rig.get_bone_global_pose(wrist).origin
	hand.basis = hand.basis.orthonormalized().slerp(Basis(x,y,x.cross(y)),blend)
	if i==1:
		var flat: Basis = rig.global_basis.orthonormalized().inverse()*Basis(Vector3.RIGHT,-.075)*Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
		hand.basis = hand.basis.slerp(flat,smoothstep(0,.8,brace))
		if brace>.999 and "--tray-arms" in OS.get_cmdline_user_args():
			print("Brace mm ",rig.to_global(hand.origin).distance_to(contact)*1000)
	preload("res://joint_rotation.gd").apply(rig,wrist,hand)
	for digit: int in 4:
		var relax: float = .19+.059*digit+.045*sin(time*2.3+side+digit*.26)-.08*lift
		for segment: int in 3:
			var bone: int = motion.bones[21+i*16+digit*3+segment]
			var curl: float = relax*[.78,1.0,.55][segment]
			var bent := Quaternion(Vector3.BACK,-side*curl)
			var flat_digit: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			if segment==0:
				flat_digit *= Quaternion(Vector3.UP,(digit-1.5)*.055)
			rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(bent.slerp(flat_digit,brace),blend))

func select_pair(garden: bool) -> void:
	outside = garden
	leg_motion.slippers = not garden
	for i: int in 2:
		for side: int in 2:
			worn[i*2+side].visible = i==int(outside)
			rack[i*2+side].visible = i!=int(outside)
	print("Footwear ", "Mary Janes" if outside else "chappals")

func attach(root: Node3D,rig: Skeleton3D,legs: RefCounted) -> void:
	for side: int in 2:
		var part: MeshInstance3D = root.find_child("LeftShoe" if side==0 else "RightShoe",true,false) as MeshInstance3D
		var prefix: String = "J_Bip_L_" if side==0 else "J_Bip_R_"
		part.position.x = (-.126 if side==0 else .126) if stored.size()==1 else 0.0
		rack.append(part)
		var foot: int = rig.find_bone(prefix+"Foot")
		slots.append(part.to_global(rig.get_bone_global_rest(foot).origin))
		var skin: Skin = Skin.new()
		for suffix: String in ["Foot","ToeBase"]:
			var joint: int = rig.find_bone(prefix+suffix)
			skin.add_bind(joint,rig.get_bone_global_rest(joint).affine_inverse())
		var mesh: ArrayMesh = ArrayMesh.new()
		var display: ArrayMesh = ArrayMesh.new()
		for i: int in part.mesh.get_surface_count():
			var data: Array = part.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = PackedInt32Array()
			var weights: PackedFloat32Array = PackedFloat32Array()
			for p: Vector3 in points:
				var toe: float = 0.0 if stored.size()==1 else smoothstep(.043,.113,-p.z)
				bones.append_array(PackedInt32Array([0,1,0,0]))
				weights.append_array(PackedFloat32Array([1-toe,toe,0,0]))
				if p.y<-.008 and stored.size()==1:
					legs.soles[side].append(p)
					legs.influences[side].append(Vector3(0,1-toe,toe))
			var uv: PackedVector2Array = PackedVector2Array()
			var depth: PackedVector2Array = PackedVector2Array()
			for p: Vector3 in points:
				uv.append(Vector2(p.x,p.y))
				depth.append(Vector2(p.z,0))
			data[Mesh.ARRAY_TEX_UV] = uv
			data[Mesh.ARRAY_TEX_UV2] = depth
			display.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			var source: StandardMaterial3D = part.mesh.surface_get_material(i)
			var fabric: Material = source
			if "Honey" not in source.resource_name:
				var finish: ShaderMaterial = ShaderMaterial.new()
				if stored.size()==1:
					finish.shader = preload("res://chappals.gdshader")
					finish.set_shader_parameter("part",INDOOR_FABRICS.find(source.resource_name))
				else:
					finish.shader = preload("res://footwear.gdshader")
					finish.set_shader_parameter("finish",1 if "Ribbon" in source.resource_name else 0)
				finish.set_shader_parameter("dye",source.albedo_color)
				finish.set_shader_parameter("weave",preload("res://surfaces/rough_linen_diff_1k.jpg"))
				fabric = finish
			display.surface_set_material(i,fabric)
			data[Mesh.ARRAY_BONES] = bones
			data[Mesh.ARRAY_WEIGHTS] = weights
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			mesh.surface_set_material(i,fabric)
		part.mesh = display
		var shoe: MeshInstance3D = MeshInstance3D.new()
		shoe.name = part.name
		rig.add_child(shoe)
		shoe.mesh = mesh
		shoe.skin = skin
		shoe.skeleton = NodePath("..")
		worn.append(shoe)
		if stored.size()==2:
			Fit.flexible(part,false,-1 if side==0 else 1)
