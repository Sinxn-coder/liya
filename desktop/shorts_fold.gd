extends RefCounted
## The cuffs turn under the elastic when the hands bring the two sides
## together. Sweep three rounded fabric rolls across the folded width.
const RINGS: int = 32
const ROWS: int = 36

static func profile(angle: float, power: float) -> Vector2:
	var arc: Vector2 = Vector2(cos(angle),sin(angle))
	return arc*pow(pow(absf(arc.x),power)+pow(absf(arc.y),power),-1./power)

static func surface() -> Array:
	var points: PackedVector3Array = PackedVector3Array()
	var coords: PackedVector2Array = PackedVector2Array()
	var packed: PackedFloat32Array = PackedFloat32Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for layer: int in 3:
		var y: float = .024*(layer-1)
		for i: int in ROWS+1:
			var across: Vector2 = profile(PI*(float(i)/ROWS-.5),7.)
			var x: float = across.y*(.099-.002*layer)
			var wave: float = .0015*sin(x*64.+layer)+.0012*cos(x*132.-layer)
			for j: int in RINGS:
				var arc: Vector2 = profile(TAU*j/RINGS,3.4)
				var rise: float = .013*arc.y*across.x
				var z: float = (.093-.003*layer)*arc.x*across.x
				var p: Vector3 = Vector3(x,y+rise,z)
				# Slightly higher in the middle. Compression and the seam
				# travel with the cloth when she lifts it off the shelf.
				var hem: float = smoothstep(.068,.076,z)*(1.-smoothstep(.078,.084,z))
				p.y += (wave+.0017*cos(z*40.+x*8.)+.0012*hem)*(.49+.26*layer)
				p.y = maxf(-.038,p.y)
				p.z += wave+.002*cos(x*35.+layer)-.002*layer
				p.x += .0016*sin(z*76.+.7*layer)
				points.append(p)
				coords.append(Vector2(x,.855-z+.006*layer))
				packed.append_array(PackedFloat32Array([p.x,p.y,p.z,2.+layer]))
				if i>0:
					var a: int = points.size()-1
					var b: int = a-j+(j+1)%RINGS
					indices.append_array(PackedInt32Array([a-RINGS,b-RINGS,a,a,b-RINGS,b]))
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_CUSTOM0] = packed
	data[Mesh.ARRAY_TEX_UV2] = coords
	data[Mesh.ARRAY_INDEX] = indices
	return data
