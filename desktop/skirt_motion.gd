extends RefCounted
## A closed skirt in polar coordinates. Shell, trim and apron follow one
## displacement field with a pinned waist and a free hem.
const SECTORS: int = 32
const TIERS: int = 7
const COUNT: int = (TIERS+1)*SECTORS
const WAIST: float = 1.008
# Hem height and radius in bind space from tools/outfits.py, then relative
# stiffness and damping. Keep the two-layer bridal preset as the reference.
const CUTS: Dictionary[String,Vector4] = {
	"WeddingDress": Vector4(.068,.430,1.,1.),
	"KnitDress": Vector4(.552,.219,1.67,1.38),
	"Sundress": Vector4(.476,.272,.92,.93),
	"LilacDress": Vector4(.532,.273,1.14,1.04),
	"SwimDress": Vector4(.640,.239,.94,1.02),
	"StrawberryDress": Vector4(.516,.292,1.10,1.14),
	"StarryDress": Vector4(.391,.304,1.25,1.23)
}
var length: float = .94
var radius: float = .43
var stiffness: float = 1.
var damping: float = 1.
var field: Image = Image.create(SECTORS+1,TIERS+1,false,Image.FORMAT_RGBAF)
var texture: ImageTexture
var width: PackedFloat32Array = PackedFloat32Array()
var velocity: PackedFloat32Array = PackedFloat32Array()
var lag: PackedFloat32Array = PackedFloat32Array()
var speed: PackedFloat32Array = PackedFloat32Array()
var outward: PackedVector2Array = PackedVector2Array()
var air: float = 0.
var drift: float = 0.
var sway: float = 0.
var sway_speed: float = 0.
var cloth_height: float = 0.
var cloth_speed: float = 0.
var peak: float = 0.

func _init() -> void:
	width.resize(COUNT)
	velocity.resize(COUNT)
	lag.resize(TIERS+1)
	speed.resize(TIERS+1)
	for j: int in SECTORS:
		outward.append(Vector2.from_angle(TAU*j/SECTORS))
	field.fill(Color(0.,0.,0.,0.))
	texture = ImageTexture.create_from_image(field)

func reset() -> void:
	width.fill(0.)
	velocity.fill(0.)
	lag.fill(0.)
	speed.fill(0.)
	air = 0.
	drift = 0.
	sway = 0.
	sway_speed = 0.
	cloth_height = 0.
	cloth_speed = 0.
	peak = 0.
	field.fill(Color(0.,0.,0.,0.))
	texture.update(field)

func fit(key: String) -> void:
	var cut: Vector4 = CUTS[key]
	length = WAIST-cut.x
	radius = cut.y
	stiffness = cut.z
	damping = cut.w
	reset()

func side_seam(i: int, y: float, door: float) -> float:
	# Same hip flare as the sewn pattern in tools/outfits.py. Interpolate
	# the simulation at hand height instead of chasing each small pleat.
	var d: float = clampf((WAIST-y)/length,0.,1.)
	var x: float = .191+(radius-.191)*pow(d,1.36 if length>.8 else 1.18)
	var j: int = SECTORS/2 if i==0 else 0
	var k: int = mini(TIERS-1,floori(d*TIERS))
	x += lerpf(width[k*SECTORS+j],width[(k+1)*SECTORS+j],d*TIERS-k)
	return x-maxf(0.,x-.203)*.82*door

func bind_panel(key: String, surface: Array, material: ShaderMaterial) -> void:
	# Address the same column across UV seams, the trim and the overskirt.
	# A new pattern can be prepared while the previous skirt is still worn.
	var panel_length: float = WAIST-CUTS[key].x
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = PackedVector2Array()
	coords.resize(vertices.size())
	for i: int in vertices.size():
		var v: Vector3 = vertices[i]
		var u: float = atan2(v.z,v.x)/TAU
		var drop: float = clampf((WAIST-v.y)/panel_length,0.,1.)
		coords[i] = Vector2((fposmod(u,1.)*SECTORS+.5)/(SECTORS+1.),(drop*TIERS+.5)/(TIERS+1.))
	surface[Mesh.ARRAY_TEX_UV2] = coords
	material.set_shader_parameter("skirt",texture)
	material.set_shader_parameter("has_skirt",true)
	material.set_shader_parameter("skirt_length",panel_length)

func integrate(h: float, rate: float, shift: float, knees: Vector2) -> void:
	# Each tier carries angular momentum. The waistband accelerates first.
	# Gravity and resistance to shear slow the fabric when the hips stop.
	air = lerpf(air,rate,1.-exp(-h*7.))
	drift += h*air
	sway_speed += (87.*(shift-sway)-11.*sway_speed)*h
	sway += sway_speed*h
	speed[0] = rate
	for k: int in range(1,TIERS+1):
		var d: float = float(k)/TIERS
		var k_torsion: float = lerpf(118.,29.,d)*stiffness
		var pull: float = -lag[k]*k_torsion+(lag[k-1]-lag[k])*42.
		speed[k] += (pull+9.*damping*(speed[k-1]-speed[k])-speed[k]*3.25)*h
		speed[k] = clampf(speed[k],-4.6,4.6)
		lag[k] = clampf(lag[k]+(speed[k]-rate)*h,-.69,.69)
		var local_radius: float = lerpf(.15,radius-.03,d)
		var inertia: float = local_radius*minf(9.,speed[k]*speed[k])*smoothstep(.12,.95,d)
		var knee_band: float = exp(-pow((length*d-.526)/.17,2.))
		var slack: float = d*d*length*.165
		for j: int in SECTORS:
			var i: int = k*SECTORS+j
			var axis: Vector2 = outward[j]
			var a: float = TAU*j/SECTORS
			var lobe: float = .19*sin(3.*a+drift-2.*d)+.12*sin(5.*a-1.2*drift+d)
			var knee: float = maxf(0.,-axis.y)*maxf(0.,-axis.y)
			knee *= lerpf(knees.x,knees.y,smoothstep(-.37,.37,axis.x))*knee_band
			var tension: float = width[k*SECTORS+(j+1)%SECTORS]+width[k*SECTORS+(j+SECTORS-1)%SECTORS]-2.*width[i]
			var along: float = width[i-SECTORS]-width[i]
			if k<TIERS:
				along += width[i+SECTORS]-width[i]
			var force: float = inertia*(1.+lobe)+knee*57.+(sway-shift)*axis.x*32.*d
			# More tension as the folds open and the cloth runs out of slack.
			force += 35.*tension+20.*along-((52.-33.*d)*stiffness+625.*width[i]*width[i])*width[i]
			var stretch: float = maxf(0.,(width[i]/slack-.65)/.35)
			force -= d*d*3.9*stretch*stretch
			velocity[i] += h*(force-(10.-4.*d)*damping*velocity[i])
	for i: int in range(SECTORS,COUNT):
		var d: float = floorf(float(i)/SECTORS)/TIERS
		var limit: float = d*d*length*.165
		var trial: float = width[i]+h*velocity[i]
		width[i] = clampf(trial,-.027*d*length/.94,limit)
		if trial>limit or trial<-.027*d*length/.94:
			velocity[i] = 0.

func advance(dt: float, rate: float, shift: float, knees: Vector2, floor_y: float, body_height: float = 0.) -> void:
	var steps: int = maxi(1,ceili(dt*120.))
	var h: float = dt/steps
	for i: int in steps:
		integrate(h,clampf(rate,-5.,5.),shift,knees)
		cloth_speed += ((body_height-cloth_height)*248.*stiffness-22.*damping*cloth_speed)*h
		cloth_height += cloth_speed*h
	var bounce: float = clampf(cloth_height-body_height,-.022,.049)
	peak = 0.
	for j: int in SECTORS:
		var rise: float = 0.
		for k: int in range(1,TIERS+1):
			var i: int = k*SECTORS+j
			var d: float = float(k)/TIERS
			# Constant length along the panel. As its radius grows, the
			# vertical span must shrink, lifting the train off the rug.
			var down: float = length/TIERS
			var run: float = (.10+.29*d)*(radius-.16)/(.27*TIERS)
			var flared: float = run+width[i]-width[i-SECTORS]
			rise += down-sqrt(maxf(.001,down*down+run*run-flared*flared))
			var lift: float = maxf(rise+bounce*d*d,floor_y-(WAIST-length*d-.031))
			var twist: float = lag[k]*smoothstep(.09/length,.81,d)
			var flutter: float = (velocity[i]*.029+.004*air*sin(TAU*4.*j/SECTORS+drift))*d/damping
			var spread: float = maxf(0.,bounce)*d*d*.45
			var value: Color = Color(twist,width[i]+spread,lift,flutter)
			field.set_pixel(j,k,value)
			if j==0:
				field.set_pixel(SECTORS,k,value)
			peak = maxf(peak,width[i])
	texture.update(field)
