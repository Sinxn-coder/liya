extends CanvasLayer

const Wardrobe = preload("res://wardrobe.gd")
const Shorts = Wardrobe.TeeChange.Shorts
const Room = preload("res://dressing_room.gd")
const WalkCamera = preload("res://walk_camera.gd")
var view_panel: PanelContainer
var views: OptionButton

signal command(action: String)
signal adjusted(key: String,value: float)
signal requested(text: String)
const Speech = preload("res://room_speech.gd")
var speech: Speech = Speech.new()
var request: LineEdit = LineEdit.new()
var speak: Button = Button.new()

const INK: Color = Color("252522ef")
const ACTIVE: Color = Color("a4d6c3")
var buttons: Dictionary[String,Button] = {}
var sliders: Dictionary[String,HSlider] = {}
var labels: Dictionary[String,Label] = {}
var pages: Dictionary[String,PanelContainer] = {}
var hint: Label
var chair_hint: Label
var wardrobe_hint: Label
var outfits: VBoxContainer
var shorts: VBoxContainer
var footwear: VBoxContainer
var set_chip: Panel
var root: Control
var feedback: PanelContainer
var status_text: Label
var previous: String = ""

func room_status(message: String) -> void:
	status_text.text = message
	feedback.visible = not message.is_empty()

func request_bar() -> void:
	var panel: PanelContainer = container(root)
	panel.position = Vector2(18.,134.)
	var line: HBoxContainer = row(panel)
	request.placeholder_text = "Ask LIYA  ·  Walk to the bed"
	request.tooltip_text = "Sit on the sofa\nOpen the window\nYou decide\nStop walking"
	request.max_length = 128
	request.custom_minimum_size = Vector2(237,34)
	request.add_theme_font_size_override("font_size",15)
	request.add_theme_color_override("font_placeholder_color",Color("dddbd4"))
	request.add_theme_stylebox_override("normal",style(Color("353533"),8,7))
	request.clear_button_enabled = true
	request.text_submitted.connect(submit)
	line.add_child(request)
	button(line,"send_request","Go",45)
	add_child(speech)
	speech.finished.connect(heard)
	speak.focus_mode = Control.FOCUS_NONE
	speak.custom_minimum_size = Vector2(76,34)
	speak.text = "Speak"
	speak.tooltip_text = "Listen once in English on this PC. Click again to cancel."
	speak.add_theme_stylebox_override("normal",style(Color("425f55")))
	speak.pressed.connect(listen)
	line.add_child(speak)
	speak.visible = speech.available()
	visibility_changed.connect(stop_listening)

func submit(text: String) -> void:
	stop_listening()
	request.release_focus()
	request.clear()
	requested.emit(text)

func stop_listening() -> void:
	if speech.pid!=-1:
		speech.cancel()
		room_status("")
	speak.text = "Speak"
	request.editable = true

func listen() -> void:
	if speech.pid!=-1:
		stop_listening()
		return
	request.release_focus()
	request.editable = false
	speak.text = "Cancel"
	room_status("Listening on this PC  ·  Say one room request")
	speech.start()

func heard(phrase: String, error: String) -> void:
	stop_listening()
	if not error.is_empty():
		room_status(error)
	else:
		requested.emit(phrase)

func style(c: Color, radius: int = 8, space: int = 0) -> StyleBoxFlat:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = c
	bg.set_corner_radius_all(radius)
	bg.set_content_margin_all(space)
	return bg

func container(parent: Control) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var bg: StyleBoxFlat = style(INK,14,7)
	bg.shadow_color = Color("17120c32")
	bg.shadow_size = 6
	panel.add_theme_stylebox_override("panel",bg)
	parent.add_child(panel)
	return panel

func row(parent: Control) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation",6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(line)
	return line

func label(parent: Control, text: String) -> Label:
	var item: Label = Label.new()
	item.text = text
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_color",Color("f5f2e9"))
	item.add_theme_font_size_override("font_size",14)
	parent.add_child(item)
	return item

func button(parent: Control, key: String, caption: String, width: int) -> void:
	var b: Button = Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width,34)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("pressed",style(Color("557266")))
	b.add_theme_stylebox_override("disabled",style(Color("373732")))
	b.pressed.connect(func() -> void: command.emit(key))
	parent.add_child(b)
	buttons[key] = b
	mark(key,false)

func mark(key: String, on: bool) -> void:
	var b: Button = buttons[key]
	b.add_theme_stylebox_override("normal",style(ACTIVE if on else Color("41413e")))
	b.add_theme_stylebox_override("hover",style(ACTIVE.lightened(.13) if on else Color("595954")))
	for state: String in ["font_color","font_hover_color"]:
		b.add_theme_color_override(state,Color("162923") if on else Color("fffdf5"))

func slider(parent: Control, key: String, caption: String, initial: float) -> void:
	label(parent,"  "+caption+" ")
	var bar: HSlider = HSlider.new()
	bar.min_value = 0.
	bar.max_value = 1.
	bar.step = .01
	bar.value = initial
	bar.focus_mode = Control.FOCUS_NONE
	bar.custom_minimum_size = Vector2(128,30)
	bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bar.add_theme_stylebox_override("slider",style(Color("6a6963"),4,3))
	for state: String in ["grabber_area","grabber_area_highlight"]:
		bar.add_theme_stylebox_override(state,style(ACTIVE,4,3))
	parent.add_child(bar)
	sliders[key] = bar
	var value: Label = label(parent,"")
	value.custom_minimum_size.x = 47.
	value.add_theme_color_override("font_color",ACTIVE)
	labels[key] = value
	bar.drag_started.connect(func() -> void: command.emit(key+"_start"))
	bar.value_changed.connect(func(v: float) -> void: adjusted.emit(key,v))

func swatch_button(parent: Control, key: String, title: String, color: Color) -> Panel:
	button(parent,key,"        "+title,184)
	var b: Button = buttons[key]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var chip: Panel = Panel.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel",style(color,8))
	b.add_child(chip)
	chip.position = Vector2(12.,9.)
	chip.size = Vector2(16.,16.)
	return chip

func wardrobe_panel(panel: PanelContainer, column: VBoxContainer) -> void:
	column.add_theme_constant_override("separation",3)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_right = -22.
	panel.offset_left = -22.
	panel.offset_top = 0.
	panel.offset_bottom = 0.
	var bg: StyleBoxFlat = style(Color("30252bf5"),18,14)
	bg.shadow_size = 9
	bg.shadow_color = Color("391c273d")
	panel.add_theme_stylebox_override("panel",bg)
	outfits = VBoxContainer.new()
	outfits.add_theme_constant_override("separation",3)
	column.add_child(outfits)
	var heading: Label = label(outfits,"Choose an outfit")
	heading.add_theme_font_size_override("font_size",19)
	var swatches: Array[String] = ["fb87ad","96a7ff","fff9ef","293b70","efba79","78dfbd",
		"ba95f4","fff9f1","67c6fa","f55674","ff9ebb","394aab","b3a1ec"]
	var index: int = 0
	for item: String in Wardrobe.NAMES:
		var key: String = "wear_"+item
		var chip: Panel = swatch_button(outfits,key,Wardrobe.NAMES[item],Color(swatches[index]))
		if item=="RoseSet":
			set_chip = chip
		index += 1
	var sets: HBoxContainer = row(outfits)
	sets.add_theme_constant_override("separation",4)
	for i: int in Room.SET_IDS.size():
		var key: String = "wear_"+Room.SET_IDS[i]
		button(sets,key,"",22)
		var swatch: Button = buttons[key]
		swatch.custom_minimum_size.y = 24
		swatch.tooltip_text = Room.SET_NAMES[i]
		var over: StyleBoxFlat = style(Room.SET_COLORS[i].lightened(.15),8)
		over.set_border_width_all(2)
		over.border_color = Color.WHITE
		swatch.add_theme_stylebox_override("hover",over)
		swatch.add_theme_stylebox_override("pressed",style(Room.SET_COLORS[i].darkened(.16),8))
	button(sets,"rack","Rack",48)
	buttons["rack"].custom_minimum_size.y = 28
	footwear = VBoxContainer.new()
	footwear.add_theme_constant_override("separation",4)
	column.add_child(footwear)
	footwear.hide()
	label(footwear,"Choose footwear").add_theme_font_size_override("font_size",19)
	var colors: Array[String] = ["ee779a","ffbc82","b7a5f9","7edebd","ff9ab4","89c7ff"]
	for i: int in Room.PAIRS.size():
		if i%3==0:
			label(footwear,"Shoes" if i==0 else "Chappals")
		swatch_button(footwear,"shoe_"+str(i),Room.SHOE_TITLES[i],Color(colors[i]))
	footwear.add_child(HSeparator.new())
	button(footwear,"shoe_-1","Original sandals",184)
	button(footwear,"shoe_shelves","View shelves",184)
	shorts = VBoxContainer.new()
	shorts.add_theme_constant_override("separation",4)
	column.add_child(shorts)
	shorts.hide()
	label(shorts,"Shorts").add_theme_font_size_override("font_size",18)
	for i: int in Shorts.TITLES.size():
		if i==Shorts.FIRST_PANTS:
			label(shorts,"Pants").add_theme_font_size_override("font_size",18)
		swatch_button(shorts,"shorts_"+str(i),Shorts.TITLES[i],Shorts.COLORS[i])
		buttons["shorts_"+str(i)].custom_minimum_size.y = 31
	button(shorts,"shorts_shelf","View shelf",184)
	column.add_child(HSeparator.new())
	button(column,"hood","Lower hood",184)
	button(column,"twirl","Twirl 360°",184)
	button(column,"turn_outfit","Turn around",184)
	button(column,"cabinet","Open doors",184)
	var shelves: HBoxContainer = row(column)
	shelves.add_theme_constant_override("separation",4)
	button(shelves,"shorts","Bottoms",72)
	buttons["shorts"].tooltip_text = "Shorts and pants"
	button(shelves,"shoes","Shoes",58)
	button(shelves,"makeup","Makeup",68)
	buttons["shoes"].tooltip_text = "Shoes and chappals on the lower left shelves"
	button(column,"makeup_tier","Next shelf",184)
	wardrobe_hint = label(column,"")

func shorts_controls(open: bool, mirror: bool, shelf: bool, fitting: Wardrobe) -> void:
	shorts.visible = open
	buttons["shorts"].visible = mirror and not fitting.changing()
	buttons["shorts"].text = "Outfits" if open else "Bottoms"
	if not open:
		return
	outfits.hide()
	buttons["shorts_shelf"].visible = not fitting.changing()
	buttons["shorts_shelf"].text = "Back to mirror" if shelf else "View shelf"
	if shelf:
		buttons["turn_outfit"].hide()
		buttons["hood"].hide()
		buttons["twirl"].hide()
	var pair: Shorts = fitting.tee.bottoms
	var worn: bool = Wardrobe.with_shorts(fitting.choice)
	var selected: int = pair.wanted if pair.swapping else pair.selected
	for i: int in Shorts.TITLES.size():
		var key: String = "shorts_"+str(i)
		mark(key,(worn or fitting.changing()) and i==selected)
		buttons[key].disabled = fitting.changing()
	wardrobe_hint.text = ("Keep "+Wardrobe.NAMES[fitting.choice] if worn else "Pair with the Original top")+"\nDrag to turn   ·   Esc for outfits"
	if shelf:
		wardrobe_hint.text = "Click a folded pair\nEsc   Return to mirror"

func shoe_controls(open: bool, preview: bool, selected: int, has_original: bool) -> void:
	outfits.visible = not open
	footwear.visible = open
	if not open:
		return
	buttons["shoe_shelves"].visible = preview
	buttons["shoe_-1"].text = "Original sandals" if has_original else "Remove shoes"
	for i: int in range(-1,Room.PAIRS.size()):
		mark("shoe_"+str(i),selected==i)
	wardrobe_hint.text = ("Drag to orbit" if preview else "Click a pair to wear")+"\nScroll to zoom   ·   Esc to exit"

func satin_controls(index: int, wearing: bool, rack_open: bool, doors_open: bool,
		makeup_open: bool = false, makeup_title: String = "", shoes_open: bool = false) -> void:
	buttons["wear_RoseSet"].text = "        "+Room.SET_NAMES[index]
	set_chip.add_theme_stylebox_override("panel",style(Room.SET_COLORS[index],8))
	for i: int in Room.SET_IDS.size():
		var bg: StyleBoxFlat = style(Room.SET_COLORS[i],8)
		if wearing and index==i:
			bg.set_border_width_all(3)
			bg.border_color = Color.WHITE
		buttons["wear_"+Room.SET_IDS[i]].add_theme_stylebox_override("normal",bg)
	buttons["rack"].text = "Back" if rack_open else "Rack"
	buttons["rack"].tooltip_text = "Return to mirror" if rack_open else "View the satin sets"
	mark("rack",rack_open)
	buttons["turn_outfit"].visible = not rack_open and not makeup_open and not shoes_open
	buttons["cabinet"].visible = rack_open
	buttons["cabinet"].text = "Close doors" if doors_open else "Open doors"
	buttons["makeup"].visible = not rack_open
	buttons["makeup"].text = "Back" if makeup_open else "Makeup"
	buttons["shoes"].text = "Back" if shoes_open else "Shoes"
	buttons["shoes"].visible = not rack_open
	mark("shoes",shoes_open)
	mark("makeup",makeup_open)
	buttons["makeup_tier"].visible = makeup_open and not rack_open
	if rack_open:
		var action: String = "Click a hanging pair or a color" if doors_open else "Click either door to open"
		wardrobe_hint.text = action+"\nEsc   Return to mirror"
	elif makeup_open:
		wardrobe_hint.text = makeup_title+"\nDrag to glide   ·   Scroll to zoom"
	else:
		wardrobe_hint.text = "Drag to turn LIYA\nScroll to zoom   ·   Space to jump"

func _ready() -> void:
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback = container(root)
	feedback.position = Vector2(18.,192.)
	feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_text = label(feedback,"")
	feedback.hide()
	var nav: PanelContainer = container(root)
	nav.position = Vector2(18.,18.)
	var line: HBoxContainer = row(nav)
	button(line,"walk","Walk",77)
	button(line,"liya_walk","Walk as LIYA",122)
	button(line,"bed","Bed",64)
	button(line,"blanket","Blanket",90)
	button(line,"sofa","Sofa",76)
	button(line,"chair","Chair",76)
	button(line,"desk","Desk",76)
	button(line,"writing","Liya",76)
	button(line,"wardrobe","Wardrobe",106)
	button(line,"hide","Hide   F1",84)
	var switches: PanelContainer = container(root)
	switches.position = Vector2(18.,76.)
	var actions: HBoxContainer = row(switches)
	button(actions,"light","Lights",109)
	button(actions,"air","AC",88)
	button(actions,"window","Window",143)
	button(actions,"curtain_pull","Curtains",157)
	request_bar()
	view_panel = container(root)
	view_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	view_panel.offset_right = -18.
	view_panel.offset_left = -18.
	view_panel.offset_top = 18.
	view_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var lenses: HBoxContainer = row(view_panel)
	label(lenses,"  Camera   V")
	views = OptionButton.new()
	views.focus_mode = Control.FOCUS_NONE
	views.custom_minimum_size = Vector2(144,34)
	for i: int in WalkCamera.NAMES.size():
		views.add_item("%d   %s"%[i,WalkCamera.NAMES[i]])
	views.item_selected.connect(func(index: int) -> void: command.emit("view_"+str(index)))
	lenses.add_child(views)
	view_panel.hide()
	for key: String in ["bed","blanket","sofa","chair","desk","writing","wardrobe","liya_walk"]:
		var panel: PanelContainer = container(root)
		pages[key] = panel
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_bottom = -18.
		panel.offset_top = -18.
		var column: VBoxContainer = VBoxContainer.new()
		column.add_theme_constant_override("separation",7)
		panel.add_child(column)
		if key=="wardrobe":
			wardrobe_panel(panel,column)
			panel.hide()
			continue
		var controls: HBoxContainer = row(column)
		if key=="liya_walk":
			button(controls,"guide_sofa","Walk to sofa",127)
			slider(controls,"roam_speed","Walk speed",1.)
			sliders["roam_speed"].min_value = .4
			sliders["roam_speed"].max_value = 1.8
			sliders["roam_speed"].step = .05
			button(controls,"slide_door","Sliding door",123)
			label(column,"W / S   Walk     A / D   Turn     Shift + A / D   Sidestep     Drag   Look     Scroll   Zoom     Esc   Free camera")
		elif key=="writing":
			button(controls,"hand_view","Hand view",110)
			button(controls,"replay","Put away",134)
			button(controls,"my_diary","My diary",98)
			label(controls,"   Drag to orbit    ·    Scroll to zoom   ")
		elif key=="desk":
			button(controls,"pc_seat","Liya at PC",119)
			button(controls,"pc_demo","Watch Liya",126)
			button(controls,"pc_view","Hands",88)
			label(controls,"  Type or click   ·   Right-drag to orbit   ·   Scroll to zoom   ·   Esc to leave")
		elif key=="bed":
			button(controls,"rest_back","Back",76)
			button(controls,"rest_left","Left side",90)
			button(controls,"rest_right","Right side",94)
			button(controls,"rest_front","Stomach",94)
			button(controls,"rest_curl","Curl up",84)
			button(controls,"rest_stretch","Stretch",84)
			var bedding: HBoxContainer = row(column)
			slider(bedding,"knees","Knees",.24)
			slider(bedding,"cover","Duvet",.76)
			button(bedding,"sleep","Sleep",87)
			button(bedding,"get_up","Get up",92)
		elif key=="blanket":
			slider(controls,"fold","Pull back",0.)
			slider(controls,"size","Grip size",.4)
			button(controls,"pin","Keep lifted",111)
			button(controls,"drop","Lower",71)
			button(controls,"undo","Undo",66)
			button(controls,"reset","Reset",70)
			label(column,"Left-drag to move  ·  Right-drag to lift  ·  Scroll while holding to change height  ·  Drag outside to orbit")
		elif key=="chair":
			slider(controls,"turn","Swivel",.108)
			slider(controls,"tilt","Recline",0.)
			slider(controls,"lift","Height",.4)
			slider(controls,"arms","Arms",.52)
			for id: String in ["turn","tilt","lift","arms"]:
				sliders[id].step = .001
				sliders[id].custom_minimum_size.x = 111.
			button(controls,"ride","Seat view",100)
			button(controls,"reset_chair","Reset",72)
			button(controls,"occupant","Seat Liya",108)
			var poses: HBoxContainer = row(column)
			button(poses,"upright","Upright",81)
			button(poses,"relaxed","Relax",68)
			button(poses,"perch","Forward",86)
			button(poses,"ankles","Cross ankles",121)
			button(poses,"side_sit","Side sit",78)
			button(poses,"stretch","Stretch",75)
			button(poses,"mirror","Mirror",74)
			slider(poses,"posture","Lean",.12)
			slider(poses,"stance","Spacing",.4)
			sliders["stance"].custom_minimum_size.x = 100.
			sliders["posture"].custom_minimum_size.x = 100.
			button(poses,"hands","Hands · Auto",132)
			chair_hint = label(column,"")
		else:
			button(controls,"sofa_liya","Liya sit",104)
			button(controls,"read_sofa","Read",88)
			button(controls,"sit","Sit down",100)
			slider(controls,"side","Position",.5)
			slider(controls,"lean","Recline",.32)
			slider(controls,"walk_speed","Walk speed",1.)
			sliders["walk_speed"].min_value = .4
			sliders["walk_speed"].max_value = 1.8
			sliders["walk_speed"].step = .05
			for id: String in ["side","lean","walk_speed"]:
				sliders[id].custom_minimum_size.x = 99.
			button(controls,"inspect","Inspect",95)
			button(controls,"reset_sofa","Reset",74)
			hint = label(column,"")
		panel.hide()

func readout(key: String, v: float, text: String) -> void:
	sliders[key].set_value_no_signal(v)
	labels[key].text = text

func show_page(mode: String, seated: bool, outside: bool, pinned: bool, actor: bool = false, sitting: bool = false, pending: bool = false) -> void:
	var state: String = str(mode,seated,outside,pinned,actor,sitting,pending)
	if previous==state:
		return
	previous = state
	for key: String in ["walk","liya_walk","bed","blanket","sofa","chair","desk","writing","wardrobe"]:
		mark(key,mode==key)
		if pages.has(key):
			pages[key].visible = mode==key
	mark("pin",pinned)
	mark("inspect",outside)
	buttons["sit"].visible = not actor and not pending
	buttons["inspect"].visible = not actor and not pending
	buttons["sofa_liya"].text = "Liya stand" if sitting else "Liya sit"
	mark("sofa_liya",actor)
	buttons["sit"].text = "Stand up" if seated else "Sit down"
	buttons["inspect"].disabled = not seated
	buttons["inspect"].text = "Seat view" if outside else "Inspect"
	hint.text = "Click a seat to sit  ·  Hold right mouse to press cushions  ·  Drag to orbit"
	if seated:
		hint.text = "A / D   Shift sideways     W / S   Change posture     Drag to look around     Space   Stand up"

	if actor:
		hint.text = "Space   Sit or stand     A / D   Shift weight     W / S   Change posture     Drag to orbit"
	if pending:
		buttons["sofa_liya"].text = "Queued"
		hint.text = "Liya will walk to the sofa after dressing     Enter   Finish dressing     Esc   Cancel"

var last_seat: String = ""

func seat_state(occupied: bool, pose: String, mirrored: bool, hands: int, reclined: bool) -> void:
	var state: String = str(occupied,pose,mirrored,hands,reclined)
	if state==last_seat:
		return
	last_seat = state
	buttons["hands"].disabled = not occupied or reclined
	buttons["hands"].text = "Hands · Clasp" if reclined else "Hands · "+str(["Auto","Lap","Arms","Split"][hands])
	buttons["hands"].tooltip_text = ("LIYA folds her hands over her stomach while reclined. Sit up to restore your setting."
		if reclined else "Cycle between automatic, lap, armrests and one hand on each. Mirror swaps sides.")
	mark("hands",occupied and not reclined and hands!=0)
	buttons["occupant"].text = "Empty seat" if occupied else "Seat Liya"
	buttons["occupant"].disabled = buttons["writing"].disabled
	for key: String in ["upright","relaxed","perch","ankles","side_sit","stretch","mirror"]:
		buttons[key].disabled = not occupied
		mark(key,occupied and (mirrored if key=="mirror" else key==pose))
	for key: String in ["posture","stance"]:
		sliders[key].editable = occupied

func chair_state(riding: bool, blocked: bool) -> void:
	buttons["ride"].text = "Inspect" if riding else "Seat view"
	mark("ride",riding)
	var drag: String = "look around" if riding else "orbit"
	var stop: String = "Clearance limit   ·   " if blocked else ""
	chair_hint.text = stop+"WASD   Roll     Q / E   Swivel     Drag to "+drag+"     Scroll to zoom"

