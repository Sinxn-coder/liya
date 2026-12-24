extends RefCounted
## Sew a pair of full-length panels onto the exact two leg openings of
## the reviewed local garment. All positions and weights are in bind space.
const ROWS: int = 62
const DIVISIONS: int = 3
const HEMS: Array[float] = [.144,.118,.132]

static func binding(skin: Skin, rig: Skeleton3D, name: StringName) -> int:
	var bone: int = rig.find_bone(name)
	for k: int in skin.get_bind_count():
		if skin.get_bind_name(k)==name or (bone>=0 and skin.get_bind_bone(k)==bone):
			return k
	return -1

static func opening(data: Array, sign_x: float) -> PackedInt32Array:
	# Weld split UV vertices only when counting edges. Following the actual
	# boundary preserves the little notch at the back of each side seam.
	var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var weld: Dictionary[Vector3,int] = {}
	var uses: Dictionary[Vector2i,int] = {}
	for k: int in range(0,faces.size(),3):
		for n: int in 3:
			var i: int = faces[k+n]
			var j: int = faces[k+(n+1)%3]
			if maxf(pts[i].y,pts[j].y)>.803 or minf(sign_x*pts[i].x,sign_x*pts[j].x)<=0.:
				continue
			i = weld.get_or_add(pts[i].snappedf(.00001),i)
			j = weld.get_or_add(pts[j].snappedf(.00001),j)
			var edge: Vector2i = Vector2i(mini(i,j),maxi(i,j))
			uses[edge] = uses.get(edge,0)+1
	var links: Dictionary[int,PackedInt32Array] = {}
	var start: int = -1
	for edge: Vector2i in uses:
		if uses[edge]!=1:
			continue
		for v: int in [edge.x,edge.y]:
			var near: PackedInt32Array = links.get(v,PackedInt32Array())
			near.append(edge.y if v==edge.x else edge.x)
			links[v] = near
			if start<0 or pts[v].z>pts[start].z:
				start = v
	var rim: PackedInt32Array = PackedInt32Array()
	if start<0:
		return rim
	var cur: int = start
	var prev: int = -1
	for n: int in links.size():
		rim.append(cur)
		var neighbors: PackedInt32Array = links[cur]
		if neighbors.size()!=2:
			return PackedInt32Array()
		var second: bool = neighbors[0]==prev
		if n==0:
			second = pts[neighbors[1]].x*sign_x<pts[neighbors[0]].x*sign_x
		prev = cur
		cur = neighbors[int(second)]
		if cur==start:
			break
	return rim

static func point(style: int, side: float, root: Vector3, a: float, t: float) -> Vector3:
	var y: float = lerpf(root.y,HEMS[style],t)
	var knee: float = exp(-pow((y-.504)/.068,2.))
	var below: float = 1.-smoothstep(.16,.55,y)
	var shin: float = 1.-smoothstep(.30,.52,y)
	var z: float = .003+.013*(1.-smoothstep(.48,.64,y))+.024*shin
	var width: float = .069+.014*smoothstep(.54,.765,y)
	var depth: float = .074+.018*smoothstep(.54,.765,y)
	var bottom: float = y-HEMS[style]
	var pleat: float = sin(7.*a+9.*y)+.42*cos(12.*a-6.*y)
	var crease: float = sin(122.*y+2.2*sin(a)+side)*knee
	var fold: float = .0021*pleat+.0023*crease
	if style==0:
		# Gather the fleece into a ribbed ankle band.
		var band: float = smoothstep(.039,.061,bottom)
		var puff: float = exp(-pow((bottom-.082)/.042,2.))
		width = lerpf(.041,width-.011*below+.009*puff,band)
		depth = lerpf(.046,depth-.008*below+.011*puff,band)
		fold = lerpf(.0006*cos(26.*a),fold+.0035*puff*sin(135.*y+2.*sin(a)),band)
	elif style==1:
		# Gentle boot cut with a turned hem.
		var turn: float = .004*(1.-smoothstep(.029,.036,bottom))
		width += .006*below+turn
		depth += .009*below+turn
		fold += .0025*below*sin(5.*a+3.*y)
	else:
		# Soft, straight pajama legs with two raised piping seams.
		var piping: float = .0025*exp(-pow((bottom-.031)/.006,2.))
		width += piping-.005*below
		depth += piping
		fold += .002*below*sin(6.*a+2.*sin(8.*y))
	var x: float = .081-.003*shin
	var p: Vector3 = Vector3(side*(x+(width+fold)*sin(a)),y,z-(depth+fold)*cos(a))
	return Vector3(root.x,y,root.z).lerp(p,smoothstep(0.,.135,t))

static func make(source: Array, skin: Skin, rig: Skeleton3D, style: int) -> ArrayMesh:
	var pts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var surface_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	var coords: PackedVector2Array = PackedVector2Array()
	var pattern: PackedVector2Array = PackedVector2Array()
	var rest: PackedFloat32Array = PackedFloat32Array()
	var faces: PackedInt32Array = PackedInt32Array()
	for side: float in [-1.,1.]:
		var rim: PackedInt32Array = opening(source,side)
		var prefix: String = "J_Bip_L_" if side<0. else "J_Bip_R_"
		var thigh: int = binding(skin,rig,prefix+"UpperLeg")
		var shin: int = binding(skin,rig,prefix+"LowerLeg")
		if rim.size()<8 or thigh<0 or shin<0:
			push_error("Cannot fit pants to "+prefix+" opening or leg joints")
			return null
		var columns: int = rim.size()*DIVISIONS
		var stride: int = columns+1
		for row: int in ROWS+1:
			var t: float = float(row)/ROWS
			for col: int in stride:
				var k: int = floori(float(col)/DIVISIONS)
				var i: int = rim[k%rim.size()]
				var j: int = rim[(k+1)%rim.size()]
				var blend: float = float(col%DIVISIONS)/DIVISIONS
				var root: Vector3 = pts[i].lerp(pts[j],blend)
				var a: float = TAU*col/columns-PI
				var p: Vector3 = point(style,side,root,a,t)
				vertices.append(p)
				var tangent: Vector3 = point(style,side,root,a+.003,t)-point(style,side,root,a-.003,t)
				var down: Vector3 = point(style,side,root,a,t+.001)-point(style,side,root,a,t-.001)
				var normal: Vector3 = tangent.cross(down).normalized()*side
				# Continue the actual lighting normals across the join. At
				# the first few rows the angular tangent is nearly zero.
				if t<.16:
					var outward: Vector3 = Vector3((p.x-.082*side)*1.14,0.,p.z-.003).normalized()
					var rim_normal: Vector3 = surface_normals[i].lerp(surface_normals[j],blend)
					var transition: Vector3 = rim_normal.lerp(outward,smoothstep(.0,.10,t)).normalized()
					normal = transition.lerp(normal,smoothstep(.08,.16,t)).normalized()
				normals.append(normal)
				# The negative second coordinate distinguishes these panels
				# from both the original texture and the folded shelf mesh.
				coords.append(Vector2(a,-1.-t))
				pattern.append(Vector2(p.x,p.y))
				# Match the waistband's left/right channel. Values 2..4
				# belong exclusively to the three layers of a folded pair.
				var right: float = lerpf(smoothstep(-.028,.028,p.x),float(side>0.),smoothstep(0.,.09,t))
				rest.append_array(PackedFloat32Array([p.x,p.y,p.z,right]))
				if row==0:
					# Duplicate boundary vertices at the subdivisions. The
					# first row fans out from the exact skinned edge.
					var seam: int = i if blend<.5 else j
					vertices[-1] = pts[seam]
					normals[-1] = surface_normals[seam]
					pattern[-1] = Vector2(pts[seam].x,pts[seam].y)
					for m: int in 4:
						rest[rest.size()-4+m] = source[Mesh.ARRAY_CUSTOM0][4*seam+m]
						bones.append(ids[4*seam+m])
						weights.append(ws[4*seam+m])
				elif t<.12:
					# Fade the pelvis influence into the thigh over several
					# centimetres instead of hinging at the first row.
					var influence: Dictionary[int,float] = {thigh: 0.}
					var fade: float = smoothstep(0.,.12,t)
					for m: int in 4:
						for v: int in [i,j]:
							var id: int = ids[4*v+m]
							var w: float = ws[4*v+m]*(blend if v==j else 1.-blend)*(1.-fade)
							if w>0.:
								influence[id] = influence.get(id,0.)+w
					influence[thigh] += fade
					var joints: Array[int] = influence.keys()
					joints.sort_custom(func(a_id: int, b_id: int) -> bool: return influence[a_id]>influence[b_id])
					var total: float = 0.
					for m: int in mini(4,joints.size()):
						total += influence[joints[m]]
					for m: int in 4:
						bones.append(joints[m] if m<joints.size() else 0)
						weights.append(influence[joints[m]]/total if m<joints.size() else 0.)
				else:
					var upper: float = smoothstep(.456,.566,p.y)
					bones.append_array(PackedInt32Array([thigh,shin,0,0]))
					weights.append_array(PackedFloat32Array([upper,1.-upper,0.,0.]))
				if row>0 and col>0:
					var v: int = vertices.size()-1
					var b: int = v-stride
					if row>1 or vertices[b]!=vertices[b-1]:
						faces.append_array(PackedInt32Array([b-1,v-1,b] if side>0. else [b-1,b,v-1]))
					faces.append_array(PackedInt32Array([b,v-1,v] if side>0. else [b,v,v-1]))
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_CUSTOM0] = rest
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_TEX_UV2] = pattern
	data[Mesh.ARRAY_INDEX] = faces
	var result: ArrayMesh = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return result
