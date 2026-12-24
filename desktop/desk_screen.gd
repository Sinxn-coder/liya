extends Node2D
## A local desktop painted on the monitor. The scratch note lives only in this scene.

const SUNSET: Texture2D = preload("res://surfaces/cat_sunset.png")
const SPRING: Texture2D = preload("res://surfaces/spring_view.png")
const SIZE: Vector2 = Vector2(1680.,720.)
const NOTES: Rect2 = Rect2(577.,611.,222.,77.)
const ART: Rect2 = Rect2(814.,611.,289.,77.)
const INK: Color = Color("49304d")
const PAPER: Color = Color("fff5f3ed")
const WEEK: Array[String] = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
const MONTH: Array[String] = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
var note: String = ""
var writing: bool = false
var spring: bool = false
var clock: String
var date: String
var pointer: Vector2 = Vector2(1015.,446.)
var pulse: float = 0.
var example: bool = false
var sample_text: String = ""

func point(uv: Vector2) -> void:
	var pixel: Vector2 = uv*SIZE
	if not Rect2(Vector2.ZERO,SIZE).has_point(pixel) or pointer.distance_squared_to(pixel)<.16:
		return
	pointer = pixel
	refresh()

func tick(dt: float) -> void:
	if pulse>0.:
		pulse = maxf(0.,pulse-dt*4.1)
		refresh()

func refresh() -> void:
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func update_clock() -> void:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%02d:%02d"%[now.hour,now.minute]
	var today: String = "%s   ·   %s %d"%[WEEK[now.weekday],MONTH[now.month-1],now.day]
	if stamp!=clock or date!=today:
		clock = stamp
		date = today
		refresh()

func click(uv: Vector2) -> void:
	point(uv)
	pulse = 1.
	if NOTES.has_point(uv*SIZE):
		writing = not writing
	elif ART.has_point(uv*SIZE):
		spring = not spring
	else:
		writing = false
	refresh()

func edit(text: String) -> void:
	writing = true
	if text=="\b":
		note = note.left(-1)
	elif note.length()<200:
		note += text
	refresh()

func pill(bounds: Rect2, radius: int, color: Color) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = color
	bg.set_corner_radius_all(radius)
	bg.shadow_size = 14
	bg.shadow_offset = Vector2(0.,6.)
	bg.shadow_color = Color("2e123234")
	draw_style_box(bg,bounds)

func caption(pos: Vector2, text: String, size: int, color: Color = INK) -> void:
	draw_string(ThemeDB.fallback_font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1.,size,color)

func draw_note() -> void:
	pill(Rect2(78.,78.,838.,459.),36,PAPER)
	caption(Vector2(128.,153.),"Notes",45)
	caption(Vector2(599.,144.),"This session only",28,Color("805774"))
	draw_line(Vector2(128.,179.),Vector2(867.,179.),Color("e0b6c7"),3.)
	var lines: Array[String] = [""]
	var content: String = sample_text if example else note
	for letter: String in content:
		if letter=="\n":
			lines.append("")
		elif ThemeDB.fallback_font.get_string_size(lines[-1]+letter,HORIZONTAL_ALIGNMENT_LEFT,-1.,41).x>715.:
			lines.append(letter)
		else:
			lines[-1] += letter
	if content.is_empty():
		caption(Vector2(128.,249.),"Type a note…",41,Color("966480"))
	else:
		lines[-1] += "│"
		for i: int in mini(5,lines.size()):
			caption(Vector2(128.,249.+56.*i),lines[maxi(0,lines.size()-5)+i],41)

func paw(at: Vector2, radius: float, shade: Color) -> void:
	draw_circle(at,radius,shade,true,-1.,true)
	for i: int in [-1,0,1]:
		draw_circle(at+Vector2(i*1.22,-1.8+.48*absf(i))*radius,.52*radius,shade,true,-1.,true)

func clock_card() -> void:
	var at: Vector2 = Vector2(1124.,455.) if writing else Vector2(79.,92.)
	var frame: Color = Color("fff4ed")
	var blush: Color = Color("ffb0ca")
	# Rounded ears and a little calico face, clear of the time digits.
	for x: float in [52.,149.]:
		var ear: Vector2 = at+Vector2(x,1.)
		draw_circle(ear,38.,frame,true,-1.,true)
		draw_circle(ear,25.,blush,true,-1.,true)
	pill(Rect2(at,Vector2(510.,209.)),52,frame)
	pill(Rect2(at+Vector2(11.,11.),Vector2(488.,187.)),43,Color("ffe0e9"))
	for x: float in [64.,137.]:
		draw_circle(at+Vector2(x,66.),9.,INK,true,-1.,true)
		draw_circle(at+Vector2(x-2.,63.),3.,frame,true,-1.,true)
		draw_circle(at+Vector2(x,91.),12.,blush,true,-1.,true)
	for x: float in [92.,109.]:
		draw_arc(at+Vector2(x,82.),9.,.0,PI,14,INK,4.,true)
	draw_circle(at+Vector2(100.,78.),5.,Color("a65672"),true,-1.,true)
	caption(at+Vector2(188.,112.),clock,100,Color("64415e"))
	pill(Rect2(at+Vector2(38.,135.),Vector2(434.,51.)),26,frame)
	paw(at+Vector2(82.,165.),10.,Color("db628e"))
	caption(at+Vector2(116.,173.),date,33,Color("834568"))

func cursor() -> void:
	var hot: bool = NOTES.has_point(pointer) or ART.has_point(pointer)
	var rose: Color = Color("ed639d") if hot else Color("ff9ec4")
	if pulse>0.:
		draw_arc(pointer,10.+44.*(1.-pulse),0.,TAU,48,Color(1.,.91,.67,pulse),5.,true)
	var shape: PackedVector2Array = PackedVector2Array([Vector2.ZERO,Vector2(6.,53.),Vector2(21.,39.),
		Vector2(33.,59.),Vector2(44.,53.),Vector2(32.,33.),Vector2(51.,29.),Vector2.ZERO])
	for i: int in shape.size():
		shape[i] = pointer+shape[i]*(1.-.16*pulse)
	draw_polyline(shape,INK,11.,true)
	draw_colored_polygon(shape,rose)
	draw_polyline(shape,Color.WHITE,5.,true)
	paw(pointer+Vector2(21.,26.)*(1.-.16*pulse),4.7,Color.WHITE)

func _draw() -> void:
	var art: Texture2D = SPRING if spring else SUNSET
	var area: Vector2 = SIZE*minf(art.get_width()/SIZE.x,art.get_height()/SIZE.y)
	draw_texture_rect_region(art,Rect2(Vector2.ZERO,SIZE),Rect2((art.get_size()-area)*.5,area))
	if writing:
		draw_note()
	clock_card()
	pill(NOTES,39,Color("ffc6dd") if writing or NOTES.has_point(pointer) else PAPER)
	pill(ART,39,Color("e8d7ff") if ART.has_point(pointer) else PAPER)
	paw(Vector2(625.,658.),12.,Color("b54f84"))
	caption(Vector2(659.,663.),"Home" if writing else "Notes",35)
	draw_circle(Vector2(862.,650.),14.,Color("a784dd"),true,-1.,true)
	caption(Vector2(895.,663.),"Wallpaper",35)
	cursor()
