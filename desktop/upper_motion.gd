extends RefCounted

const LABELS: Array[String] = ["Bow","Shrug","Open arms","Check wrist","Point ahead","Shoulder roll","Reach up","Explain","Look behind","Side stretch"]
var index: int = -1
var time: float = 0
var active: bool = false
var idle: float = 0
var subtle: int = 0
var studio: bool = false

# Layer the collar gesture over the current stance. Slipper contacts and
# navigation own the pelvis and legs at home, including during transitions.
func collar(rig: Skeleton3D, motion: RefCounted) -> void:
	var rows: Array = motion.tracks.studio.samples
	var frame: float = minf(time*30.,rows.size()-1.001)
	var a: Array = rows[int(frame)]
	var b: Array = rows[int(frame)+1]
	var amount: float = smoothstep(.1,1.3,time)*smoothstep(6.41,5.63,time)
	for slot: int in motion.bones.size():
		if slot==0 or slot in [6,7,8,9,13,14,15,16]:
			continue
		var k: int = 3+slot*4
		var start: Quaternion = Quaternion(a[k],a[k+1],a[k+2],a[k+3]).normalized()
		var end: Quaternion = Quaternion(b[k],b[k+1],b[k+2],b[k+3]).normalized()
		var id: int = motion.bones[slot]
		var target: Quaternion = start.slerp(end,frame-floorf(frame))
		rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id).slerp(target,amount))

func play(action: int) -> String:
	studio = false
	index = posmod(action,LABELS.size())
	time = 0
	idle = 0
	active = true
	return LABELS[index]

func update(dt: float, rig: Skeleton3D, motion: RefCounted, fingers: RefCounted, allowed: bool, automatic: bool) -> void:
	if not allowed or (studio and motion.state!="rest"):
		idle = 0
		active = false
		studio = false
		return
	if not active:
		idle += dt
	if not active and automatic:
		if subtle%4==0 and idle>2.1 and motion.state=="rest" and motion.tracks.has("studio"):
			idle = 0.
			time = 0.
			active = true
			studio = true
			subtle += 1
		elif idle>13.5:
			play([5,3,8][posmod(subtle-1,3)])
			subtle += 1
	if not active:
		return
	time += dt
	if studio:
		if time>=6.41:
			studio = false
			active = false
		else:
			collar(rig,motion)
		return
	if time>=2.92:
		active = false
		return
	var weight: float = smoothstep(0,.83,time)*smoothstep(2.92,2.04,time)
	var spine: float = smoothstep(0,.73,time)*smoothstep(2.83,1.96,time)
	var gaze: float = smoothstep(0,.5,time)*smoothstep(2.79,1.88,time)
	var beat: float = sin(time*5.1)
	var torso: Vector3
	var head: Vector3
	match index:
		0:
			torso.x = -.58
			head.x = -.18
		1:
			head.z = .14
		2:
			torso.x = .1
			head.x = .08
		3:
			torso = Vector3(-.12,.13,0)
			head = Vector3(-.36,.12,-.12)
		4:
			torso.y = .24
			head.y = -.14
		5:
			torso.x = -.08*beat
		6:
			torso.z = .13
			head.x = .38
		7:
			torso.y = .12*beat
			head.x = .065*beat
		8:
			torso.y = .61
			head.y = .79
		9:
			torso.z = -.39
			head.z = -.12
	for j: int in 3:
		var part: float = [.32,.38,.30][j]
		var id: int = motion.bones[1+j]
		rig.set_bone_pose_rotation(id,(rig.get_bone_pose_rotation(id)*Quaternion.from_euler(torso*part*spine)).normalized())
	for j: int in [4,5]:
		var id: int = motion.bones[j]
		rig.set_bone_pose_rotation(id,(rig.get_bone_pose_rotation(id)*Quaternion.from_euler(head*.5*gaze)).normalized())
	for i: int in 2:
		var s: float = -1 if i==0 else 1
		var slot: int = 12+7*i
		var shoulder: int = motion.bones[slot-2]
		var clavicle: int = rig.get_bone_parent(shoulder)
		var lift: float = .04
		var sweep: float = 0
		if index==1:
			lift = .3+.035*beat
		elif index==5:
			lift = .16+.16*beat
			sweep = .21*cos(time*5.1)
		elif index in [6,9] and i==0:
			lift = .36
		var rotation: Quaternion = Quaternion.from_euler(Vector3(0,s*sweep,s*lift)*weight)
		rig.set_bone_pose_rotation(clavicle,(rig.get_bone_pose_rotation(clavicle)*rotation).normalized())
		var start: Vector3 = rig.get_bone_global_pose(shoulder).origin
		var target: Vector3 = start+Vector3(s*.094,-.423,-.099)
		var direction: Vector3 = Vector3(.1*s,-1,-.1)
		var palm: Vector3 = Vector3(s,0,0)
		var shape: String = "relax"
		var pole: Vector3 = Vector3(s*.68,-1,.56)
		match index:
			0:
				target = start+Vector3(s*.079,-.418,.044)
			1,2,7:
				var spread: float = .372 if index==2 else .148
				var rise: float = -.083 if index==2 else -.16
				if index==7:
					rise += .086*beat*s
				target = start+Vector3(s*spread,rise,-.21)
				direction = Vector3(s*.52,.27,-1)
				palm = Vector3.DOWN
				shape = "open"
			3:
				target = rig.get_bone_global_pose(motion.bones[3]).origin+Vector3(.048*s,-.04+.036*s,-.268-.044*s)
				direction = Vector3(-s,-.14*s,-.18)
				palm = Vector3.UP*s
				shape = "point" if i==1 else "relax"
			4:
				if i==1:
					target = start+Vector3(.046,.006,-.426)
					direction = Vector3.FORWARD
					shape = "point"
			6,9:
				if i==0:
					target = start+Vector3(-.121,.387,-.123 if index==6 else -.04)
					direction = Vector3(.38,1,-.15)
					palm = Vector3.BACK
					shape = "open"
					pole = Vector3(-1,.03,.15)
		var wrist: int = motion.bones[slot]
		var from: Vector3 = rig.get_bone_global_pose(wrist).origin
		var arc: Vector3 = Vector3(s*(.29 if target.y>start.y+.2 else .065),.015,-.085)
		var path: Vector3 = from.lerp(target,weight)+arc*sin(PI*weight)
		motion.solve(shoulder,motion.bones[slot-1],wrist,path,pole,smoothstep(0,.62,weight))
		var x: Vector3 = direction.normalized()*s
		var y: Vector3 = palm.slide(x).normalized()
		var parent: Basis = rig.get_bone_global_pose(motion.bones[slot-1]).basis.orthonormalized()
		var desired: Quaternion = (parent.inverse()*Basis(x,y,x.cross(y))).get_rotation_quaternion()
		rig.set_bone_pose_rotation(wrist,rig.get_bone_pose_rotation(wrist).slerp(desired,weight))
		fingers.shape(i,shape,weight,dt)
