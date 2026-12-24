extends SceneTree
## Only use the disposable diary provided by tools.check_diary. Never record a live profile.
const Room = preload("res://bedroom.gd")
var room: Room
var t: float = 0.
var typed: int = 0
var ink_step: int = 0
var sentence: String = "Dear diary,\n\nA little sunshine fell across\nmy desk this morning.\nI saved a spot for it right here.\n\nLove, Liya"

func _initialize() -> void:
	if OS.get_environment("LIYA_DIARY_TEST")!="isolated":
		quit(1)
		return
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func advance() -> void:
	if not room.is_node_ready():
		return
	var book: Room.Diary = room.diary
	var dt: float = 1./Engine.physics_ticks_per_second
	var prev: float = t
	t += dt
	if prev==0.:
		room.preview_drawer()
		room.controls.hide()
	if prev<1.36 and t>=1.36:
		var diary: Node3D = room.corner.stationery.get_node("Diary") as Node3D
		room.click_object(room.eye.unproject_position(diary.global_position+Vector3.UP*.023))
		print("Open ",room.mode)
	if t>2. and book.spread==1 and not book.turning:
		var page: Room.Diary.Page = book.pages[0]
		while typed<sentence.length() and t>=2.04+.025*typed:
			page.entry.insert_text_at_caret(sentence[typed])
			typed += 1
		if prev<5.05 and t>=5.05:
			book.select_tool(1)
			book.select_color(1)
		if t>5.15 and t<7.:
			var paper: Room.Diary.Page = book.pages[1]
			while ink_step<=104 and t>=5.15+.014*ink_step:
				var a: float = ink_step*TAU/104
				var pos: Vector2 = Vector2(206.+89.*pow(sin(a),3.),217.-5.6*(13.*cos(a)-5.*cos(2.*a)-2.*cos(3.*a)-cos(4.*a)))
				if ink_step==0 or ink_step==104:
					var mouse: InputEventMouseButton = InputEventMouseButton.new()
					mouse.position = paper.get_global_transform_with_canvas()*pos
					mouse.button_index = MOUSE_BUTTON_LEFT
					mouse.pressed = ink_step==0
					root.push_input(mouse,true)
				else:
					var move: InputEventMouseMotion = InputEventMouseMotion.new()
					move.position = paper.get_global_transform_with_canvas()*pos
					move.button_mask = MOUSE_BUTTON_MASK_LEFT
					root.push_input(move,true)
				ink_step += 1
	if prev<7.56 and t>=7.56:
		print("Turn ",book.storage.status," points=",book.pages[1].points," lines=",book.pages[0].line_count)
		book.turn(1)
	if prev<9.14 and t>=9.14:
		book.turn(-1)
	if t>=11.7:
		print("Final ",book.storage.status," spread=",book.spread," text=",book.pages[0].entry.text==sentence," ink=",book.pages[1].points)
		quit()
