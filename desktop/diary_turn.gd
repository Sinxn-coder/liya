extends Control
## Draw the turning sheet in narrow strips, with both sides rendered from page data.
const Page = preload("res://diary_page.gd")
var sides: Array[SubViewport] = []
var t: float = 0.
var forward: bool = true

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i: int in 2:
		var view: SubViewport = SubViewport.new()
		view.size = Vector2i(Page.SIZE)
		view.disable_3d = true
		view.gui_disable_input = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		view.add_child(Page.new())
		sides.append(view)
	hide()

func prepare(old: Page, page: int, data: Dictionary, next: bool) -> void:
	forward = next
	(sides[0].get_child(0) as Page).fill(old.number,old.data_copy())
	(sides[1].get_child(0) as Page).fill(page,data)
	for view: SubViewport in sides:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	t = 0.
	show()
	queue_redraw()

func _draw() -> void:
	var direction: float = 1. if forward else -1.
	var span: float = cos(t*PI)*direction
	var lift: float = sin(t*PI)
	var face: int = 0 if t<.5 else 1
	var texture: Texture2D = sides[face].get_texture()
	var top: Vector2 = Vector2.ZERO
	var bottom: Vector2 = Vector2(0.,Page.SIZE.y)
	var u: float = 0. if span>0. else 1.
	draw_rect(Rect2(minf(0.,span*416.)-18.*lift,0.,absf(span)*416.+36.*lift,540.),Color(.26,.13,.12,.14*lift))
	for i: int in range(1,65):
		var a: float = i/64.
		var x: float = a*Page.SIZE.x*span
		var arc: float = lift*(14.*a+32.*sin(PI*a))
		var high: Vector2 = Vector2(x,-arc)
		var low: Vector2 = Vector2(x,Page.SIZE.y+arc*.65)
		var v: float = a if span>0. else 1.-a
		var shade: float = 1.-lift*(.22-.16*sin(PI*a))
		if absf(span)>.003:
			draw_polygon(PackedVector2Array([top,high,low,bottom]),PackedColorArray([Color(shade,shade,shade)]),
				PackedVector2Array([Vector2(u,0.),Vector2(v,0.),Vector2(v,1.),Vector2(u,1.)]),texture)
		top = high
		bottom = low
		u = v
