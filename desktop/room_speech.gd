extends Node
## One short, user-initiated request. Never supply user text to the helper.
signal finished(phrase: String, error: String)
const COMMANDS: PackedStringArray = [
	"walk to the hallway","walk to the living room","walk to the bedroom",
	"open the door","open the bedroom door",
	"walk to the bed","walk to bed","go to the bed","lie down on the bed","lie down",
	"walk to the sofa","sit on the sofa","sit in the chair","walk to the chair",
	"walk to the desk","walk to the window","walk to the wardrobe","walk to the mirror",
	"walk to the door","walk to the switch","use the computer","write in your diary",
	"open the window","close the window","open the curtains","close the curtains",
	"turn on the lights","turn off the lights","turn on the ac","turn off the ac",
	"take a break","you decide","go somewhere","get up","stop walking","stop"
]
var helper: String = ProjectSettings.globalize_path("res://../.local/RoomSpeech.exe")
var pid: int = -1
var deadline: int

func _ready() -> void:
	set_process(false)

func available() -> bool:
	return OS.get_name()=="Windows" and FileAccess.file_exists(helper)

func start(test: bool = false) -> void:
	if pid!=-1:
		return
	if available():
		var args: PackedStringArray = ["--check" if test else "--listen"]
		args.append_array(COMMANDS)
		pid = OS.create_process(helper,args,false)
	if pid==-1:
		finished.emit("","Speech unavailable. Type a room request instead.")
		return
	deadline = Time.get_ticks_msec()+9500
	set_process(true)

func cancel() -> void:
	if pid!=-1 and OS.is_process_running(pid):
		OS.kill(pid)
	pid = -1
	set_process(false)

func _process(_dt: float) -> void:
	if OS.is_process_running(pid):
		if Time.get_ticks_msec()>=deadline:
			cancel()
			finished.emit("","Listening timed out. Try again or type a request.")
		return
	var code: int = OS.get_process_exit_code(pid)
	pid = -1
	set_process(false)
	if code>=32 and code<32+COMMANDS.size():
		finished.emit(COMMANDS[code-32],"")
	elif code==2:
		finished.emit("","Didn't catch that. Try “walk to the bed”.")
	else:
		finished.emit("","Check the microphone and Windows English speech pack, or type a request.")

func _exit_tree() -> void:
	cancel()
