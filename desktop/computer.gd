extends StaticBody3D

signal strike(index: int)
signal pointing
signal mouse_pressed(button: int)

const Screen = preload("res://desk_screen.gd")
const MODEL: PackedScene = preload("res://computer.glb")
const FINISH: Shader = preload("res://computer.gdshader")
const MOUSE: Vector3 = Vector3(-.413,.755,-.154)
const CURVE: Vector3 = Vector3(-.134,1.062,-.73)
const LEGENDS: Array[String] = [
	"Esc","1","2","3","4","5","6","7","8","9","0","-","=","Back","Del",
	"Tab","Q","W","E","R","T","Y","U","I","O","P","[","]","\\","Home",
	"Caps","A","S","D","F","G","H","J","K","L",";","'","Enter","PgUp",
	"Shift","Z","X","C","V","B","N","M",",",".","/","Shift","Up","PgDn",
	"Ctrl","Win","Alt","Space","Fn","Alt","Ctrl","Left","Down","Right"]
var screen: Screen = Screen.new()
var display: SubViewport = SubViewport.new()
var finishes: Dictionary[String, Material] = {}
var mouse: Node3D
var keyboard: Node3D
var keyboard_hit: CollisionShape3D
var mouse_hit: CollisionShape3D
var saved_mouse: Vector3
var shift: float = 0.
var wheel: Node3D
var buttons: Array[Node3D] = []
var clicks: Array[float] = [0.,0.]
var keys: Array[MeshInstance3D] = []
var rests: Array[float] = []
var timers: Dictionary[int,float] = {}
var fans: Array[Node3D] = []
var target: Vector3 = MOUSE
var tick: float = 0.
var capitals: bool = false
var shifted: bool = false
var operated: bool = false
var gripping: bool = false

func surface(base: BaseMaterial3D) -> Material:
	var id: String = base.resource_name
	if finishes.has(id):
		return finishes[id]
	if id in ["Display","Glass"]:
		var panel: StandardMaterial3D = StandardMaterial3D.new()
		panel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if id=="Display":
			panel.albedo_texture = display.get_texture()
			panel.cull_mode = BaseMaterial3D.CULL_DISABLED
			panel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		else:
			panel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			panel.albedo_color = Color("dec7ff44")
		finishes[id] = panel
	else:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = FINISH
		var tint: Color = base.albedo_color
		mat.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
		mat.set_shader_parameter("metal",id in ["Alloy","Champagne"])
		mat.set_shader_parameter("led",id in ["SoftLight","Aura"])
		mat.set_shader_parameter("felt",id=="Felt")
		mat.set_shader_parameter("legends",id=="Ink")
		mat.set_shader_parameter("mouse_palm",id=="MousePink")
		finishes[id] = mat
	return finishes[id]

func _ready() -> void:
	display.size = Vector2i(Screen.SIZE)
	display.disable_3d = true
	display.gui_disable_input = true
	display.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(display)
	display.add_child(screen)
	screen.update_clock()
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	for piece: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i: int in piece.mesh.get_surface_count():
			piece.set_surface_override_material(i,surface(piece.mesh.surface_get_material(i) as BaseMaterial3D))
	for i: int in LEGENDS.size():
		var key: MeshInstance3D = model.get_node("Key%02d"%i) as MeshInstance3D
		# Protect rounded cap edges and very fine legends from early simplification.
		key.lod_bias = 8.
		keys.append(key)
		rests.append(key.position.y)
	for i: int in 3:
		fans.append(model.get_node("Fan%d"%i) as Node3D)
	keyboard = model.get_node("Keyboard") as Node3D
	mouse = model.get_node("Mouse") as Node3D
	for id: String in ["Primary","Secondary","Wheel"]:
		var part: Node3D = model.get_node(id) as Node3D
		part.reparent(mouse)
		if id=="Wheel":
			wheel = part
		else:
			buttons.append(part)
	shadow()

func make_space(writing: bool) -> void:
	# Park both input devices with their picking volumes and mat shadows.
	var new_shift: float = .131 if writing else 0.
	if new_shift==shift:
		return
	if writing:
		saved_mouse = target
	target = Vector3(-.514,.755,-.080) if writing else saved_mouse
	mouse.position = target
	mouse_hit.position = Vector3(-.514,.772,-.080) if writing else Vector3(-.413,.772,-.154)
	for key: MeshInstance3D in keys:
		key.position.z += new_shift-shift
	keyboard.position.z += new_shift-shift
	keyboard_hit.position.z += new_shift-shift
	shift = new_shift
	(finishes["Felt"] as ShaderMaterial).set_shader_parameter("keyboard_shift",shift)
	shadow()

func shadow() -> void:
	var mat: ShaderMaterial = finishes["Felt"] as ShaderMaterial
	mat.set_shader_parameter("mouse_pos",Vector2(mouse.position.x,mouse.position.z))

func _process(dt: float) -> void:
	screen.tick(dt)
	tick += dt
	if tick>=1.:
		tick = 0.
		screen.update_clock()
	for i: int in fans.size():
		fans[i].rotate_z(-dt*(5.3+.13*i))
	if (not operated or gripping) and not mouse.position.is_equal_approx(target):
		var move: Vector3 = (target-mouse.position)*(1.-exp(-dt*21.))
		mouse.position += move.limit_length(.44*dt) if operated else move
		shadow()
	for i: int in 2:
		clicks[i] = maxf(0.,clicks[i]-dt)
		buttons[i].rotation.x = move_toward(buttons[i].rotation.x,.032 if clicks[i]>0. else 0.,dt*.95)
	for i: int in timers.keys():
		timers[i] -= dt
		var goal: float = rests[i]-(.00345 if timers[i]>0. else 0.)
		keys[i].position.y = move_toward(keys[i].position.y,goal,dt*.093)
		if timers[i]<=0. and is_equal_approx(keys[i].position.y,rests[i]):
			timers.erase(i)

func press(index: int) -> void:
	if operated:
		strike.emit(index)
	else:
		timers[index] = .10

func type_key(event: InputEventKey) -> void:
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return
	var id: String = OS.get_keycode_string(event.keycode)
	match event.keycode:
		KEY_BACKSPACE: id = "Back"
		KEY_KP_ENTER: id = "Enter"
		KEY_DELETE: id = "Del"
		KEY_CAPSLOCK: id = "Caps"
		KEY_PAGEUP: id = "PgUp"
		KEY_PAGEDOWN: id = "PgDn"
	var key: int = LEGENDS.find(id)
	if key<0 and event.unicode>=32:
		key = LEGENDS.find(String.chr(event.unicode).to_upper())
	if key>=0:
		press(key)
	if id=="Enter":
		screen.edit("\n")
	elif id=="Back":
		screen.edit("\b")
	elif event.unicode>=32 and event.unicode!=127:
		screen.edit(String.chr(event.unicode))

func tap_key(i: int) -> void:
	press(i)
	var id: String = LEGENDS[i]
	match id:
		"Esc","Home":
			screen.writing = false
			screen.refresh()
		"Space": screen.edit(" ")
		"Enter": screen.edit("\n")
		"Back": screen.edit("\b")
		"Caps": capitals = not capitals
		"Shift": shifted = not shifted
		_:
			if id.length()==1:
				screen.edit(id if capitals!=shifted else id.to_lower())
				shifted = false

# Use the same cylindrical parameterization as tools/computer.py, even near the curved ends.
func screen_uv(origin: Vector3, ray: Vector3) -> Vector2:
	var offset: Vector3 = origin-CURVE
	var a: float = ray.x*ray.x+ray.z*ray.z
	var b: float = offset.x*ray.x+offset.z*ray.z
	var c: float = offset.x*offset.x+offset.z*offset.z-.8988*.8988
	var disc: float = b*b-a*c
	if a<.00001 or disc<0.:
		return -Vector2.ONE
	var distance: float = (-b+sqrt(disc))/a
	if distance<=0.:
		return -Vector2.ONE
	var point: Vector3 = offset+ray*distance
	return Vector2(.5-atan2(point.x,point.z)*.90/.84,.5-point.y/.36)

func point_at(uv: Vector2) -> void:
	screen.point(uv)
	target = MOUSE+Vector3((.5-uv.x)*.126,0.,(.5-uv.y)*.093)
	pointing.emit()

func move_pointer(view: Camera3D, point: Vector2) -> void:
	var uv: Vector2 = screen_uv(to_local(view.global_position),view.project_ray_normal(point))
	if Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):
		point_at(uv)
	elif not operated:
		var window: Vector2 = point/view.get_viewport().get_visible_rect().size
		target = MOUSE+Vector3((.5-window.x)*.145,0.,(.5-window.y)*.117)

func press_button(index: int) -> void:
	if operated:
		mouse_pressed.emit(index)
	else:
		clicks[index] = .10

func click(view: Camera3D, point: Vector2) -> void:
	var origin: Vector3 = to_local(view.global_position)
	var ray: Vector3 = view.project_ray_normal(point)
	var uv: Vector2 = screen_uv(origin,ray)
	if Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):
		point_at(uv)
		press_button(0)
		screen.click(uv)
		return
	if ray.y>=-.001:
		return
	for i: int in keys.size():
		var key: MeshInstance3D = keys[i]
		var contact: Vector3 = origin+ray*((rests[i]+.005-origin.y)/ray.y)-key.position
		if absf(contact.z)<.009525 and absf(contact.x)<key.get_aabb().size.x*.5+.0008:
			tap_key(i)
			return
	press_button(0)
