extends Node2D
## The pen and the visible ink share a single timed path in diary-page pixels.
## Glyph coordinates run downwards, with a baseline at 12. Separate paths lift the nib.
const LETTERS: Dictionary = {
	"D":[12,[1,1, 1,12],[0,2, 5,0, 10,2, 11,6, 8,10, 3,12, 0,12]],
	"T":[11,[0,2, 5,1, 11,1],[6,1, 5,9, 5,12]],
	"I":[7,[0,1, 7,1],[4,1, 3,12],[0,12, 6,12]],
	"L":[10,[1,10, 4,4, 4,0, 2,1, 2,7, 1,11, 0,12, 3,11, 7,12, 10,11]],
	"a":[9,[6,6, 4,5, 1,7, 0,11, 2,12, 5,9, 6,5, 6,11, 7,12, 9,10]],
	"d":[9,[6,6, 3,5, 0,8, 0,11, 2,12, 5,9, 7,0, 6,6, 6,11, 7,12, 9,10]],
	"e":[8,[0,9, 4,8, 6,6, 4,5, 1,7, 1,11, 4,12, 8,10]],
	"f":[7,[0,9, 4,4, 6,0, 4,0, 2,4, 2,14, 3,17, 5,15, 4,11, 2,9, 7,8]],
	"i":[5,[1,5, 1,10, 2,12, 5,10],[1,2, 1.3,1.5]],
	"m":[13,[0,6, 0,12, 1,8, 4,5, 5,6, 5,12, 6,8, 9,5, 10,6, 10,11, 11,12, 13,10]],
	"n":[9,[0,6, 0,12, 2,7, 5,5, 6,7, 6,11, 7,12, 9,10]],
	"o":[8,[5,6, 3,5, 1,7, 1,11, 3,12, 6,10, 6,6, 4,5, 5,7, 8,7]],
	"r":[7,[0,6, 0,12, 1,8, 4,5, 6,6]],
	"s":[7,[0,10, 4,5, 4,7, 6,10, 4,12, 1,12, 0,11]],
	"t":[6,[3,1, 2,8, 2,11, 3,12, 6,10],[0,6, 6,5]],
	"u":[9,[1,5, 0,10, 1,12, 4,10, 6,5, 6,11, 7,12, 9,10]],
	"w":[12,[1,5, 1,11, 3,12, 5,6, 6,11, 8,12, 11,7, 10,5, 9,6, 12,8]],
	"y":[9,[0,5, 1,11, 3,12, 6,8, 7,5, 6,13, 4,17, 1,17, 1,15, 9,10]],
	",":[4,[2,11, 2,13, 0,15]],
	".":[4,[1,11, 1.5,12]],
	"♡":[14,[6,4, 3,1, 0,3, 1,7, 6,12, 12,6, 12,2, 9,1, 6,4]]
}
var samples: Array[Vector2] = []
var times: Array[float] = []
var touching: Array[bool] = []
var strokes: Array[PackedVector2Array] = []
var index: int = 1
var point: Vector2
var lift: float
var duration: float = 0.
const INITIAL_LIFT: float = .024

func compose(line_height: float) -> void:
	var lines: Array[String] = ["Dear diary,", "Today I saw", "a tiny star.", "I named it", "after you.", "Liya ♡"]
	for row: int in lines.size():
		var x: float = 40. if row<5 else 154.
		var y: float = 58.+line_height*float([3,5,6,8,9,12][row])
		var size_px: float = 1.76 if row<5 else 2.12
		for letter: String in lines[row]:
			if letter==" ":
				x += 10.
				continue
			var glyph: Array = LETTERS[letter]
			for i: int in range(1,glyph.size()):
				var coords: Array = glyph[i]
				var anchors: PackedVector2Array = []
				for k: int in range(0,coords.size(),2):
					var v: Vector2 = Vector2(coords[k],coords[k+1])-Vector2(0,12)
					v.x -= v.y*.16
					anchors.append(Vector2(x,y+sin(x*.17)*.7)+v*size_px)
				add_stroke(anchors)
			x += (float(glyph[0])+.98)*size_px
	samples.append(samples[-1]+Vector2(104.,40.))
	times.append(times[-1]+.85)
	touching.append(false)
	duration = times[-1]
	reset()

func add_stroke(anchors: PackedVector2Array) -> void:
	if samples.is_empty():
		samples.append(anchors[0]+Vector2(19.,19.))
		times.append(0.)
		touching.append(false)
	var gap: float = samples[-1].distance_to(anchors[0])
	var pause: float = .82 if samples.size()==1 else clampf(.048+gap*.003,.06,.76)
	samples.append(anchors[0])
	times.append(times[-1]+pause)
	touching.append(false)
	for j: int in anchors.size()-1:
		var a: Vector2 = anchors[j]
		var b: Vector2 = anchors[j+1]
		var speed: float = (126.+sin(times[-1]*4.)*17.) if b.y>=a.y else 154.
		for k: int in range(1,5):
			var p: Vector2 = a.cubic_interpolate(b,anchors[maxi(0,j-1)],anchors[mini(j+2,anchors.size()-1)],k*.25)
			times.append(times[-1]+maxf(.004,samples[-1].distance_to(p)/speed))
			samples.append(p)
			touching.append(true)

func reset() -> void:
	index = 1
	strokes.clear()
	trace(0.)
	queue_redraw()

func trace(t: float) -> void:
	# Process every crossed sample so even a long frame preserves dots and loops.
	while index<times.size() and times[index]<=t:
		if touching[index]:
			strokes[-1].append(samples[index])
		elif index<times.size()-1:
			strokes.append(PackedVector2Array([samples[index]]))
		index += 1
	if index>=times.size():
		point = samples[-1]
		lift = .013
		return
	var a: Vector2 = samples[index-1]
	var b: Vector2 = samples[index]
	var u: float = inverse_lerp(times[index-1],times[index],t)
	if touching[index]:
		point = a.lerp(b,u)
		lift = 0.
	else:
		point = a.lerp(b,smoothstep(0.,1.,u))
		lift = minf(.015,.0016+.00008*a.distance_to(b))*sin(u*PI)
		if index==1:
			lift += INITIAL_LIFT*(1.-smoothstep(.0,1.,u))
		elif index==times.size()-1:
			lift += .013*smoothstep(0.,1.,u)
	queue_redraw()

func _draw() -> void:
	var ink: Color = Color("513663")
	for path: PackedVector2Array in strokes:
		if path.size()>1:
			draw_polyline(path,ink,1.86,true)
	if index<times.size() and touching[index]:
		draw_line(samples[index-1],point,ink,1.86,true)
