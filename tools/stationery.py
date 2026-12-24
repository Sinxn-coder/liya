"""Build the matching diary and pen. Dimensions here are in mm above the drawer felt."""
from __future__ import annotations

from math import cos, pi, sin
from pathlib import Path
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
from bedroom import V, box, turned
from gaming_corner import slab

model.tints.update({"Leather":"f784a7", "Binding":"bf416d", "Petal":"ffb9c9",
                    "Paper":"fff2d7", "Milk":"fffbef", "Ink":"552d48",
                    "Lilac":"bda1f7", "Ribbon":"9674ca", "Sun":"ffc84b",
                    "Honey":"f9b557", "Jewel":"f44375", "Foil":"ffdf93"})
Point = tuple[float, float]


def cutout(group: str, dye: str, height: float, thickness: float,
           path: list[Point], bevel: float = .12) -> None:
    """Extruded enamel or foil silhouette lying on the cover."""
    count = len(path)
    verts = [(x,y,z) for y in (height,height+thickness) for x,z in path]
    faces = [tuple(range(count)),tuple(range(count,2*count))]
    for i in range(count):
        j = (i+1)%count
        faces.append((i,j,j+count,i+count))
    model.solid(group,dye,(0.,0.,0.),verts,faces,bevel)


def oval(group: str, dye: str, x: float, z: float, h: float,
         rx: float, rz: float, depth: float, bevel: float = .18) -> None:
    path = [(x+rx*cos(i*pi/18),z+rz*sin(i*pi/18)) for i in range(36)]
    cutout(group,dye,h,depth,path,bevel)


def heart(x: float, z: float, h: float, width: float, dye: str) -> None:
    edge: list[Point] = []
    for i in range(48):
        a = i*pi/24
        y = 13*cos(a)-5*cos(2*a)-2*cos(3*a)-cos(4*a)
        edge.append((x+width*.5*sin(a)**3,z+width*y/32))
    cutout("Diary",dye,h,.72,edge,.17)


def star(x: float, z: float, h: float, size: float, points: int, dye: str) -> None:
    path = []
    for i in range(points*2):
        a = i*pi/points
        r = size*(1. if i%2==0 else (.51 if points==5 else .31))
        path.append((x+r*sin(a),z+r*cos(a)))
    cutout("Diary",dye,h,.78,path,.27)


def kitten(group: str, x: float, z: float, h: float, scale: float) -> None:
    """Shared kitten enamel on the book and on the pen clip."""
    def patch(dye: str, u: float, v: float, y: float, w: float, d: float, depth: float) -> None:
        oval(group,dye,x+u*scale,z+v*scale,h+y*scale,w*scale,d*scale,depth*scale,.16*scale)

    for side in (-1.,1.):
        for dye,size,level in (("Milk",1.,.04),("Petal",.62,1.18)):
            outline = [(x+side*(18.+a*size)*scale,z+(15.+b*size)*scale)
                       for a,b in [(-12.,-2.),(2.,11.),(4.,11.),(6.,9.),(8.,-10.),(-6.,-10.)]]
            cutout(group,dye,h+level*scale,1.23*scale,outline,.42*scale)
    patch("Milk",0.,0.,0.,27.,21.,2.65)
    for sign in (-1.,1.):
        patch("Petal",17.*sign,-5.,2.60,5.,2.7,.5)
        patch("Ink",11.*sign,.6,2.60,2.57,3.32,.66)
        patch("Milk",11.*sign+.76,1.93,3.18,.94,1.09,.48)
        for n in (-1,1):
            box(group,"Ink",(x+sign*24.*scale,h+2.86*scale,z+(n*2.-4.)*scale),
                (6.3*scale,.52*scale,1.04*scale),.22*scale)
        arc = [(x+sign*(3.+r*cos(a*pi/14))*scale,z-(2.9+r*sin(a*pi/14))*scale)
               for r,steps in ((3.63,range(15)),(2.37,range(14,-1,-1))) for a in steps]
        cutout(group,"Ink",h+2.6*scale,.66*scale,arc,.14*scale)
    patch("Ink",0.,-2.25,2.61,1.55,1.,.65)
    for i in range(5):
        angle = 2*pi*i/5
        patch("Jewel",18.+3.48*cos(angle),14.+3.48*sin(angle),2.57,2.62,2.62,1.18)
    patch("Sun",18.,14.,2.94,2.33,2.33,1.2)


def title() -> None:
    font = bpy.data.curves.new("Title","FONT")
    font.body = "Liya's Diary"
    font.align_x = "CENTER"
    font.align_y = "CENTER"
    font.size = 15.
    font.offset = .13
    font.extrude = .081
    font.resolution_u = 5
    obj = bpy.data.objects.new("Title",font)
    bpy.context.collection.objects.link(obj)
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.curves.remove(font)
    for v in mesh.vertices:
        v.co = model.coords((1.-v.co.x,21.86+v.co.z,53.+v.co.y))
    mesh.uv_layers.new(name="Grain")
    obj = bpy.data.objects.new("Diary",mesh)
    obj.data.materials.append(model.material("Ink"))
    bpy.context.collection.objects.link(obj)
    model.groups["Diary"].append(obj)


def diary() -> None:
    g = "Diary"
    # Rounded boards with overhang, bound page signatures and a reinforced spine.
    for y in (1.6,19.6):
        slab(g,"Leather",(0.,y,0.),(142.,3.2,184.),10.,1.26)
    slab(g,"Binding",(66.,10.6,0.),(10.,21.,183.8),4.9,2.5)
    slab(g,"Petal",(62.,21.15,0.),(2.8,.59,179.),1.34,.26)
    for i in range(8):
        slab(g,"Paper",(-1.,4.125+1.85*i,0.),(134.+(i%3)*.27,1.85,178.+(i%2)*.58),7.,.19)
    for i,dye in enumerate(("Sun","Lilac","Jewel")):
        slab(g,dye,(-69.,7.+i*3.,38.-i*20.),(12.,.55,16.),2.,.21)
    # Padded title label, five-point star and little paws.
    slab(g,"Foil",(1.,21.31,53.),(93.,.37,26.),12.9,.17)
    slab(g,"Milk",(1.,21.58,53.),(90.,.37,23.),11.4,.17)
    title()
    oval(g,"Petal",1.,-12.,21.11,40.,40.,.86)
    kitten(g,1.,-2.,21.92,1.)
    oval(g,"Milk",1.,-25.,21.93,21.,21.,2.47,.65)
    star(1.,-31.,24.27,19.,5,"Honey")
    star(1.,-31.,24.98,16.2,5,"Sun")
    for side in [-1.,1.]:
        oval(g,"Milk",1.+side*15.,-25.,24.33,7.6,6.4,2.46,.85)
        for i in range(3):
            oval(g,"Petal",1.+side*15.+(i-1)*3.,-23.,26.75,.82,1.3,.39)
        star(1.+side*39.,16.,21.15,5.5,4,"Foil")
        star(1.+side*36.,-48.,21.15,6.7,4,"Foil")
        star(1.+side*24.,-63.,21.15,3.6,4,"Milk")
    heart(1.,-66.,21.14,13.,"Milk")
    # A woven closure with a heart-shaped slider and a folded satin ribbon at the foot.
    slab(g,"Ribbon",(-54.,21.69,0.),(8.9,1.10,185.),1.,.46)
    slab(g,"Lilac",(-54.,22.25,0.),(6.9,.35,184.8),1.,.15)
    for s in [-1.,1.]:
        box(g,"Ribbon",(-54.,11.,s*92.27),(8.9,21.95,1.44),.63)
    heart(-54.,-39.,22.32,19.,"Honey")
    heart(-54.,-39.,22.97,14.,"Jewel")
    cutout(g,"Jewel",9.9,.53,[(15.,-88.),(24.,-88.),(24.,-109.),(19.5,-105.),(15.,-109.)])

def pen() -> None:
    g = "Pen"
    # Turned ballpoint, fluted cushioned grip, two gold ferrules and a spring clip.
    def lathe(dye: str, sections: list[tuple[float,float]]) -> None:
        verts: list[V] = []
        faces: list[tuple[int,...]] = []
        n = 40
        for z,r in sections:
            for j in range(n):
                a = 2*pi*j/n
                k = len(verts)
                verts.append((r*cos(a),6.5+r*sin(a),z))
                if k>=n:
                    other = k-j+(j+1)%n
                    faces.append((k-n,k,other,other-n))
        faces.extend([tuple(range(n)),tuple(range(len(verts)-n,len(verts)))])
        model.solid(g,dye,(0.,0.,0.),verts,faces,0.)

    lathe("Steel",[(-75.,.29),(-73.,.68),(-69.,.94)])
    lathe("Honey",[(-70.,1.14),(-69.,1.72),(-61.,4.8),(-58.,5.5),(-56.,5.5)])
    lathe("Ribbon",[(-57.,5.42),(-56.,5.95),(-52.,6.4),(-27.,6.4),(-25.,5.96)])
    for i in range(8):
        turned(g,"Lilac",(0.,6.5,-51.+3.27*i),6.5,1.65,"z",.39,32)
    lathe("Lilac",[(-25.,5.74),(-22.,6.26),(48.,6.26),(57.,6.05),(61.,5.36)])
    for z in [-25.,-21.,54.,60.]:
        turned(g,"Honey",(0.,6.5,z),6.5,1.69,"z",.34,36)
    lathe("Petal",[(60.,5.33),(62.,5.64),(66.,5.4),(68.,4.1)])
    turned(g,"Honey",(0.,6.5,68.),4.8,2.7,"z",.65)
    turned(g,"Jewel",(0.,6.5,71.),3.72,5.4,"z",1.56)
    box(g,"Honey",(0.,13.3,53.),(4.,4.2,5.9),.93)
    slab(g,"Honey",(0.,15.,36.),(4.4,1.46,42.),2.13,.53)
    slab(g,"Petal",(0.,13.7,17.8),(3.8,2.6,4.8),1.8,.94)
    kitten(g,0.,46.,15.65,.44)
    for i in range(3):
        oval(g,"Foil",0.,-12.+7.*i,12.53,1.47,1.47,.48)


def place(group: str, origin: V, angle: float) -> None:
    shift = Matrix.Translation(model.coords(origin))
    transform = shift @ Matrix.Rotation(angle,4,"Z") @ Matrix.Scale(.001,4)
    for obj in model.groups[group]:
        mesh = obj.data
        mesh.transform(transform)
        if mesh.materials[0].name!="Ink":
            mesh.polygons.foreach_set("use_smooth",[True]*len(mesh.polygons))
            mesh.set_sharp_from_angle(angle=.81)
    model.ORIGINS[group] = origin


if __name__=="__main__":
    diary()
    pen()
    place("Diary",(.571,.5725,-.098),.0)
    place("Pen",(.437,.5725,-.115),-.18)
    model.finish("Stationery")
