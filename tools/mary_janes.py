"""Original Free3 footwear in metres, Blender 4.5."""
from pathlib import Path
from math import cos, sin, pi, copysign, exp
import sys
import bpy
from mathutils import Euler, Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).resolve().parents[1]/".local/world"
indoor = "--indoor" in sys.argv
mats: dict[str,bpy.types.Material] = {}
palette: list[tuple[str,str,float]] = [
    ("Petal","e68e9f",.38),("Cream","fff1d9",.65),("Berry","983f56",.46),
    ("Honey","dca251",.27),("Ribbon","ffbfcd",.48),
]
if indoor:
    palette = [
        ("Petal","ff78aa",.68),("Cream","fff8e9",.54),("Berry","e34f82",.69),
        ("Ribbon","ffc2d8",.72),("Piping","fff4f2",.48),("Butter","ffcb52",.34),
        ("Cocoa","602f49",.48),("Blush","ff7e8b",.66),("Leaf","89dec1",.55),
        ("Honey","dca251",.27),
    ]
for name,hexcode,rough in palette:
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    node=m.node_tree.nodes["Principled BSDF"]
    node.inputs["Base Color"].default_value=tuple((c/255)**2.2 for c in bytes.fromhex(hexcode))+(1.,)
    node.inputs["Roughness"].default_value=rough
    node.inputs["Metallic"].default_value=.7 if name=="Honey" else 0
    mats[name]=m

def power(x: float,n: float) -> float:
    return copysign(abs(x)**n,x)

def pos(x: float,y: float,z: float) -> tuple:
    return ((79+x)*.001,-z*.001,y*.001)

def tag(o: bpy.types.Object,mat: str) -> None:
    o.data.materials.append(mats[mat])
    for p in o.data.polygons:
        p.use_smooth=True

def loft(name: str,rows: list,mat: str,cap: bool=False) -> None:
    vertices,faces=[],[]
    n=80
    for j,(y,w,front,heel) in enumerate(rows):
        for i in range(n):
            t=2*pi*i/n
            z=(front+heel)*.5+(heel-front)*.5*power(sin(t),.78)
            x=w*power(cos(t),.84)*(1-.087*sin(t)+.034*cos(3*t))
            rise=max(0,(-z-82)/60)**2*6
            vertices.append(pos(x,y+rise,z))
            if j:
                k=j*n+i
                l=j*n+(i+1)%n
                faces.append((k-n,k,l,l-n))
    if cap:
        faces.extend([tuple(range(n)),tuple(reversed(range(len(vertices)-n,len(vertices))))])
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    o=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    tag(o,mat)
    sub=o.modifiers.new("Soft edges","SUBSURF")
    sub.levels=sub.render_levels=1

def bead(name: str,p: tuple,dims: tuple,mat: str,angle: float=0) -> None:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=pos(*p))
    o=bpy.context.object
    o.name=name
    o.scale=tuple(i*.001 for i in dims)
    o.rotation_euler.z=angle
    tag(o,mat)

def cord(points: list,width: float,mat: str) -> None:
    c=bpy.data.curves.new("Stitch","CURVE")
    c.dimensions="3D"
    c.bevel_depth=width*.001
    c.bevel_resolution=2
    line=c.splines.new("POLY")
    line.points.add(len(points)-1)
    for v,p in zip(line.points,points):
        v.co=(*pos(*p),1.)
    o=bpy.data.objects.new("Trim",c)
    bpy.context.collection.objects.link(o)
    c.materials.append(mats[mat])

def smiling_daisy() -> None:
    """Build a padded applique in the inclined plane of the strap, in mm."""
    slope = Euler((-.72,0.,0.)).to_matrix()
    centre = Vector(pos(0.,45.,-64.))

    def raised(label: str, material: str, x: float, y: float, lift: float,
               rx: float, ry: float, depth: float, angle: float=0.) -> None:
        point = centre+slope @ Vector((x,-y,lift))*.001
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,location=point)
        item = bpy.context.object
        item.name = label
        item.scale = (rx*.001,ry*.001,depth*.001)
        item.rotation_euler = (slope @ Euler((0.,0.,angle)).to_matrix()).to_euler()
        tag(item,material)

    for sign in (-1,1):
        raised("Mint leaf","Leaf",sign*19.,-6.,-.9,9.,4.6,3.7,sign*.56)
    for i in range(7):
        angle = 2.*pi*i/7.
        raised("Daisy petal","Cream",12.6*sin(angle),-12.6*cos(angle),.3,9.8,7.5,5.5,pi/2-angle)
    raised("Buttercup","Butter",0.,0.,5.,10.8,10.8,5.)
    for sign in (-1,1):
        raised("Eye","Cocoa",sign*4.,1.4,9.5,1.1,1.55,.63)
        raised("Eye glint","Cream",sign*4.-.26,1.93,10.1,.36,.39,.18)
        raised("Cheek","Blush",sign*6.3,-1.4,8.92,1.7,1.01,.46)
    smile: list[tuple[float,float,float]] = []
    for i in range(13):
        x = (i-6)*.37
        point = centre+slope @ Vector((x,3.05-.27*x*x,9.84))*.001
        smile.append((point.x*1000.-79.,point.z*1000.,-point.y*1000.))
    cord(smile,.49,"Cocoa")

loft("Rubber", [(-14,42,-137,82),(-14,45,-140,86),(-10,46,-141,87),(-7,45,-141,87)],"Berry",True)
loft("Welt",[(-10,45,-140,86),(-9,47,-142,88),(-3,47,-142,88),(-1,45,-141,86)],"Cream",True)
loft("Footbed",[(-3,46,-141,87),(-1,46,-140,87),(0,43,-139,85)],"Ribbon",True)
if indoor:
    # Contoured cork liner supporting the arch and cupping the heel.
    verts: list[tuple[float,float,float]]=[]
    faces: list[tuple[int,int,int,int]]=[]
    for j in range(81):
        # Continue the liner right around the heel instead of ending
        # with a straight cut across the rounded base.
        v=sin(pi*(j/80-.5))
        z=-26.8+108.3*v
        width=(41-2*sin(z*.023))*max(.000001,1-abs(v)**3.1)**.44
        for k in range(33):
            u=k/16-1
            rise=2.7+4.9*exp(-((z+2)/22)**2)+4.2*exp(-((z-72)/16)**2)
            rise+=4.25*(abs(u)**4*(1.-v**8)+v**8)+3.8*exp(-((z+122)/15)**2)
            verts.append(pos(width*u,rise,z))
            if j and k:
                a=j*33+k
                faces.append((a-34,a-1,a,a-33))
    liner=bpy.data.meshes.new("Anatomical liner")
    liner.from_pydata(verts,[],faces)
    pad=bpy.data.objects.new("Cushioned footbed",liner)
    bpy.context.collection.objects.link(pad)
    tag(pad,"Ribbon")
    foam=pad.modifiers.new("Cork","SOLIDIFY")
    foam.thickness=.005
    radius=pad.modifiers.new("Soft bound edge","SUBSURF")
    radius.levels=radius.render_levels=1
    def arch(j: int,f: float) -> tuple[float,float,float]:
        a=pi*j/40
        x=(42+1.4*sin(f*pi))*cos(a)
        z=-91+53*f+3*sin(a)
        crown=29.7+16*f+14*f*f
        return (x,4+(crown-4)*sin(a)**.62,z)
    # One continuous cushion follows the original inner arch. Piping
    # encloses the two open edges without changing the foot clearance.
    strap_verts: list[tuple[float,float,float]] = []
    strap_faces: list[tuple[int,int,int,int]] = []
    for i in range(25):
        f=i/24
        for j in range(41):
            x,y,z=arch(j,f)
            strap_verts.append(pos(x,y+1.6*sin(pi*f)*sin(pi*j/40),z))
            if i and j:
                k=len(strap_verts)-1
                strap_faces.append((k-42,k-1,k,k-41))
    vamp=bpy.data.meshes.new("Gingham")
    vamp.from_pydata(strap_verts,[],strap_faces)
    strap=bpy.data.objects.new("Quilted strap",vamp)
    bpy.context.collection.objects.link(strap)
    tag(strap,"Petal")
    piping=strap.modifiers.new("Padded cotton","SOLIDIFY")
    piping.thickness=.0036
    piping.offset=0.
    for edge in (0.,1.):
        cord([arch(j,edge) for j in range(41)],2.17,"Piping")
    smiling_daisy()
else:
    loft("Leather",[(-2,45,-140,86),(9,46,-141,87),(21,45,-140,86),(31,44,-134,86),(39,43,-110,85),(47,41,-79,84),(53,40,-61,84),(58,39,-50,83),(62,38,-44,82),(61,35,-40,80),(47,35,-45,79),(19,39,-66,80),(0,40,-80,81)],"Petal")
    loft("Collar",[(57,40,-52,84),(61,40,-47,84),(64,38,-44,83),(64,35,-40,80),(60,35,-40,80)],"Berry")
    for i in range(46):
        def stitch(t: float) -> tuple:
            return (46.3*power(cos(t),.84)*(1-.087*sin(t)+.034*cos(3*t)),10+6*max(0,-sin(t))**7,-27+114*power(sin(t),.78))
        cord([stitch(2*pi*(i+u)/46) for u in (0,.29,.58)],.85,"Cream")
    for i in range(12):
        cord([(41*cos(pi*j/36),48+36*sin(pi*j/36)**.75,-33+i*1.45) for j in range(37)],1.34,"Berry" if i in (0,11) else "Ribbon")
    bead("Clasp",(39,57,-20),(4,11,11),"Honey")
    bead("Pearl",(42,57,-20),(3,7,7),"Cream")
    for s in (-1,1):
        bead("Loop",(14*s,47,-77),(16,10,6),"Ribbon",s*.32)
        bead("Tail",(11*s,43,-89),(7,15,3),"Berry",s*.42)
    bead("Knot",(0,49,-77),(7,8,7),"Petal")
    bead("Button",(0,55,-77),(4,4,3),"Honey")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.convert(target="MESH")
bpy.ops.object.join()
shoe=bpy.context.object
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
shoe.name="RightShoe"
left=shoe.copy()
left.data=shoe.data.copy()
bpy.context.collection.objects.link(left)
left.name="LeftShoe"
for v in left.data.vertices:
    v.co.x*=-1
left.data.flip_normals()
name="Chappals" if indoor else "MaryJanes"
bpy.ops.wm.save_as_mainfile(filepath=str(out/(name+".blend")))
bpy.ops.export_scene.gltf(filepath=str(out/(name+".glb")),export_format="GLB",export_yup=True)
if indoor and "--pair-only" not in sys.argv:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    def board(p: tuple,d: tuple,mat: str) -> None:
        bpy.ops.mesh.primitive_cube_add(size=1,location=(p[0],-p[2],p[1]))
        o=bpy.context.object
        o.dimensions=(d[0],d[2],d[1])
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        edge=o.modifiers.new("Rounded edges","BEVEL")
        edge.width=.004
        edge.segments=4
        o.data.materials.append(mats[mat])
    wood=bpy.data.materials.new("Cedar")
    wood.diffuse_color=(.27,.115,.045,1)
    mats["Cedar"]=wood
    # Cantilever on the fixed jamb. Tray X is scaled by 1.58 in the room.
    board((.245,.931,-.323),(.070,.209,.028),"Cedar")
    board((.197,.962,-.185),(.145,.031,.273),"Cedar")
    board((.197,.984,-.185),(.145,.013,.273),"Honey")
    board((.239,.917,-.221),(.025,.063,.185),"Cedar")
    board((0,.009,0),(.394,.018,.324),"Cedar")
    for i in range(-7,8):
        board((i*.023,.021,0),(.018,.008,.285),"Honey")
    for side in (-1,1):
        board((side*.19,.031,0),(.014,.045,.324),"Cedar")
        board((0,.027,side*.155),(.37,.037,.014),"Cedar")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.context.object.name="ShoeTray"
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"ShoeTray.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"ShoeTray.glb"),export_format="GLB",export_yup=True)
