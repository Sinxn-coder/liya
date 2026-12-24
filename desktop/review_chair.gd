extends SceneTree

const Room = preload("res://bedroom.gd")
var room: Room
var elapsed: float = 0.

func _initialize() -> void:
	room = (load("res://main.tscn") as PackedScene).instantiate() as Room
	root.add_child.call_deferred(room)
	physics_frame.connect(advance)

func advance() -> void:
	if not room.is_node_ready():
		return
	if elapsed==0.:
		room.set_physics_process(false)
		room.command("chair")
	var rig: Room.RollingChair = room.corner.chair
	var dt: float = 1./Engine.physics_ticks_per_second
	var t: float = elapsed
	elapsed += dt
	rig.direction = Vector3.ZERO
	if t>.8 and t<2.3:
		rig.direction = Vector3(-.12,0.,-.55)
	if t>3.65 and t<4.88:
		rig.direction = Vector3(.44,0.,.07)
	if t>5.21 and t<6.5:
		rig.direction = Vector3(-.41,0.,.092)
	if t>7.55 and t<11.:
		room.adjust("lift",.4+.6*smoothstep(7.55,8.43,t))
		room.adjust("arms",.52+.48*smoothstep(8.36,9.0,t))
		room.adjust("tilt",smoothstep(9.,10.89,t))
	if t>12.38 and t<15.:
		room.adjust("tilt",1.-.72*smoothstep(12.38,13.6,t))
		room.adjust("arms",1.-.85*smoothstep(13.24,14.3,t))
		room.adjust("lift",1.-.67*smoothstep(13.35,14.44,t))
	if t>=14.6 and t<17.:
		room.adjust("turn",lerpf(.1085,.50,smoothstep(14.6,16.7,t)))
	if t<17.15 and elapsed>=17.15:
		room.command("ride")
	if t>=17.15 and t<19.6:
		room.adjust("tilt",.28*(1.-smoothstep(17.15,18.49,t)))
	if t<19.6 and elapsed>=19.6:
		room.command("ride")
	room.corner.advance(dt,room.viewer.global_position,room.RADIUS)
	room.chair_settings()
	var center: Vector3 = rig.global_position
	room.controls.visible = t<3.28 or t>7.2
	if t>=3.28 and t<=7.2:
		room.eye.position = center+Vector3(.454,.176,-.60)
		room.eye.look_at(center+Vector3(.128,.089,-.183))
		room.eye.fov = 32.
	else:
		if not room.riding:
			room.eye.fov = 46.
		room.angle_view = Vector2(lerpf(-2.56,-1.245,smoothstep(6.7,8.,t))-.46*smoothstep(12.3,16.,t),.288)
		room.update_view()
	if fmod(t,1.)>fmod(elapsed,1.):
		print("t=",roundi(t)," pos=",center," angle=",rig.angle," tilt=",rad_to_deg(rig.tilt)," blocked=",rig.blocked)
	if elapsed>=20.5:
		quit()
