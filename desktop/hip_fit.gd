extends RefCounted
## One bind-space profile for Free3 and the sewn panels of every outfit.
const DEPTH: float = .025
const LOW: float = .918
const NATURAL: float = 1.015
const HIGH: float = 1.124
const CENTRE_Z: float = -.014
const TOP_EASE: float = .76
const WIDTH_REDUCTION: float = .128
const DEPTH_REDUCTION: float = .104

static func waist(y: float) -> float:
	# The two cubic arcs meet with horizontal tangents. The hip and rib
	# anchors stay fixed, including the elastic bindings at either end.
	return smoothstep(LOW,NATURAL,y)*(1.-smoothstep(NATURAL,HIGH,y))

static func offset(p: Vector3, loose: bool) -> float:
	var rise: float = smoothstep(.710,.859,p.y)*(1.-smoothstep(.863,.994,p.y))
	var lateral: float = 1.-smoothstep(.057,.157,absf(p.x))
	var outer: float = smoothstep(.002,.071,p.z)
	# A loose layer only needs ease near the body. Leave flared hems alone.
	var ease: float = .42*(1.-smoothstep(.104,.166,p.z)) if loose else 1.
	return DEPTH*rise*lateral*outer*ease

static func apply(surface: Array, loose: bool = false, fit: float = 1.) -> void:
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = surface[Mesh.ARRAY_TANGENT] if surface[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	const DX: Vector3 = Vector3.RIGHT*.0005
	const DY: Vector3 = Vector3.UP*.0005
	const DZ: Vector3 = Vector3.BACK*.0005
	for j: int in vertices.size():
		var p: Vector3 = vertices[j]
		if p.y<=.710 or p.y>=HIGH:
			continue
		var hip: bool = p.y<.994 and p.z>.002 and absf(p.x)<.157
		var taper: float = fit*waist(p.y)
		if not hip and taper==0.:
			continue
		var slope: Vector3 = Vector3.ZERO
		var delta: float = 0.
		if hip:
			delta = offset(p,loose)
			slope = Vector3(
				offset(p+DX,loose)-offset(p-DX,loose),
				offset(p+DY,loose)-offset(p-DY,loose),
				offset(p+DZ,loose)-offset(p-DZ,loose))*1000.
		var sx: float = 1.-WIDTH_REDUCTION*taper
		var sz: float = 1.-DEPTH_REDUCTION*taper
		vertices[j] = Vector3(p.x*sx,p.y,p.z-DEPTH_REDUCTION*taper*(p.z-CENTRE_Z)+delta)
		# Deform the tangent frame by the same profile as the sewn surface.
		var rate: float = fit*(waist(p.y+.0005)-waist(p.y-.0005))*1000.
		var dx: float = -WIDTH_REDUCTION*p.x*rate
		var dz: float = -DEPTH_REDUCTION*(p.z-CENTRE_Z)*rate+slope.y
		var n: Vector3 = normals[j]
		n.z /= sz+slope.z
		n.x = (n.x-slope.x*n.z)/sx
		n.y -= dx*n.x+dz*n.z
		normals[j] = n.normalized()
		if not tangents.is_empty():
			var i: int = j*4
			var t: Vector3 = Vector3(tangents[i],tangents[i+1],tangents[i+2])
			t.z = t.x*slope.x+t.y*dz+t.z*(sz+slope.z)
			t.x = sx*t.x+dx*t.y
			t = t.normalized()
			tangents[i] = t.x
			tangents[i+1] = t.y
			tangents[i+2] = t.z
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	if not tangents.is_empty():
		surface[Mesh.ARRAY_TANGENT] = tangents
