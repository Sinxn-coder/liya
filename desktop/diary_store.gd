extends Node
## A single in-flight operation keeps page writes ordered across rapid turns.
signal loaded(page: int)
signal status_changed(message: String)
const COUNT: int = 50
const CHUNK: int = 2048
var pages: Dictionary[int,Dictionary] = {}
var revisions: Dictionary[int,String] = {}
var dirty: Dictionary[int,int] = {}
var issues: Dictionary[int,String] = {}
var reads: Array[int] = []
var socket: WebSocketPeer = WebSocketPeer.new()
var port: String = OS.get_environment("LIYA_DIARY_PORT")
var secret: String = OS.get_environment("LIYA_TOKEN")
var local_only: bool
var writing: bool = false
var current: int = 0
var serial: int = 0
var sent_version: int
var payload: String
var part: int
var delay: float = 0.
var timeout: float = 0.
var status: String = ""
var disconnected: bool = false

static func empty_page() -> Dictionary:
	return {"text":"","date":"","color":0,"ink":[]}

func _ready() -> void:
	OS.unset_environment("LIYA_DIARY_PORT")
	OS.unset_environment("LIYA_TOKEN")
	local_only = not port.is_valid_int() or secret.length()!=43
	set_process(false)
	report()

func report() -> void:
	var message: String = "Saved on this PC" if not revisions.is_empty() else "Opening…"
	if local_only:
		message = "Session only   ·   Use Launch.cmd to save"
	elif disconnected:
		message = "Storage offline   ·   Retry"
	elif not issues.is_empty():
		var p: int = issues.keys()[0]
		message = "Page %d   ·   %s"%[p,issues[p]]
	elif not dirty.is_empty():
		message = "Saving…"
	elif current!=0 or not reads.is_empty():
		message = "Opening…"
	if message!=status:
		status = message
		status_changed.emit(message)

func request(page: int) -> void:
	if pages.has(page) or reads.has(page) or current==page:
		return
	if local_only:
		pages[page] = empty_page()
		return
	reads.append(page)
	if not is_processing() and not disconnected:
		connect_store()
	report()

func connect_store() -> void:
	socket = WebSocketPeer.new()
	socket.inbound_buffer_size = 524288
	socket.handshake_headers = PackedStringArray(["Authorization: Bearer "+secret])
	timeout = 5.
	disconnected = socket.connect_to_url("ws://127.0.0.1:%s/v1"%port)!=OK
	set_process(not disconnected)

func retry() -> void:
	if local_only:
		return
	for page: int in issues:
		if not pages.has(page) and not reads.has(page):
			reads.append(page)
	issues.clear()
	if disconnected:
		connect_store()
	delay = 0.
	report()

func changed(page: int, data: Dictionary) -> void:
	pages[page] = data
	if not local_only:
		issues.erase(page)
		dirty[page] = dirty.get(page,0)+1
		delay = .38
		report()

func lost() -> void:
	if current!=0 and not writing:
		reads.push_front(current)
	current = 0
	disconnected = true
	set_process(false)
	report()

func send() -> void:
	serial += 1
	timeout = 5.
	var params: Dictionary = {"page":str(current)}
	if writing:
		params.merge({"part":str(part),"count":str(ceili(float(payload.length())/CHUNK)),
			"revision":revisions[current],"data":payload.substr(part*CHUNK,CHUNK)})
	var packet: Dictionary = {"jsonrpc":"2.0","id":serial,"params":params,
		"method":"diary.write" if writing else "diary.read"}
	if socket.send_text(JSON.stringify(packet))!=OK:
		lost()

func receive(packet: Dictionary) -> void:
	if current==0 or int(packet.get("id",-1))!=serial:
		return
	var page: int = current
	if packet.has("error"):
		match int(packet.error.code):
			-32010: issues[page] = "Newer copy on disk"
			-32003: issues[page] = "Remove sensitive text"
			_: issues[page] = "Storage error   ·   Retry"
	elif writing:
		if packet.result.has("next"):
			part += 1
			send()
			return
		revisions[page] = packet.result.revision
		if dirty[page]==sent_version:
			dirty.erase(page)
	else:
		var data: Variant = packet.result.data
		pages[page] = empty_page() if data==null else data
		revisions[page] = packet.result.revision
		loaded.emit(page)
	current = 0
	payload = ""
	report()

func _process(dt: float) -> void:
	delay -= dt
	socket.poll()
	var state: int = socket.get_ready_state()
	if state==WebSocketPeer.STATE_CLOSED:
		lost()
		return
	if current!=0 or state!=WebSocketPeer.STATE_OPEN:
		timeout -= dt
		if timeout<=0.:
			lost()
			return
	if state!=WebSocketPeer.STATE_OPEN:
		return
	while socket.get_available_packet_count()>0:
		var packet: Variant = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if packet is Dictionary:
			receive(packet)
	if current!=0:
		return
	if not reads.is_empty():
		current = reads.pop_front()
		writing = false
		send()
	elif delay<=0.:
		for page: int in dirty:
			if issues.has(page):
				continue
			current = page
			sent_version = dirty[page]
			writing = true
			part = 0
			payload = Marshalls.raw_to_base64(JSON.stringify(pages[page], "", true, false).to_utf8_buffer())
			send()
			break

func _exit_tree() -> void:
	if socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		socket.close()
