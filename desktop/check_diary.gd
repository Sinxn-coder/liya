extends SceneTree
## Two separate Godot runs exercise the same temporary, Windows-protected diary.
const Room = preload("res://bedroom.gd")
var room: Room
var book: Room.Diary
var failed: bool = false

func _initialize() -> void:
	if OS.get_environment("LIYA_DIARY_TEST")!="isolated":
		quit(1)
		return
	call_deferred("run")

func verify(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failed = true

func click(pos: Vector2) -> void:
	for down: bool in [true,false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = pos
		root.push_input(event,true)

func press(key: Key, code: int = 0) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.unicode = code
	event.pressed = true
	root.push_input(event,true)

func wait_spread(page: int) -> void:
	var end: int = Time.get_ticks_msec()+6000
	while (book.spread!=page or book.turning) and Time.get_ticks_msec()<end:
		await process_frame
	verify(book.spread==page and not book.turning,"Spread %d unavailable"%page)

func run() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	book = room.diary
	room.set_physics_process(false)
	await physics_frame
	room.preview_drawer()
	room.corner.advance(1.,room.viewer.position,room.RADIUS)
	await physics_frame
	await physics_frame
	var items: Node3D = room.corner.stationery
	var pen: Vector3 = (items.get_node("Pen") as Node3D).global_position
	var diary: Vector3 = (items.get_node("Diary") as Node3D).global_position
	click(room.eye.unproject_position(diary+Vector3.UP*.022))
	await wait_spread(1)
	verify(room.mode=="diary" and book.tool==0 and not book.storage.local_only,"Diary input or storage")
	verify(book.buttons["back"].disabled and book.chooser.item_count==25,"Start boundary or spread count")
	if failed:
		quit(1)
		return
	var first: Room.Diary.Page = book.pages[0]
	var second: Room.Diary.Page = book.pages[1]
	var write: bool = "write" in OS.get_cmdline_user_args()
	if write:
		press(KEY_E,101)
		await process_frame
		verify(first.entry.text=="e" and not room.opening,"E shortcut leaked or caret missing")
		first.entry.insert_text_at_caret("vening")
		await process_frame
		verify(first.previous=="evening","Typing")
		click(second.get_global_rect().get_center())
		press(KEY_B,98)
		await process_frame
		verify(second.previous=="b" and first.previous=="evening","Sides not independent")
		click(book.buttons["undo"].get_global_rect().get_center())
		await process_frame
		verify(second.previous=="","Typed undo")
		click(book.buttons["redo"].get_global_rect().get_center())
		await process_frame
		verify(second.previous=="b","Typed redo")
		second.entry.insert_text_at_caret("\n".repeat(30))
		await process_frame
		verify(second.entry.text=="b" and second.previous=="b","Oversize paste replaced an entry")
		press(KEY_ESCAPE)
		await process_frame
		verify(room.mode=="walk" and not book.visible,"Close diary")
		click(room.eye.unproject_position(pen+Vector3.UP*.008))
		await process_frame
		verify(book.visible and book.tool==1,"Clicking pen failed")
		var point: Vector2 = first.get_global_rect().get_center()
		click(book.buttons["color2"].get_global_rect().get_center())
		click(point)
		verify(first.points==1 and second.points==0,"Draw ink")
		verify(first.ink[0][0]==2,"Ink color")
		click(book.buttons["2"].get_global_rect().get_center())
		click(point)
		verify(first.points==0,"Erase")
		book.history(false)
		verify(first.points==1,"Undo")
		book.history(true)
		verify(first.points==0,"Redo")
		book.history(false)
		click(book.buttons["0"].get_global_rect().get_center())
	else:
		verify(first.previous=="evening" and first.points==1,"Restart lost page 1")
		verify(second.previous=="b" and second.points==0,"Restart lost page 2")
		# Re-edit loaded coordinates so JSON number conversions get checked too.
		first.entry.insert_text_at_caret("!")
		await process_frame
	click(book.buttons["next"].get_global_rect().get_center())
	await wait_spread(3)
	verify(first.previous.is_empty() and second.previous.is_empty(),"Ink leaked to next spread")
	press(KEY_PAGEUP)
	await wait_spread(1)
	verify(first.points==1,"Turning back lost ink")
	book.chooser.item_selected.emit(24)
	await wait_spread(49)
	verify(second.number==50 and book.buttons["next"].disabled,"Last page boundary")
	book.turn(1)
	verify(book.requested==49,"Page 51 allowed")
	if write:
		second.entry.insert_text_at_caret("Last page")
		await process_frame
	else:
		verify(second.previous=="Last page","Restart lost page 50")
	if failed:
		quit(1)
		return
	print("DIARY checks passed ",OS.get_cmdline_user_args())
	# Quit immediately with a dirty page to test the close-time save barrier.
	book.request_quit()
	await create_timer(7.).timeout
	push_error("Diary did not finish saving")
	quit(1)
