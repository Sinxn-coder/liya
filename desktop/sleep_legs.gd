extends RefCounted
## Contact between two tapered calves and the sides of the socked feet.
## All calculations are in the mattress frame, in metres.
const CALF: Array[Vector2] = [
	Vector2(0.,.044),Vector2(.20,.039),Vector2(.37,.037),Vector2(.55,.031),
	Vector2(.73,.026),Vector2(.91,.022),Vector2(1.,.021)]
const FOOT: Array[Vector4] = [
	Vector4(.0,-.056,.008,.024),Vector4(.0,-.055,-.037,.026),
	Vector4(.0,-.067,-.081,.029),Vector4(.0,-.068,-.126,.024)]
var lower: PackedVector3Array = PackedVector3Array()
var padding: PackedFloat32Array = PackedFloat32Array()
var offset: float = 0.

func reset() -> void:
	lower.clear()
	padding.clear()
	offset = .0

func sample(knee: Vector3, ankle: Vector3, foot: Basis, scale: float) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for item: Vector2 in CALF:
		points.append(knee.lerp(ankle,item.x))
	for q: Vector4 in FOOT:
		points.append(ankle+foot*Vector3(q.x,q.y,q.z)*scale)
	return points

func pad(k: int) -> float:
	return CALF[k].y if k<CALF.size() else FOOT[k-CALF.size()].w

func plant(knee: Vector3, ankle: Vector3, foot: Basis, scale: float) -> void:
	lower = sample(knee,ankle,foot,scale)
	padding.clear()
	for i: int in lower.size():
		padding.append(pad(i))

func above(p: Vector3, r: float, i: int) -> float:
	# The other leg only supports a sample while their footprints overlap.
	# Round off the edge of the contact to avoid a snap during a scissor.
	var distance: float = maxf(0.,.533+r-p.y)
	for j: int in lower.size()-1:
		if j==CALF.size()-1:
			continue
		var a: Vector3 = lower[j]
		var span: Vector3 = lower[j+1]-a
		var line: Vector2 = Vector2(span.x,span.z)
		var d: Vector2 = Vector2(p.x-a.x,p.z-a.z)
		var u: float = clampf(d.dot(line)/maxf(.00001,line.length_squared()),0.,1.)
		var radius: float = r+lerpf(padding[j],padding[j+1],u)
		var side: float = (d-line*u).length()
		if side>=radius:
			continue
		var support: float = sqrt(maxf(0.,radius*radius-side*side))
		var fade: float = 1.-smoothstep(radius*.87,radius,side)
		var delta: float = (a.y+span.y*u+support-p.y)*fade
		# Ankle motion has little authority over the kneecap.
		var influence: float = 1. if i>=CALF.size() else CALF[i].x
		distance = maxf(distance,delta/maxf(.30,influence))
	return distance

func clearance(knee: Vector3, ankle: Vector3, foot: Basis, scale: float) -> float:
	var samples: PackedVector3Array = sample(knee,ankle,foot,scale)
	var raise: float = 0.
	for i: int in range(2,samples.size()):
		raise = maxf(raise,above(samples[i],pad(i),i))
	return minf(.119,raise)
