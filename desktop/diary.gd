extends CanvasLayer

signal closed
const Store = preload("res://diary_store.gd")
const Page = preload("res://diary_page.gd")
const Turn = preload("res://diary_turn.gd")
const PLUM: Color = Color("54354b")
const PINK: Color = Color("f5b6ce")
const PALE: Color = Color("fff5ed")
const DESK: Vector2 = Vector2(1280.,720.)
const ORIGIN: Vector2 = Vector2(224.,78.)
var storage: Store = Store.new()
var pages: Array[Page] = []
var curl: Turn = Turn.new()
var root: Control = Control.new()
var dark: ColorRect = ColorRect.new()
var buttons: Dictionary[String,Button] = {}
var chooser: OptionButton = OptionButton.new()
var status: Button
var spread: int = 0
var requested: int = 0
var active: int = 1
var tool: int = Page.TYPE
var pigment: int = 0
var turning: bool = false
var notice_time: float = 0.
var quit_requested: bool = false
var warning: ConfirmationDialog = ConfirmationDialog.new()

func style(fill: Color, r: int, edge: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(r)
	s.set_border_width_all(width)
	s.border_color = edge
	return s

func box(pos: Vector2, extent: Vector2, skin: StyleBoxFlat) -> Panel:
	var node: Panel = Panel.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = pos
	node.size = extent
	node.add_theme_stylebox_override("panel",skin)
	root.add_child(node)
	return node

func caption(text: String, pos: Vector2, extent: Vector2, font_size: int) -> Label:
	var label: Label = Label.new()
	label.position = pos
	label.size = extent
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",PALE)
	root.add_child(label)
	return label

func paint(b: Button, fill: Color, ink: Color) -> void:
	var radius: int = mini(18,int(b.size.y*.5))
	b.add_theme_stylebox_override("normal",style(fill,radius))
	b.add_theme_stylebox_override("hover",style(fill.lightened(.13) if fill.a>0 else Color("ffffff24"),radius))
	b.add_theme_stylebox_override("pressed",style(fill.darkened(.1),radius))
	b.add_theme_stylebox_override("disabled",style(Color("382b3455"),radius))
	for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,ink)
	b.add_theme_color_override("font_disabled_color",Color("c8aeba"))

func button(id: String, text: String, x: float, y: float, width: float, action: Callable, font_size: int = 16) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.position = Vector2(x,y)
	b.size = Vector2(width,38.)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",font_size)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	paint(b,Color.TRANSPARENT,PALE)
	b.pressed.connect(action)
	root.add_child(b)
	buttons[id] = b
	return b

func frame() -> void:
	var cover: StyleBoxFlat = style(Color("e67b9d"),22,Color("a8496a"),3)
	cover.shadow_size = 28
	cover.shadow_offset = Vector2(1.,12.)
	cover.shadow_color = Color("240d1d99")
	box(ORIGIN-Vector2(19.,12.),Vector2(870.,571.),cover)
	box(ORIGIN-Vector2(14.,7.),Vector2(860.,561.),style(Color("ffa7bb"),18,Color("ffe2be"),1))
	for i: int in range(5,0,-1):
		box(ORIGIN+Vector2(-i*1.3,i*1.9),Vector2(832.+2.6*i,540.),style(Color("f5e1c7"),7,Color("c69b86"),1))
	box(Vector2(650.,624.),Vector2(14.,25.),style(Color("c5416b"),2))
	var dock: StyleBoxFlat = style(Color("42293ef7"),28,Color("946779"),1)
	dock.shadow_color = Color("250d1d40")
	dock.shadow_size = 8
	box(Vector2(293.,646.),Vector2(694.,56.),dock)

func _ready() -> void:
	hide()
	layer = 5
	add_child(storage)
	add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.color = Color("251427ce")
	dark.add_child(root)
	root.size = DESK
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	dark.resized.connect(resize)
	resize()
	frame()
	for i: int in 2:
		var page: Page = Page.new()
		page.position = ORIGIN+Vector2(Page.SIZE.x*i,0.)
		root.add_child(page)
		page.edited.connect(storage.changed)
		page.notice.connect(notice)
		page.activated.connect(activate)
		pages.append(page)
	curl.position = Vector2(640.,78.)
	curl.size = Vector2(416.,540.)
	root.add_child(curl)
	var title: Label = caption("Liya’s Diary",Vector2(208.,8.),Vector2(191.,46.),32)
	title.add_theme_font_override("font",pages[0].hand)
	status = button("status","",698.,13.,278.,storage.retry,14)
	status_update(storage.status)
	button("close","Close",985.,13.,88.,dismiss)
	paint(buttons["close"],PALE,PLUM)
	chooser.position = Vector2(474.,12.)
	chooser.size = Vector2(205.,40.)
	chooser.focus_mode = Control.FOCUS_NONE
	chooser.add_theme_font_size_override("font_size",16)
	chooser.alignment = HORIZONTAL_ALIGNMENT_CENTER
	chooser.fit_to_longest_item = false
	paint(chooser,Color("4b324c"),PALE)
	for i: int in range(1,Store.COUNT,2):
		chooser.add_item("Pages %02d – %02d  /  50"%[i,i+1])
	chooser.get_popup().max_size = Vector2i(400,465)
	chooser.item_selected.connect(func(i: int) -> void: seek(i*2+1))
	root.add_child(chooser)
	var left: Button = button("back","‹",127.,321.,55.,turn.bind(-1),34)
	var right: Button = button("next","›",1098.,321.,55.,turn.bind(1),34)
	for arrow: Button in [left,right]:
		arrow.size.y = 56.
		paint(arrow,Color("572e48"),PALE)
	left.tooltip_text = "Previous pages   ·   Page Up"
	right.tooltip_text = "Next pages   ·   Page Down"
	for i: int in 3:
		button(str(i),["Type","Pen","Eraser"][i],305.+i*89.,655.,86.,select_tool.bind(i))
	for i: int in Page.INKS.size():
		var swatch: Button = button("color%d"%i,"",599.+i*42.,657.,34.,select_color.bind(i))
		swatch.size.y = 34.
		swatch.tooltip_text = ["Plum","Rose","Violet","Teal"][i]
	button("undo","Undo",792.,655.,83.,history.bind(false))
	button("redo","Redo",881.,655.,83.,history.bind(true))
	storage.loaded.connect(loaded)
	storage.status_changed.connect(status_update)
	warning.title = "Unsaved diary changes"
	warning.dialog_text = "Some pages could not be saved. Quit and lose those edits?"
	warning.ok_button_text = "Quit without saving"
	warning.cancel_button_text = "Keep editing"
	warning.confirmed.connect(func() -> void: get_tree().quit())
	add_child(warning)
	select_tool(Page.TYPE)
	set_process(false)

func resize() -> void:
	var factor: float = minf(dark.size.x/DESK.x,dark.size.y/DESK.y)
	root.scale = Vector2.ONE*factor
	root.position = (dark.size-DESK*factor)*.5

func activate(number: int) -> void:
	if turning or spread==0 or number<spread or number>spread+1:
		return
	active = number
	for page: Page in pages:
		page.selected = page.number==active
		page.queue_redraw()
	if tool==Page.TYPE:
		pigment = pages[active-spread].text_color
	colors()

func colors() -> void:
	for i: int in Page.INKS.size():
		var b: Button = buttons["color%d"%i]
		var rim: Color = PALE if pigment==i else Color("ffffff48")
		var s: StyleBoxFlat = style(Page.INKS[i],17,rim,3 if pigment==i else 1)
		b.add_theme_stylebox_override("normal",s)
		b.add_theme_stylebox_override("hover",style(Page.INKS[i],17,PINK,3))
		b.add_theme_stylebox_override("pressed",s)

func select_color(color: int) -> void:
	if tool==Page.ERASE:
		select_tool(Page.PEN)
	pigment = color
	for page: Page in pages:
		page.set_tool(tool,color)
	if tool==Page.TYPE and spread>0:
		pages[active-spread].type_color(color)
		pages[active-spread].entry.grab_focus()
	colors()

func select_tool(id: int) -> void:
	tool = id
	for page: Page in pages:
		page.finish_stroke()
		page.set_tool(tool,pigment)
	for i: int in 3:
		paint(buttons[str(i)],PINK if i==id else Color.TRANSPARENT,PLUM if i==id else PALE)
	if spread>0 and not turning:
		activate(active)
		if tool==Page.TYPE:
			pages[active-spread].entry.grab_focus()
	colors()

func history(redo: bool) -> void:
	if spread>0 and not turning:
		pages[active-spread].history(redo)

func status_update(message: String) -> void:
	if notice_time<=0.:
		status.text = message
		status.tooltip_text = message
		status.mouse_filter = Control.MOUSE_FILTER_STOP if "Retry" in message else Control.MOUSE_FILTER_IGNORE

func notice(message: String) -> void:
	status.text = message
	notice_time = 2.5

func open(use_pen: bool) -> void:
	show()
	set_process(true)
	var initial: int = maxi(1,spread)
	if spread==0:
		for page: Page in pages:
			page.hide()
	select_tool(Page.PEN if use_pen else Page.TYPE)
	seek(initial)

func seek(number: int) -> void:
	if turning or number<1 or number>Store.COUNT:
		return
	for page: Page in pages:
		page.finish_stroke()
	storage.delay = 0.
	requested = number-(number-1)%2
	chooser.select((requested-1)>>1)
	buttons["back"].disabled = requested==1
	buttons["next"].disabled = requested==Store.COUNT-1
	storage.request(requested)
	storage.request(requested+1)
	loaded(requested)

func turn(step: int) -> void:
	seek(requested+2*step)

func loaded(_number: int) -> void:
	if not visible or turning or not storage.pages.has(requested) or not storage.pages.has(requested+1):
		return
	if spread==requested:
		return
	if spread==0:
		reveal()
		return
	turning = true
	chooser.disabled = true
	for page: Page in pages:
		page.finish_stroke()
		page.entry.release_focus()
		page.entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.selected = false
		page.queue_redraw()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var to_right: bool = requested>spread
	var side: int = 1 if to_right else 0
	var other: int = requested+1-side
	curl.prepare(pages[side],other,storage.pages[other],to_right)
	pages[side].fill(requested+side,storage.pages[requested+side])
	var tween: Tween = create_tween()
	tween.tween_method(bend,0.,1.,.49).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(reveal)

func bend(value: float) -> void:
	curl.t = value
	curl.queue_redraw()

func reveal() -> void:
	curl.hide()
	turning = false
	chooser.disabled = false
	spread = requested
	active = spread
	for i: int in 2:
		var page: Page = pages[i]
		page.show()
		page.mouse_filter = Control.MOUSE_FILTER_STOP
		page.fill(spread+i,storage.pages[spread+i])
	select_tool(tool)

func dismiss() -> void:
	if turning:
		return
	for page: Page in pages:
		page.finish_stroke()
		page.entry.release_focus()
	storage.delay = 0.
	hide()
	closed.emit()
	if not quit_requested:
		set_process(false)

func request_quit() -> void:
	for page: Page in pages:
		page.finish_stroke()
	storage.delay = 0.
	quit_requested = true
	set_process(true)

func _process(dt: float) -> void:
	if notice_time>0.:
		notice_time -= dt
		if notice_time<=0.:
			status_update(storage.status)
	if quit_requested:
		if storage.dirty.is_empty():
			get_tree().quit()
		elif storage.disconnected or not storage.issues.is_empty():
			quit_requested = false
			warning.popup_centered()

func _input(event: InputEvent) -> void:
	if not visible or warning.visible:
		return
	if turning:
		if event is InputEventMouseButton or event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			dismiss()
		elif event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			turn(1 if event.keycode==KEY_PAGEDOWN else -1)
		elif event.ctrl_pressed and event.keycode==KEY_S:
			storage.delay = 0.
		elif event.ctrl_pressed and event.keycode in [KEY_Z,KEY_Y]:
			history(event.keycode==KEY_Y or event.shift_pressed)
		else:
			return
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		for page: Page in pages:
			page.finish_stroke()
		storage.delay = 0.
