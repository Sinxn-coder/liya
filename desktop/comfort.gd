extends Node3D
## Independent, in-room wall controls and the moving indoor unit.
const MODEL = preload("res://comfort.glb")
const FINISH = preload("res://comfort.gdshader")
const PANEL = Vector3(.035,1.06,-2.58)
const UNIT = Vector3(1.058,2.405,-2.484)
var plate: StaticBody3D = StaticBody3D.new()
var unit: StaticBody3D = StaticBody3D.new()
var lamp_key: Node3D
var air_key: Node3D
var vane: Node3D
var display: Node3D
const Cord = preload("res://curtain_cord.gd")
var cord: Cord = Cord.new()
var running: bool = false
var powered: bool = false
var opening: float = 0.
var breeze: float = 0.
var cycle: float = 0.
var finishes: Dictionary[String,ShaderMaterial] = {}

func _ready() -> void:
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	lamp_key = model.get_node("LampKey") as Node3D
	air_key = model.get_node("AirKey") as Node3D
	vane = model.get_node("Deflector") as Node3D
	display = model.get_node("Readout") as Node3D
	display.hide()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i: int in part.mesh.get_surface_count():
			var source: StandardMaterial3D = part.mesh.surface_get_material(i) as StandardMaterial3D
			var key: String = source.resource_name
			if not finishes.has(key):
				var mat: ShaderMaterial = ShaderMaterial.new()
				mat.shader = FINISH
				var tint: Color = source.albedo_color
				mat.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
				mat.set_shader_parameter("trim",key=="Metal")
				mat.set_shader_parameter("lamp_indicator",key=="Locator")
				mat.set_shader_parameter("air_indicator",key=="Chill")
				mat.set_shader_parameter("digits",key=="DisplayLED")
				finishes[key] = mat
			part.set_surface_override_material(i,finishes[key])
	plate.name = "BedsideSwitch"
	unit.name = "SplitAC"
	add_child(plate)
	add_child(unit)
	plate.position = PANEL
	unit.position = UNIT
	cord.name = "CurtainCord"
	add_child(cord)
	cord.install(model,finishes)

func toggle_air() -> void:
	running = not running
	display.visible = running
	finishes["Chill"].set_shader_parameter("running",running)

func advance(dt: float) -> void:
	lamp_key.rotation.x = move_toward(lamp_key.rotation.x,-.072 if powered else .072,dt*1.86)
	air_key.rotation.x = move_toward(air_key.rotation.x,-.072 if running else .072,dt*1.86)
	# Use the current angle on reversal. The fan builds pressure only after
	# the outlet opens. The slower stop leaves a brief current in the linen.
	opening = move_toward(opening,1. if running else 0.,dt*.79)
	var factor: float = smoothstep(.0,1.,opening)
	breeze = move_toward(breeze,smoothstep(.37,.92,opening),dt*(.65 if running else .46))
	cycle = fmod(cycle+dt*breeze*.74,TAU)
	vane.rotation.x = factor*(.95+.19*sin(cycle))
