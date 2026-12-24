extends "res://check_bed_rest.gd"
## Exercise pose changes with no blanket hiding the hands. Include the
## finger pads beyond the last joints, and both directions through prone.
var deepest: Dictionary[String,float] = {}
var where: Dictionary[String,String] = {}
var current: String
var tips: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
var last_palm: Array[Basis] = []

# Verify the posed surfaces on the original Free3 model. Ankle and wrist
# heights alone miss visible air gaps at the toes and fingertips.
func rest_gaps_mm() -> Vector2:
	var mesh: MeshInstance3D = room.wardrobe.shorts_mesh
	var bones: Array[Transform3D] = []
	for k: int in mesh.skin.get_bind_count():
		var label: StringName = mesh.skin.get_bind_name(k)
		var id: int = nap.rig.find_bone(label) if label else mesh.skin.get_bind_bone(k)
		bones.append(nap.frame*nap.rig.get_bone_global_pose(id)*mesh.skin.get_bind_pose(k))
	var foot: PackedVector3Array = PackedVector3Array()
	var hand: PackedVector3Array = PackedVector3Array()
	var support: Dictionary[Vector2i,float] = {}
	var sleeve: Dictionary[Vector2i,float] = {}
	for section: int in [0,2]:
		var arrays: Array = mesh.mesh.surface_get_arrays(section)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride: int = ids.size()/vertices.size()
		for j: int in vertices.size():
			var v: Vector3 = vertices[j]
			var top: bool = v.x*nap.roll>0.
			if section==2 and (top or absf(v.x)<.30 or not nap.long_sleeves):
				continue
			if section==0 and v.y>.11 and (absf(v.x)<.30 or (top and absf(v.x)<.49) or (not top and nap.long_sleeves)):
				continue
			var p: Vector3 = Vector3.ZERO
			for n: int in stride:
				var k: int = j*stride+n
				p += (bones[ids[k]]*v)*weights[k]
			var cell: Vector2i = Vector2i((Vector2(p.x,p.z)/.005).floor())
			if section==2 or (v.y>.11 and not top):
				sleeve[cell] = maxf(sleeve.get(cell,0.),p.y)
			elif v.y>.11:
				hand.append(p)
			elif top:
				foot.append(p)
			else:
				support[cell] = maxf(support.get(cell,0.),p.y)
	return Vector2(separation(foot,support),separation(hand,sleeve))

func separation(points: PackedVector3Array, support: Dictionary[Vector2i,float]) -> float:
	var nearest: float = INF
	for p: Vector3 in points:
		var cell: Vector2i = Vector2i((Vector2(p.x,p.z)/.005).floor())
		for a: int in range(-1,2):
			for b: int in range(-1,2):
				nearest = minf(nearest,p.y-support.get(cell+Vector2i(a,b),0.))
	return nearest*1000.

func measure(id: String, gap_mm: float, side: int, p: Vector3) -> void:
	if gap_mm<deepest.get(id,1000.):
		deepest[id] = gap_mm
		where[id] = "%s roll %.3f side %d at %s"%[current,nap.roll,side,p]

# Bilinear sampling at the displaced point, matching the duvet shader.
func check_duvet(p: Vector3, r: float, i: int) -> void:
	var uv: Vector2 = Vector2(p.x,p.z)/Rest.Drape.STEP+Vector2.ONE*Rest.Drape.MID
	var cell: Vector2i = Vector2i(uv.floor())
	var shell: float = .0
	for dx: int in 2:
		for dy: int in 2:
			var w: float = (1.-absf(uv.x-cell.x-dx))*(1.-absf(uv.y-cell.y-dy))
			shell += w*nap.layer.field.get_pixel(cell.x+dx,cell.y+dy).a
	measure("duvet",(Rest.Drape.TOP+shell-p.y-r)*1000.,i,p)

func check_pose() -> void:
	var spine: Vector3 = nap.point(3)
	var pelvis: Vector3 = nap.point(0)
	var face: Transform3D = before[5]
	var cheek: Vector3 = face*Vector3(.0,.028,-.011)
	var crown: Vector3 = face*Vector3(.0,.104,-.012)
	check_duvet(pelvis,.135,-1)
	check_duvet(spine,.15,-1)
	for i: int in 2:
		var s: float = -1. if i==0 else 1.
		var k: int = 12+i*7
		var palm: Transform3D = before[k]
		var elbow: Vector3 = nap.point(k-1)
		check_duvet(elbow,.06,i)
		check_duvet(nap.point(k-2),.079,i)
		check_duvet(nap.point(k-6),.10,i)
		check_duvet(nap.point(k-5),.063,i)
		check_duvet(nap.point(k-4),.05,i)
		check_duvet(nap.point(k-3),.04,i)
		var samples: PackedVector3Array = PackedVector3Array([palm.origin,palm*Vector3(.049*s,.0,.0),elbow.lerp(palm.origin,.50)])
		var radii: PackedFloat32Array = PackedFloat32Array([.028,.025,.042])
		for d: int in 5:
			for j: int in [0,2]:
				var bone: int = room.wardrobe.actor.fingers.bones[15*i+3*d+j]
				var x: Transform3D = nap.frame*nap.rig.get_bone_global_pose(bone)
				samples.append(x*Vector3(.016*s if j==2 else 0.,0.,0.))
				radii.append(.008 if j==2 else .011)
		tips[i] = samples
		for j: int in samples.size():
			var p: Vector3 = samples[j]
			var r: float = radii[j]
			var line: Vector3 = Geometry3D.get_closest_point_to_segment(p,pelvis,spine)
			measure("torso",(p.distance_to(line)-.137-r)*1000.,i,p)
			check_duvet(p,r,i)
			measure("wall",(.963+p.z-r)*1000.,i,p)
			measure("face",(p.distance_to(Geometry3D.get_closest_point_to_segment(p,cheek,crown))-.106-r)*1000.,i,p)
			if absf(p.x)<.69:
				measure("bed",(p.y-r-.531)*1000.,i,p)
			if absf(p.x+.04)<.42 and p.z<-.49+.073*p.x:
				var q: Vector2 = (Vector2(p.x,p.z)+Vector2(.04,.711))/Vector2(.426,.23)
				q.y -= .139*q.x
				var loft: float = pow(maxf(0.,(1.-q.x*q.x)*(1.-q.y*q.y)),.366)
				var contact: float = .607-.036*q.y+.155*loft
				measure("pillow",(p.y-contact-r)*1000.,i,p)
			for m: int in [6,13]:
				var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(p,nap.point(m),nap.point(m+1))
				var along: float = nap.point(m).distance_to(nearest)/.394
				measure("legs",(p.distance_to(nearest)-lerpf(.104,.058,along)-r)*1000.,i,p)
		var forearm: Basis = before[k-1].basis.orthonormalized()
		var relative: Basis = forearm.transposed()*palm.basis.orthonormalized()
		if last_palm.size()<2:
			last_palm.append(relative)
		var diff: float = last_palm[i].get_rotation_quaternion().angle_to(relative.get_rotation_quaternion())
		measure("wrist",-rad_to_deg(relative.get_rotation_quaternion().angle_to(Quaternion.IDENTITY)),i,palm.origin)
		measure("step",-rad_to_deg(diff),i,palm.origin)
		last_palm[i] = relative
		measure("elbow-torso",(elbow.distance_to(Geometry3D.get_closest_point_to_segment(elbow,pelvis,spine))-.182)*1000.,i,elbow)
	for p: Vector3 in tips[0]:
		for q: Vector3 in tips[1]:
			measure("other",1000.*(p.distance_to(q)-.027),0,p)

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	room.wardrobe.wear("CatTee" if "--short-sleeves" in OS.get_cmdline_user_args() else "Original")
	room.command("bed")
	room.adjust("cover",.0)
	action = room.wardrobe.lounge
	nap = action.sleep
	room.command("sleep")
	for i: int in 1200:
		tick()
		if nap.clock>=Rest.END:
			break
	verify(nap.clock>=Rest.END,"Did not reach bed rest")
	for style: String in ["back","left","curl","front","right","front","left","stretch","right","left"]:
		current = style
		room.command("rest_"+style)
		var n: int = 0
		while n<380:
			tick()
			check_pose()
			n += 1
			if n>110 and absf(nap.rolling)<.002:
				break
		verify(n<380,"Roll did not settle in "+current)
		if style in ["left","right","curl"]:
			check_rest()
	for bend: float in [0.,.25,.75,1.]:
		room.adjust("knees",bend)
		for n: int in 120:
			tick()
			check_pose()
		check_rest()
	# Change direction while the lower arm is moving past the pillow,
	# then interrupt a roll onto the other side before it settles.
	var sequence: Array[String] = ["front","right","front","curl","stretch","right","back"]
	var durations: Array[int] = [47,134,54,124,33,78,160]
	for n: int in sequence.size():
		current = sequence[n]
		room.command("rest_"+current)
		for frame: int in durations[n]:
			tick()
			check_pose()
	report("sleep changes")
	for key: String in deepest:
		print("Limit ",key," ",snappedf(deepest[key],.01)," ",where[key])
		var margin: float = {"wrist":-38.,"step":-6.}.get(key,0.)
		verify(deepest[key]>=margin,key+" limit exceeded "+where[key])
	print("SLEEP ROLL passed ",not failed)
	quit(int(failed))

func check_rest() -> void:
	var distance: Vector2 = rest_gaps_mm()
	print("Gaps mm (socks, hand) ",current," ",nap.knees," ",distance.snapped(Vector2.ONE*.1))
	verify(distance.x>=-3. and distance.x<8.,"Socks separated or crossed in "+current+" at "+str(nap.knees))
	verify(distance.y>=-4. and distance.y<8.,"Upper hand missed sleeve in "+current+" at "+str(nap.knees))
	# Unloaded cloth returns to the topper on both sides. The shoulder
	# should support the lining without leaving a second layer of air.
	var mid: int = Rest.Drape.MID
	for sign_x: int in [-1,1]:
		for z: int in range(-2,12):
			var gap_y: float = nap.layer.field.get_pixel(mid+sign_x*12,mid+z).r
			verify(gap_y<.004,"Duvet still raised above unused mattress")
	var shoulder_at: Vector3 = nap.point(17 if nap.roll>0. else 10)
	var ix: int = mid+roundi(shoulder_at.x/Rest.Drape.STEP)
	var iz: int = mid+roundi(shoulder_at.z/Rest.Drape.STEP)
	var contact: float = nap.layer.field.get_pixel(ix,iz).r+Rest.Drape.TOP
	verify(contact-shoulder_at.y<.101,"Duvet tenting over the shoulder")
