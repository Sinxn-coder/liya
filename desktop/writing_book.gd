extends Node3D
## A separate demonstration spread. Never read or modify the player's diary.
const Page = preload("res://diary_page.gd")
const Letter = preload("res://diary_letter.gd")
const SCALE: float = .00033
const W: float = 416.*SCALE
const H: float = 540.*SCALE
var letter: Letter = Letter.new()
var paper: ShaderMaterial = ShaderMaterial.new()
var view: SubViewport = SubViewport.new()
var hinge: Node3D = Node3D.new()
const CENTER: Vector3 = Vector3(.071,.755,0.)

func fit_cover(original: MeshInstance3D) -> void:
	# Keep the Blender kitten, ribbon and gilding on the outside of the moving cover.
	var cover: MeshInstance3D = original.duplicate() as MeshInstance3D
	for i: int in cover.mesh.get_surface_count():
		var mat: ShaderMaterial = cover.get_surface_override_material(i).duplicate() as ShaderMaterial
		mat.set_shader_parameter("cover_only",true)
		cover.set_surface_override_material(i,mat)
	hinge.add_child(cover)
	cover.transform = Transform3D(Basis(Vector3.BACK,PI),Vector3.ZERO)*Transform3D(Basis(Vector3.UP,PI),CENTER-hinge.position)

func open_to(fraction: float) -> void:
	hinge.rotation.z = (fraction-1.)*PI

func height(x: float) -> float:
	return .766+.0015*sin(PI*absf(x)/W)-.002*exp(-absf(x)/.007)

func nib() -> Vector3:
	var x: float = letter.point.x*SCALE
	return Vector3(x,height(x)+letter.lift,letter.point.y*SCALE-H*.5)

func layer(at: Vector3, extent: Vector3, shade: String) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = extent
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(shade)
	box.material = mat
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = box
	if at.x<0.:
		hinge.add_child(mesh)
		mesh.position = at-hinge.position
	else:
		add_child(mesh)
		mesh.position = at

func _ready() -> void:
	hinge.position.y = .766
	add_child(hinge)
	for side: float in [-1.,1.]:
		layer(Vector3(.071*side,.7566,0),Vector3(.142,.003,H+.009),"d37894")
		layer(Vector3(.071*side,.7584,0),Vector3(.141,.001,H+.007),"f8b7ca")
		for i: int in 7:
			var color: String = "edd6b8" if i%2 else "fff3da"
			layer(Vector3(side*(W*.5+.0028),.7594+i*.00091,0),Vector3(W-.005,.001,H-i*.00009),color)
	layer(Vector3(-.027,.761,.094),Vector3(.008,.0006,.033),"cf6789")
	for i: int in 3:
		layer(Vector3(W+.002,.761-i*.0005,-.061+i*.021),Vector3(.01,.0006,.015),["f49baa","a8d6ce","f5c570"][i])
	view.size = Vector2i(1664,1080)
	view.disable_3d = true
	view.gui_disable_input = true
	add_child(view)
	view.canvas_transform = Transform2D(0.,Vector2.ONE*2.,0.,Vector2.ZERO)
	for i: int in 2:
		var page: Page = Page.new()
		view.add_child(page)
		page.position.x = i*Page.SIZE.x
		page.set_tool(Page.PEN,0)
		var note: String = "Little things I love\n\n   •  Rain on the window\n   •  The first sip of tea\n   •  Stars before bedtime"
		page.fill(i+1,{"text":note if i==0 else "","ink":[],"date":Time.get_date_string_from_system(),"color":0})
		if i==1:
			page.add_child(letter)
			letter.compose(page.entry.get_line_height())
	paper.shader = preload("res://writing_paper.gdshader")
	paper.set_shader_parameter("pages",view.get_texture())
	make_sheet(0)
	make_sheet(48)

func make_sheet(start: int) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(start,start+48):
		for v: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var u: float = (i+v.x)/96.
			var x: float = (2.*u-1.)*W
			surface.set_uv(Vector2(u,v.y))
			surface.add_vertex(Vector3(x,height(x),(v.y-.5)*H))
	mesh.mesh = surface.commit()
	mesh.material_override = paper
	add_child(mesh)
	if start==0:
		mesh.reparent(hinge)

func update_ink(t: float, left: Vector3, right: Vector3) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE if t<=letter.duration+.1 else SubViewport.UPDATE_DISABLED
	paper.set_shader_parameter("support",Vector2(left.x,left.z))
	paper.set_shader_parameter("grip",Vector2(right.x,right.z))
	paper.set_shader_parameter("nib",nib())
