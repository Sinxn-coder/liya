extends BoneAttachment3D

var swing: Node3D
var last: Vector3
var speed: Vector3
var tilt: Vector2
var spin: Vector2

func finish(color: Color, metal: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = 0.24
	return material

func jewel(parent: Node3D,location: Vector3,dimensions: Vector3,material: Material,angle: float=0) -> void:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var stone: MeshInstance3D = MeshInstance3D.new()
	stone.mesh = mesh
	stone.material_override = material
	stone.position = location
	stone.scale = dimensions
	stone.rotation.z = angle
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(stone)

func _ready() -> void:
	bone_name = "J_Bip_C_Head"
	var clip: Node3D = Node3D.new()
	add_child(clip)
	clip.position = Vector3(-0.079,0.107,-0.081)
	clip.rotation.y = 0.62
	var gold: Material = finish(Color("efb866"),0.62)
	var enamel: Material = finish(Color("fbdfc4"),0.08)
	var jade: Material = finish(Color("16877d"),0.23)
	for i: int in 5:
		var a: float = TAU*i/5
		var center: Vector3 = Vector3(-sin(a),cos(a),0)*0.011
		jewel(clip,center,Vector3(0.015,0.023,0.005),gold,a)
		jewel(clip,center+Vector3.FORWARD*0.002,Vector3(0.012,0.020,0.005),enamel,a)
	jewel(clip,Vector3.FORWARD*0.005,Vector3.ONE*0.012,gold)
	jewel(clip,Vector3.FORWARD*0.009,Vector3.ONE*0.009,jade)
	swing = Node3D.new()
	clip.add_child(swing)
	swing.position = Vector3(-0.012,-0.012,0)
	jewel(swing,Vector3.DOWN*0.015,Vector3(0.0017,0.031,0.0017),gold)
	for i: int in 3:
		jewel(swing,Vector3.DOWN*(0.007+i*0.011),Vector3.ONE*0.0045,gold)
	jewel(swing,Vector3.DOWN*0.037,Vector3(0.008,0.015,0.008),jade)

func _physics_process(dt: float) -> void:
	var v: Vector3 = (global_position-last)/dt
	if not last.is_zero_approx():
		var push: Vector3 = global_basis.inverse()*(v-speed)
		spin += Vector2(push.z,-push.x).limit_length(0.45)*1.5
		spin -= (tilt*150+spin*9)*dt
		tilt = (tilt+spin*dt).limit_length(0.42)
		swing.rotation = Vector3(tilt.x,0,tilt.y)
	speed = v
	last = global_position
