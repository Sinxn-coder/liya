extends Control
## One writable side of the diary. Ink uses half-pixel paper coordinates.
signal edited(number: int, data: Dictionary)
signal activated(number: int)
signal notice(message: String)
const SIZE: Vector2 = Vector2(416.,540.)
const INKS: Array[Color] = [Color("49324a"),Color("b53d68"),Color("6253af"),Color("237a78")]
const TYPE: int = 0
const PEN: int = 1
const ERASE: int = 2
const LIMIT: int = 16384
const ROSE: Color = Color("c46280")
const MONTHS: Array[String] = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
var number: int = 0
var style: int = TYPE
var pigment: int = 0
var text_color: int = 0
var date: String = ""
var entry: TextEdit = TextEdit.new()
var hand: SystemFont = SystemFont.new()
var ink: Array = []
var before: Array = []
var undo_stack: Array[Array] = []
var redo_stack: Array[Array] = []
var drawing: bool = false
var previous: String = ""
var restoring: bool = false
var line_count: int = 0
var points: int = 0
var selected: bool = false

func _ready() -> void:
	size = SIZE
	clip_contents = true
	hand.font_names = PackedStringArray(["Ink Free","Segoe Print","Comic Sans MS"])
	entry.position = Vector2(33.,61.)
	entry.size = Vector2(350.,420.)
	entry.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.draw_tabs = false
	entry.highlight_current_line = false
	entry.caret_blink = true
	entry.add_theme_font_override("font",hand)
	entry.add_theme_font_size_override("font_size",24)
	entry.add_theme_constant_override("line_spacing",4)
	entry.add_theme_color_override("caret_color",ROSE)
	entry.add_theme_color_override("selection_color",Color("f5b3c781"))
	for id: String in ["normal","focus","read_only"]:
		entry.add_theme_stylebox_override(id,StyleBoxEmpty.new())
	add_child(entry)
	entry.text_changed.connect(typed)
	entry.focus_entered.connect(activate)
	entry.gui_input.connect(text_input)
	line_count = floori(418./entry.get_line_height())
	entry.size.y = line_count*entry.get_line_height()+2.
	set_tool(TYPE,0)

func text_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		activate()

func activate() -> void:
	activated.emit(number)

func set_tool(tool: int, color: int) -> void:
	style = tool
	pigment = color
	entry.mouse_filter = MOUSE_FILTER_STOP if tool==TYPE else MOUSE_FILTER_IGNORE
	entry.focus_mode = FOCUS_ALL if tool==TYPE else FOCUS_NONE
	if tool!=TYPE:
		entry.release_focus()
		entry.deselect()
	mouse_default_cursor_shape = CURSOR_IBEAM if tool==TYPE else CURSOR_CROSS

func fill(page: int, data: Dictionary) -> void:
	finish_stroke()
	number = page
	restoring = true
	date = data.date
	previous = data.text
	text_color = int(data.color)
	entry.add_theme_color_override("font_color",INKS[text_color])
	entry.add_theme_color_override("font_readonly_color",INKS[text_color])
	entry.text = previous
	entry.clear_undo_history()
	entry.set_caret_line(entry.get_line_count()-1)
	entry.set_caret_column(entry.get_line(entry.get_caret_line()).length())
	entry.scroll_vertical = 0.
	restoring = false
	ink = []
	for raw: Array in data.ink:
		ink.append(Array(PackedInt32Array(raw)))
	count_points()
	undo_stack.clear()
	redo_stack.clear()
	queue_redraw()

func data_copy() -> Dictionary:
	return {"text":previous,"date":date,"ink":ink.duplicate(),"color":text_color}

func publish() -> void:
	if previous.is_empty() and ink.is_empty():
		date = ""
	elif date.is_empty():
		date = Time.get_date_string_from_system()
	edited.emit(number,data_copy())
	queue_redraw()

func type_color(value: int) -> void:
	text_color = value
	entry.add_theme_color_override("font_color",INKS[value])
	entry.add_theme_color_override("font_readonly_color",INKS[value])
	if not previous.is_empty():
		publish()

func typed() -> void:
	if restoring or previous==entry.text:
		return
	if entry.text.length()>1500 or entry.get_total_visible_line_count()>line_count:
		restoring = true
		var line: int = entry.get_caret_line()
		var col: int = entry.get_caret_column()
		entry.text = previous
		entry.set_caret_line(mini(line,entry.get_line_count()-1))
		entry.set_caret_column(mini(col,entry.get_line(entry.get_caret_line()).length()))
		restoring = false
		notice.emit("Page full   ·   Continue on the next page")
		return
	previous = entry.text
	publish()

func count_points() -> void:
	points = 0
	for stroke: Array in ink:
		points += (stroke.size()-1)>>1

func history(redo: bool) -> void:
	if style==TYPE:
		if redo:
			entry.redo()
		else:
			entry.undo()
		entry.grab_focus()
		return
	finish_stroke()
	var source: Array[Array] = redo_stack if redo else undo_stack
	if source.is_empty():
		return
	var other: Array[Array] = undo_stack if redo else redo_stack
	other.append(ink.duplicate())
	ink = source.pop_back()
	count_points()
	publish()

static func point(stroke: Array, i: int) -> Vector2:
	return Vector2(stroke[i],stroke[i+1])*.5

func erase(at: Vector2) -> void:
	for k: int in range(ink.size()-1,-1,-1):
		var stroke: Array = ink[k]
		var prev: Vector2 = point(stroke,1)
		for i: int in range(1,stroke.size(),2):
			var next: Vector2 = point(stroke,i)
			var near: Vector2 = prev if prev==next else Geometry2D.get_closest_point_to_segment(at,prev,next)
			if at.distance_squared_to(near)<67.:
				ink.remove_at(k)
				points -= (stroke.size()-1)>>1
				queue_redraw()
				break
			prev = next

func extend(at: Vector2) -> void:
	if not Rect2(16.,43.,384.,447.).has_point(at):
		finish_stroke()
		return
	if style==ERASE:
		erase(at)
		return
	var stroke: Array = ink[-1]
	if stroke.size()>1 and at.distance_squared_to(point(stroke,stroke.size()-2))<1.15:
		return
	if points>=LIMIT:
		notice.emit("Ink limit   ·   Continue on the next page")
		finish_stroke()
		return
	stroke.append(roundi(at.x*2.))
	stroke.append(roundi(at.y*2.))
	points += 1
	queue_redraw()

func finish_stroke() -> void:
	if not drawing:
		return
	drawing = false
	if ink==before:
		return
	undo_stack.append(before)
	if undo_stack.size()>32:
		undo_stack.pop_front()
	redo_stack.clear()
	publish()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			activate()
			if style==TYPE:
				entry.grab_focus()
			elif Rect2(16.,43.,384.,447.).has_point(event.position):
				if style==PEN and (ink.size()>=1024 or points>=LIMIT):
					notice.emit("Ink limit   ·   Continue on the next page")
					return
				before = ink.duplicate()
				if style==PEN:
					ink.append([pigment])
				drawing = true
				extend(event.position)
		else:
			finish_stroke()
	elif event is InputEventMouseMotion and drawing:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			extend(event.position)
		else:
			finish_stroke()

func draw_ink() -> void:
	for stroke: Array in ink:
		if stroke.size()<3:
			continue
		var color: Color = INKS[stroke[0]]
		var start: Vector2 = point(stroke,1)
		draw_circle(start,1.44,color,true,-1.,true)
		for i: int in range(3,stroke.size(),2):
			var knot: Vector2 = point(stroke,i)
			var end: Vector2 = knot.lerp(point(stroke,i+2),.5) if i+2<stroke.size() else knot
			var w: float = lerpf(2.64,1.63,smoothstep(1.,12.,start.distance_to(end)))
			var mid: Vector2 = (start+2.*knot+end)*.25
			draw_line(start,mid,color,w,true)
			draw_line(mid,end,color,w,true)
			draw_circle(end,.48*w,color,true,-1.,true)
			start = end

func paw(p: Vector2, color: Color) -> void:
	draw_circle(p+Vector2(0.,3.),5.,color,true,-1.,true)
	for dx: int in [-1,1]:
		draw_circle(p+Vector2(7.*dx,-1.),2.45,color,true,-1.,true)
		draw_circle(p+Vector2(3.*dx,-6.),2.5,color,true,-1.,true)

func kitten(p: Vector2) -> void:
	var ink_color: Color = Color("8e5961")
	var fur: Color = Color("f8d4c9")
	for side: float in [-1.,1.]:
		var ear: Vector2 = p+Vector2(10.*side,-7.)
		draw_colored_polygon(PackedVector2Array([ear+Vector2(-6.*side,0.),ear+Vector2(3.*side,-9.),
			ear+Vector2(5.*side,6.)]),fur)
		draw_circle(ear+Vector2(side,-2.),2.3,Color("eda3a6"),true,-1.,true)
	draw_set_transform(p,0.,Vector2(1.,.77))
	draw_circle(Vector2.ZERO,16.,fur,true,-1.,true)
	draw_set_transform(Vector2.ZERO)
	for side: float in [-1.,1.]:
		draw_circle(p+Vector2(side*6.,-1.),1.65,ink_color,true,-1.,true)
		draw_circle(p+Vector2(side*10.,2.8),2.2,Color("f197a6"),true,-1.,true)
		draw_arc(p+Vector2(side*1.9,1.),1.9,0.,PI,10,ink_color,1.3,true)
	for i: int in 5:
		draw_circle(p+Vector2(-10.,-9.)+Vector2.from_angle(TAU*i/5.)*3.,2.1,ROSE,true,-1.,true)
	draw_circle(p+Vector2(-10.,-9.),2.,Color("ffdf8b"),true,-1.,true)

func _draw() -> void:
	if not is_node_ready():
		return
	var left: bool = number%2==1
	var bound: float = SIZE.x if left else 0.
	var edge: float = -1. if left else 1.
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("fff9eb"))
	var y: float = entry.position.y+entry.get_line_height()-3.
	for i: int in line_count:
		draw_line(Vector2(29.,y),Vector2(387.,y),Color("dfd5c9"),1.,true)
		y += entry.get_line_height()
	draw_line(Vector2(29.,48.),Vector2(387.,48.),Color("eebcca"),1.3,true)
	var stamp: String = "Date    __  /  __  /  ____"
	if not date.is_empty():
		var parts: PackedStringArray = date.split("-")
		var month: int = clampi(int(parts[1]),1,12)
		stamp = "%s %d, %s"%[MONTHS[month-1],int(parts[2]),parts[0]]
	draw_string(hand,Vector2(32.,35.),stamp,HORIZONTAL_ALIGNMENT_LEFT,-1.,20,Color("93516b"))
	paw(Vector2(371.,28.),Color("e5a0ad"))
	if selected:
		draw_circle(Vector2(208.,511.),15.,Color("fce0da"),true,-1.,true)
	draw_string(ThemeDB.fallback_font,Vector2(164.,517.),"%02d"%number,HORIZONTAL_ALIGNMENT_CENTER,88.,16,Color("944965"))
	if not left:
		kitten(Vector2(372.,511.))
	else:
		for i: int in 3:
			var pos: Vector2 = Vector2(32.+13.*i,514.-(i%2)*8.)
			var r: float = 7. if i==1 else 4.
			draw_colored_polygon(PackedVector2Array([pos+Vector2.UP*r,pos+Vector2.RIGHT*r*.62,
				pos+Vector2.DOWN*r,pos+Vector2.LEFT*r*.62]),Color("e2ac69") if i==1 else Color("f2b9ad"))
	for sign_dir: float in [-1.,1.]:
		draw_line(Vector2(208.+sign_dir*22.,511.),Vector2(208.+sign_dir*53.,511.),Color("e8b9ad"),1.5,true)
		draw_circle(Vector2(208.+sign_dir*57.,511.),1.8,ROSE)
	draw_ink()
	for i: int in 30:
		var shade: Color = Color("885039")
		shade.a = .26*exp(-i/8.)+.025*(1.-i/30.)
		draw_rect(Rect2(bound+edge*(i+.5)-.5,0.,1.,SIZE.y),shade)
