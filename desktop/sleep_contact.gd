extends RefCounted
## The upper envelope raises the duvet. The lower envelope compresses
## the sheet and pillow. Project just the neighbouring texels of each
## support into the bed frame so a roll also moves the pressure shadows.
const Linen = preload("res://bed_linen.gd")
const Pull = preload("res://duvet_pull.gd")
const N: int = 45
const STEP: float = .05
const MID: int = 22
const TOP: float = .537
var field: Image = Image.create(N,N,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var covers: Array[ShaderMaterial] = []
var height: PackedFloat32Array = PackedFloat32Array()
var minimum: PackedFloat32Array = PackedFloat32Array()
var velocity: PackedFloat32Array = PackedFloat32Array()
var falling: bool = false
var shadow: PackedFloat32Array = PackedFloat32Array()
var pressure: PackedFloat32Array = PackedFloat32Array()
var opening: float = 0.
var last: PackedVector3Array
var warmth: float = 0.
var skirt: bool = false

func begin(bed: Linen) -> void:
	height.resize(N*N)
	minimum.resize(N*N)
	velocity.resize(N*N)
	height.fill(.0)
	velocity.fill(.0)
	falling = false
	shadow.resize(N*N)
	pressure.resize(N*N)
	field.fill(Color(0.,0.,0.,0.))
	texture = ImageTexture.create_from_image(field)
	for id: String in ["Mattress","Pillow","Duvet"]:
		for mat: ShaderMaterial in bed.surfaces[id]:
			covers.append(mat)
			mat.set_shader_parameter("sleeper",texture)
			mat.set_shader_parameter("in_use",true)
	opening = 0.
	warmth = 0.
	last.clear()

func finish(bed: Linen) -> void:
	for mat: ShaderMaterial in covers:
		mat.set_shader_parameter("in_use",false)
		mat.set_shader_parameter("bed_load",Vector3.ZERO)
		if mat in bed.surfaces["Mattress"]:
			mat.set_shader_parameter("turnback",bed.blanket.last_fold)
	covers.clear()

func support(p: Vector3, radius: float, weight: float, under: float, underside: float = -1.) -> void:
	var at: Vector2 = Vector2(p.x,p.z)/STEP+Vector2.ONE*MID
	var footprint: float = (radius+.084)/STEP
	# The safety margin above a sleeve or ankle is empty space below it.
	# Press the topper only as far as the actual load-bearing surface.
	var lower: float = radius if underside<0. else underside
	var depth: float = clampf(TOP+lower-p.y,0.,.046)*weight
	var tint: float = weight*(1.-smoothstep(.01,.24,p.y-radius-.53))
	for j: int in range(maxi(0,floori(at.y-footprint)),mini(N,ceili(at.y+footprint)+1)):
		var dz: float = j-at.y
		for i: int in range(maxi(0,floori(at.x-footprint)),mini(N,ceili(at.x+footprint)+1)):
			var dx: float = i-at.x
			var d: float = sqrt(dx*dx+dz*dz)*STEP
			var k: int = j*N+i
			# Preserve the round crown, but let the cloth drop down the
			# sides. A small allowance covers interpolation across samples.
			if d<radius+.057:
				var radial: float = maxf(0.,d-maxf(.015,.060-radius))
				var shell: float = p.y+sqrt(maxf(0.,radius*radius-radial*radial))+.006
				var blend: float = 1.-smoothstep(maxf(.05,radius*.83),radius+.057,d)
				minimum[k] = maxf(minimum[k],(shell-TOP)*under*blend)
			shadow[k] = maxf(shadow[k],tint*(1.-smoothstep(radius*.32,radius+.063,d)))
			pressure[k] = maxf(pressure[k],depth*(1.-smoothstep(radius*.22,radius+.084,d)))

func span(a: Vector3, b: Vector3, r1: float, r2: float, weight: float, under: float = 1., contact: Vector2 = Vector2(-1.,-1.)) -> void:
	var count: int = maxi(1,ceili(a.distance_to(b)/.060))
	for i: int in count+1:
		var t: float = float(i)/count
		support(a.lerp(b,t),lerpf(r1,r2,t),weight,under,lerpf(contact.x,contact.y,t))

# Displace the underside immediately on impact. After a shoulder or knee
# moves away, gravity lowers the freed patch. Local bending resistance
# rounds the edges without forcing the whole knitted panel into an arch.
func settle(dt: float) -> void:
	falling = false
	var step: float = minf(.05,dt)
	for j: int in N:
		for i: int in N:
			var k: int = j*N+i
			var floor_y: float = minimum[k]
			if i>0 and i<N-1 and j>0 and j<N-1:
				var average: float = (minimum[k-1]+minimum[k+1]+minimum[k-N]+minimum[k+N])*.25
				floor_y = maxf(floor_y,average-.009)
			if height[k]>floor_y:
				velocity[k] -= step*9.81
				height[k] = clampf(height[k]+velocity[k]*step,floor_y,floor_y+.048)
			else:
				height[k] = floor_y
			if height[k]-floor_y>.0001:
				falling = true
			else:
				velocity[k] = .0
			field.set_pixel(i,j,Color(height[k],shadow[k],pressure[k],minimum[k]))
	texture.update(field)

func apply(bed: Linen, p: PackedVector3Array, load: float, tilt: float, pull: Pull, dt: float) -> void:
	warmth = pull.current
	var state: Vector3 = Vector3(smoothstep(.0,1.,opening),warmth,load)
	# A partly raised binding can slip towards the feet to clear the
	# forearms as they come together. Leave a held or full cover alone.
	var wrists: Vector3 = (p[12]+p[19])*.5
	var together: float = 1.-smoothstep(.18,.39,p[12].distance_to(p[19]))
	var overlap: float = smoothstep(.74,.9,warmth)*(1.-smoothstep(.91,.995,warmth))
	var slip: float = together*overlap*tilt*(1.-maxf(pull.reach.x,pull.reach.y))
	var clearance: float = clampf(wrists.z+.163-(-.445+1.266*(1.-warmth)),.0,.13)
	for mat: ShaderMaterial in covers:
		mat.set_shader_parameter("bed_load",state)
		mat.set_shader_parameter("sleep_head",Vector4(p[5].x,p[5].z-.065,.076*tilt,tilt))
		mat.set_shader_parameter("cuff_slip",Vector2(wrists.x,slip*clearance))
	if load<=0. and last.is_empty():
		return
	var changed: bool = last.is_empty() or load<1.
	if not changed:
		for k: int in p.size():
			if last[k].distance_squared_to(p[k])>.000001:
				changed = true
				break
	if not changed:
		if falling:
			settle(dt)
		return
	last = p.duplicate() if load>0. else PackedVector3Array()
	minimum.fill(0.)
	pressure.fill(0.)
	shadow.fill(0.)
	# During the seated pivot the arms and upper body stay outside the
	# binding. The knees, calves and toes support it as they slide in.
	var inside: float = smoothstep(.52,.94,tilt)
	span(p[0],p[3],.144,.147,load,inside)
	if skirt:
		# The hem bridges the space between her knees. Carry the cover
		# over both the middle of the skirt and each outer pleat.
		var pivot: float = 1.-smoothstep(.18,.77,tilt)
		var axis: Vector3 = (p[14]-p[7]+p[13]-p[6]).normalized()
		var middle: Vector3 = (p[7]+p[14])*.5
		var along: Vector3 = ((p[8]+p[15])*.5-middle).normalized()
		for f: float in [-.4,.05,.5,.95,1.4]:
			var knee: Vector3 = p[7].lerp(p[14],f)
			var hem: Vector3 = middle+axis*((f-.5)*.25)+along*.075
			span(p[6].lerp(p[13],f),knee.lerp(hem,pivot),.148,.126+.017*pivot,load)
	span(p[10],p[17],.082,.082,load,inside)
	for i: int in 2:
		var k: int = 6+7*i
		span(p[k],p[k+1],.111,.078,load,1.,Vector2(.088,.053))
		var calf: Vector3 = p[k+1].lerp(p[k+2],.35)
		span(p[k+1],calf,.073,.068,load,1.,Vector2(.053,.063))
		span(calf,p[k+2],.068,.052,load,1.,Vector2(.063,.033))
		var toe: Vector3 = p[k+2].lerp(p[k+3],1.29)
		# Support the binding before the approaching toe crosses the edge.
		var edge: float = smoothstep(.46,.72,toe.x)*(1.-smoothstep(.85,1.22,toe.x))
		if edge>0. and toe.y>.52 and toe.z>-.56:
			var bridge: Vector3 = Vector3(.68,minf(.725,toe.y),toe.z)
			edge *= smoothstep(.52,.62,toe.y)*smoothstep(-.56,-.4,toe.z)
			support(bridge,.113,load,edge,.012)
		span(p[k+2],toe,.068,.051,load,1.,Vector2(.042,.044))
		# Phase in support from the palm as she lets go. A hand outside
		# the fold casts a shadow without lifting the entire comforter.
		var under: float = inside*(1.-smoothstep(.0,.42,pull.reach[i]))
		var wrist: Vector3 = p[k+6]
		var fingers: Vector3 = p[20+5*i+1]
		span(p[k+4],p[k+5],.079,.071,load,under,Vector2(.069,.054))
		span(p[k+5],wrist,.070,.056,load,under,Vector2(.054,.04))
		span(wrist,fingers,.049,.032,load,under,Vector2(.032,.009))
		for d: int in [0,2,3,4]:
			support(p[20+5*i+d],.027,load,under,.009)
		for d: int in [0,3,4]:
			support(p[30+5*i+d],.026,load,under,.012)
	if inside<1.:
		# Spread a moving contact along the sewn side binding. Limit the
		# slope in both directions so the edge cannot pinch between toes.
		var slope: float = lerpf(.066,.42,inside)
		for x: int in range(MID+10,MID+19):
			for z: int in range(MID-10,MID+14):
				var index: int = z*N+x
				minimum[index] = maxf(minimum[index],minimum[index-N]-slope)
			for z: int in range(MID+12,MID-11,-1):
				var index: int = z*N+x
				minimum[index] = maxf(minimum[index],minimum[index+N]-slope)
	settle(dt)
