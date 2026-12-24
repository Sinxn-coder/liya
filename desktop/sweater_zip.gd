extends Node3D
## Runtime-only copy of the original centre seam. The painted knit,
## weights and stitching stay on their own half as the teeth separate.
const LOW: float = .843
const HIGH: float = 1.281
const START: float = 8.43
const STOP: float = 9.69
var amount: float
var point: Vector3
var anchor: Vector3
var pull: Vector3
var slider: Node3D
var tab: MeshInstance3D
var seam_count: int = 0
var samples: PackedVector3Array = PackedVector3Array()
var indices: PackedInt32Array = PackedInt32Array()
var bones: PackedInt32Array = PackedInt32Array()
var weights: PackedFloat32Array = PackedFloat32Array()
var skin: Skin

func _ready() -> void:
	slider = Node3D.new()
	add_child(slider)
	slider.hide()
	var finish: StandardMaterial3D = StandardMaterial3D.new()
	finish.albedo_color = Color("efbb97")
	finish.metallic = .72
	finish.roughness = .28
	finish.emission_enabled = true
	finish.emission = Color("8f5442")
	var clasp: MeshInstance3D = MeshInstance3D.new()
	var cap: SphereMesh = SphereMesh.new()
	cap.radius = .0072
	cap.height = .018
	cap.radial_segments = 18
	cap.rings = 8
	clasp.mesh = cap
	clasp.material_override = finish
	slider.add_child(clasp)
	tab = MeshInstance3D.new()
	var loop: TorusMesh = TorusMesh.new()
	loop.outer_radius = .008
	loop.inner_radius = .0044
	loop.rings = 24
	loop.ring_segments = 8
	tab.mesh = loop
	tab.scale.z = 1.69
	tab.rotation.x = PI*.5
	tab.position = Vector3(0.,-.013,-.006)
	tab.material_override = finish
	slider.add_child(tab)

func separate(data: Array, binds: Skin) -> void:
	skin = binds
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var duplicates: Dictionary[int,int] = {}
	# Only the centre of the front panel is shared. Copy this row once
	# and re-index the positive half, including both collar and hem.
	for j: int in v.size():
		if v[j].z<-.010 and absf(v[j].x)<.0011:
			duplicates[j] = v.size()+duplicates.size()
	for i: int in range(0,triangles.size(),3):
		var centre: float = v[triangles[i]].x+v[triangles[i+1]].x+v[triangles[i+2]].x
		if centre>0.:
			for k: int in range(i,i+3):
				if duplicates.has(triangles[k]):
					triangles[k] = duplicates[triangles[k]]
	var vertex_count: int = v.size()
	for attribute: int in Mesh.ARRAY_INDEX:
		if data[attribute]==null:
			continue
		var stride: int = data[attribute].size()/vertex_count
		var first: int = data[attribute].size()
		data[attribute].resize(first+duplicates.size()*stride)
		for j: int in duplicates:
			for k: int in stride:
				data[attribute][duplicates[j]*stride+k] = data[attribute][j*stride+k]
	var flat: PackedFloat32Array = data[Mesh.ARRAY_CUSTOM0]
	for j: int in duplicates:
		flat[j*4] = -.00002
		flat[duplicates[j]*4] = .00002
	data[Mesh.ARRAY_CUSTOM0] = flat
	data[Mesh.ARRAY_INDEX] = triangles
	seam_count = duplicates.size()
	bones = data[Mesh.ARRAY_BONES]
	weights = data[Mesh.ARRAY_WEIGHTS]
	samples.clear()
	indices.clear()
	for n: int in 32:
		var y: float = lerpf(LOW,HIGH,n/31.)
		var best: float = INF
		var id: int = 0
		for j: int in duplicates:
			var score: float = absf(y-v[j].y)+.12*v[j].z
			if score<best:
				best = score
				id = j
		indices.append(id)
		samples.append(Vector3(0.,y,v[id].z))

func skinned(index: int, rig: Skeleton3D) -> Vector3:
	var p: Vector3 = Vector3.ZERO
	for k: int in 4:
		var i: int = 4*indices[index]+k
		if weights[i]<.00001:
			continue
		var bind: int = bones[i]
		var bone: int = skin.get_bind_bone(bind)
		if bone<0:
			bone = rig.find_bone(skin.get_bind_name(bind))
		p += (rig.get_bone_global_pose(bone)*skin.get_bind_pose(bind)*samples[index])*weights[i]
	return to_local(rig.to_global(p))

func move(t: float, rig: Skeleton3D) -> void:
	amount = smoothstep(START,STOP,t)
	var u: float = amount*(samples.size()-1)
	var i: int = mini(floori(u),samples.size()-2)
	point = skinned(i,rig).lerp(skinned(i+1,rig),u-i)
	point.z -= .013
	anchor = skinned(1,rig)+Vector3(-.047,.016,-.008)
	slider.visible = t>7.50
	# Once disengaged the stop travels with the right tape. Match the
	# widening front and the hem drop in tee_pull.gdshaderinc.
	var open: float = 1.-smoothstep(7.94,START,t)
	var loose: float = 1.-smoothstep(7.29,8.27,t)
	point += Vector3(lerpf(.045,.192,loose)*open,-.147*loose,-.016*open)
	slider.position = point
	slider.rotation.x = -.13-.32*sin(PI*amount)
	slider.rotation.z = .11*sin(TAU*amount)+.26*open
	slider.scale = Vector3.ONE*maxf(.001,smoothstep(7.50,7.94,t))
	pull = slider.transform*(tab.position+Vector3(.0065,0.,-.002))

func hand(side: int, time: float, start: Vector3) -> Vector3:
	var s: float = -1. if side==0 else 1.
	# Feed one cuff at a time. Removal follows this path in reverse.
	var ease: float = time-.51*(1-side)
	var p: Vector3 = start.lerp(Vector3(.244*s,1.038,-.286),smoothstep(5.36,5.98,time))
	p = p.lerp(Vector3(.342*s,.958,-.161),smoothstep(5.96,6.48,ease))
	# The freed hand meets the occupied hand in front, keeping a grip on
	# the loose panel until the weight has transferred to the second cuff.
	var meet: float = smoothstep(5.31,5.82,time)*(1.-smoothstep(5.94,6.57,time))
	var seam: Vector3 = Vector3(.058,1.083,-.289) if side==0 else Vector3(.265,1.056,-.243)
	p = p.lerp(seam,meet)
	p = p.lerp(Vector3(.38*s,.961,.046),smoothstep(6.39,6.92,ease))
	p = p.lerp(Vector3(.276*s,1.066,-.131),smoothstep(6.96,7.44,ease))
	p = p.lerp(Vector3(.168*s,1.081,-.181),smoothstep(7.71,8.03,time))
	var grasp: Vector3 = anchor if side==0 else pull
	p = p.lerp(grasp,smoothstep(7.98,8.41,time))
	var release: Vector3 = Vector3(.233*s,1.068,-.215)
	return p.lerp(release,smoothstep(9.70,10.37,time))
