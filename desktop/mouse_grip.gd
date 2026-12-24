extends RefCounted

var mouse: MeshInstance3D
var button := ShaderMaterial.new()
var pointer := Polygon2D.new()
var elapsed := -1.0
var next_use := 8
var clicks := 0
var contact_error := 0.0
var reach := 0.0
var down := 0.0
var first := Vector2(740,335)
var last := Vector2(70,184)
var at := Vector2(740,335)
var park: Vector3
var goal: Vector3

func setup(studio: Node3D, display: SubViewport) -> void:
	mouse = studio.find_child("Mouse",true,false) as MeshInstance3D
	if not mouse:
		return
	mouse.position = Vector3(1.68,.806,9.543)
	button.shader = preload("res://mouse_button.gdshader")
	for i: int in mouse.mesh.get_surface_count():
		var mat := mouse.mesh.surface_get_material(i) as StandardMaterial3D
		if mat.resource_name=="Pearl":
			button.set_shader_parameter("pearl",mat.albedo_color)
			mouse.set_surface_override_material(i,button)
	pointer.polygon = PackedVector2Array([Vector2.ZERO,Vector2(1,23),Vector2(7,17),Vector2(12,26),Vector2(16,24),Vector2(11,15),Vector2(20,15)])
	pointer.position = at
	display.add_child(pointer)

func release() -> void:
	elapsed = -1
	reach = 0
	down = 0
	button.set_shader_parameter("travel",0.0)

func advance(dt: float, strikes: int, display: SubViewport) -> bool:
	if not mouse:
		return false
	if elapsed<0:
		if strikes<next_use:
			return false
		next_use = strikes+24
		elapsed = 0
		park = mouse.position
		first = at
		last = Vector2(70,184) if clicks%2==0 else Vector2(466,112)
		goal = park+Vector3(first.x-last.x,0,first.y-last.y)*.000095
	elapsed += dt
	var t := elapsed
	reach = smoothstep(0,.84,t)*smoothstep(3.8,2.97,t)
	var slide := smoothstep(1.01,1.91,t)
	mouse.position = park.lerp(goal,slide)+Vector3(0,0,.008*sin(PI*slide))
	var delta := mouse.position-park
	at = first-Vector2(delta.x,delta.z)/.000095
	pointer.position = at
	down = smoothstep(2.09,2.20,t)*smoothstep(2.47,2.33,t)
	display.render_target_update_mode = SubViewport.UPDATE_ONCE
	if t>=3.8:
		release()
		return false
	return true

func grip(rig: Skeleton3D, motion: RefCounted) -> bool:
	var wrist: int = motion.bones[19]
	var start := rig.get_bone_global_pose(wrist)
	var center := mouse.global_position
	var arc := Vector3(0,.073,-.028)*sin(PI*reach)
	var target := center+Vector3(-.010,.0553,-.1025)
	var dest := start.origin.lerp(rig.to_local(target),reach)+rig.global_basis.inverse()*arc
	motion.solve(motion.bones[17],motion.bones[18],wrist,dest,Vector3(.72,-1,0),smoothstep(0,.33,reach))
	var basis := rig.global_basis.orthonormalized()
	var flat := basis.inverse()*Basis(Vector3.RIGHT,.075)*Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)
	motion.align_forearm(motion.bones[18],wrist,flat,reach)
	var hand := rig.get_bone_global_pose(wrist)
	hand.basis = start.basis.orthonormalized().slerp(flat,reach)
	preload("res://joint_rotation.gd").apply(rig,wrist,hand)
	var settle := smoothstep(.48,1,reach)
	var targets: Array[Vector3] = [
		Vector3(.013,.04325-.00083*down,.028),
		Vector3(-.009,.04224,.033),Vector3(-.031,.035,.026),
		Vector3(-.044,.034,.017),Vector3(.041,.031,-.035)]
	var names: Array[String] = ["Index","Middle","Ring","Little","Thumb"]
	for i: int in 5:
		var prefix := "J_Bip_R_"+names[i]
		var base := rig.find_bone(prefix+"1")
		var mid := rig.find_bone(prefix+"2")
		var tip := rig.find_bone(prefix+"3")
		var original: Array[Quaternion] = []
		for bone: int in [base,mid,tip]:
			original.append(rig.get_bone_pose_rotation(bone))
			rig.set_bone_pose_rotation(bone,rig.get_bone_rest(bone).basis.get_rotation_quaternion())
		var axis := (rig.get_bone_global_pose(tip).basis*rig.get_bone_rest(tip).basis.inverse()*rig.get_bone_rest(tip).origin).normalized()
		var goal_tip := rig.to_local(center+targets[i])
		motion.solve(base,mid,tip,goal_tip,basis.inverse()*Vector3.RIGHT if i==4 else Vector3.UP,1)
		var aim := Vector3(0,-.86,.51)
		if i==4:
			aim = Vector3(-.05,-.57,.82)
		motion.orient(tip,axis,basis.inverse()*aim,1)
		for j: int in 3:
			var bone: int = [base,mid,tip][j]
			rig.set_bone_pose_rotation(bone,original[j].slerp(rig.get_bone_pose_rotation(bone),settle))
		if i==0:
			contact_error = rig.get_bone_global_pose(tip).origin.distance_to(goal_tip)
	button.set_shader_parameter("travel",.00086*down if contact_error<.002 else 0.0)
	if down>.78 and contact_error<.002 and at.distance_to(last)<2 and clicks%2==int(last.x>200):
		clicks += 1
		print("Mouse click ",clicks," index target error ",contact_error)
		return true
	return false
