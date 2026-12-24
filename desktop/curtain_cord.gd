extends StaticBody3D
## Continuous beaded loop on the left jamb. Travel in metres follows the
## leading ring on the traverse rail. One run pays out as the other rises.
const X: float = -2.124
const Z: float = 1.658
const HIGH: float = 2.474
const LOW: float = 1.006
const R: float = .04
const SPAN: float = HIGH-LOW
const LENGTH: float = 2.*SPAN+TAU*R
const TRAVEL: float = (1.403-.48)*7.5/8.
const COUNT: int = 156
const CENTER = Vector3(X,(HIGH+LOW)*.5,Z)
var upper: Node3D
var lower: Node3D
var beads: MultiMesh
var braid: MultiMesh
var coverage: float = -1.
var extension: float = 0.
var grip: Vector3

func chain_mesh(shape: PrimitiveMesh, finish: ShaderMaterial) -> MultiMesh:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	shape.material = finish
	batch.mesh = shape
	batch.instance_count = COUNT
	node.multimesh = batch
	add_child(node)
	return batch

func install(model: Node3D, finishes: Dictionary[String,ShaderMaterial]) -> void:
	upper = model.get_node("Drive") as Node3D
	lower = model.get_node("Tensioner") as Node3D
	var pearl: SphereMesh = SphereMesh.new()
	pearl.radius = .0083
	pearl.height = .0166
	pearl.radial_segments = 10
	pearl.rings = 6
	beads = chain_mesh(pearl,finishes["PearlShell"])
	var link: CylinderMesh = CylinderMesh.new()
	link.top_radius = .0042
	link.bottom_radius = .0042
	link.height = .023
	link.radial_segments = 8
	link.rings = 0
	braid = chain_mesh(link,finishes["Metal"])
	# Pickable without taking walking space away from the sofa.
	collision_layer = 1<<14
	collision_mask = 0
	pose(0.)

func path(distance: float) -> Vector3:
	var s: float = fposmod(distance,LENGTH)
	if s<SPAN:
		return Vector3(X,HIGH-s,Z+R)
	s -= SPAN
	if s<PI*R:
		return Vector3(X,LOW-R*sin(s/R),Z+R*cos(s/R))
	s -= PI*R
	if s<SPAN:
		return Vector3(X,LOW+s,Z-R)
	s -= SPAN
	return Vector3(X,HIGH+R*sin(s/R),Z-R*cos(s/R))

func deflect(p: Vector3, side: float) -> Vector3:
	if (p.z-Z)*side>.0399 and p.y>LOW and p.y<HIGH:
		# Taut slopes on either side of a rounded finger contact.
		var segment: float = HIGH-grip.y if p.y>grip.y else grip.y-LOW
		var f: float = clampf((absf(p.y-grip.y)-.046)/maxf(.038,segment-.046),0.,1.)
		p.x += extension*(1.-f)*(.97+.03*cos(PI*f))
	return p

func pose(closed: float, side: float = 1., height: float = 1.48, pull: float = 0.) -> void:
	grip = Vector3(X+pull,height,Z+side*R)
	if is_equal_approx(coverage,closed) and extension==0. and pull==0.:
		return
	coverage = closed
	extension = pull
	var travel: float = coverage*TRAVEL
	upper.rotation.x = travel/R
	lower.rotation.x = travel/R
	var p: Vector3 = deflect(path(travel),side)
	for i: int in COUNT:
		var next: Vector3 = deflect(path(travel+LENGTH*(i+1)/COUNT),side)
		var axis: Basis = Basis(Quaternion(Vector3.UP,(next-p).normalized()))
		beads.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		braid.set_instance_transform(i,Transform3D(axis,(p+next)*.5))
		p = next
