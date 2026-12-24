"""Sewn rabbit and star floor cushions. Build offline with Blender 4.5."""
from __future__ import annotations

from math import atan2, cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import sys
from typing import Callable

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
from bedroom import V, smooth_solid, wire_tube

model.tints.update({
    "Cloud": "fff3df", "Cream": "fffaff", "Plum": "542e49", "Rose": "ea527f",
    "Blush": "ff99af", "Lining": "ffb8c5", "Thread": "cb8793", "Honey": "ffbe53",
    "Lemon": "ffdc77", "Ribbon": "b290ec", "PearlWhite": "ffffff",
})
BUNNY = "Bunny"
STAR = "Star"


def shell(group: str, dye: str, center: V, point: Callable[[float,float], V],
          n: int = 32, m: int = 18) -> None:
    pts: list[V] = []
    faces: list[tuple[int,...]] = []
    for j in range(m+1):
        t = -1.569 + 3.138*j/m
        for i in range(n):
            pts.append(point(t,tau*i/n))
            if j:
                u,v = j*n+i,j*n+(i+1)%n
                faces.append((u-n,v-n,v,u))
    faces.append(tuple(range(n)))
    faces.append(tuple(reversed(range(m*n,len(pts)))))
    smooth_solid(group,dye,center,pts,faces)


def oval(group: str, dye: str, center: V, size: V, roll: float = 0.,
         lean: float = 0., pear: float = 0.) -> None:
    def point(t: float, a: float) -> V:
        x = size[0]*cos(t)*cos(a)*(1-pear*sin(t))
        y = size[1]*sin(t)
        z = size[2]*cos(t)*sin(a)*(1-pear*sin(t))
        y,z = y*cos(lean)-z*sin(lean),y*sin(lean)+z*cos(lean)
        return (x*cos(roll)-y*sin(roll),max(-center[1],x*sin(roll)+y*cos(roll)),z)
    shell(group,dye,center,point,40 if size[0]>.08 else 20,24 if size[0]>.08 else 12)


def ear(side: int) -> None:
    # One ear curves over the head. The inset follows the same sewn profile.
    def pos(t: float, a: float, pad: float = 0.) -> V:
        u = (sin(t)+1)*.5
        bend = u*u if side>0 else 0.
        x = side*(.067+.057*u+.039*bend)
        y = .365+.225*u-.125*bend
        z = -.024+.01*u+.094*bend
        return (x+.053*cos(t)*cos(a),y-.029*bend*sin(a)*cos(t),
                z+(.041+pad)*cos(t)*sin(a))
    shell(BUNNY,"Cloud",(0.,0.,0.),pos)
    pts: list[V] = []
    faces: list[tuple[int,...]] = []
    for j in range(27):
        t = -1.29+2.34*j/26
        for i in range(17):
            span = .615*cos(t*.94)
            pts.append(pos(t,pi*.5+span*(i/8-1),.002))
            k = j*17+i
            if i and j:
                faces.append((k-18,k-17,k,k-1))
    smooth_solid(BUNNY,"Lining",(0.,0.,0.),pts,faces)
    wire_tube(BUNNY,"Cloud",[pts[j*17] for j in range(27)],.002)
    wire_tube(BUNNY,"Cloud",[pts[j*17+16] for j in range(27)],.002)


def bunny() -> None:
    oval(BUNNY,"Cloud",(0.,.139,0.),(.148,.158,.119),pear=.19)
    oval(BUNNY,"Cream",(0.,.124,.068),(.099,.105,.061))
    oval(BUNNY,"Cream",(-.12,.081,-.079),(.063,.063,.06))
    for s in (-1,1):
        ear(s)
        oval(BUNNY,"Cloud",(s*.124,.072,.091),(.077,.08,.093),-s*.35)
        oval(BUNNY,"Lining",(s*.124,.062,.172),(.045,.037,.014),-s*.35)
        for i in (-1,0,1):
            oval(BUNNY,"Blush",(s*.124+.02*i,.105-.006*abs(i),.171-.004*abs(i)),(.009,.011,.006))
        oval(BUNNY,"Cloud",(s*.124,.169,.084),(.052,.089,.059),-s*.43,-.33)
    oval(BUNNY,"Cloud",(0.,.313,.007),(.189,.134,.147),pear=.094)
    for s in (-1,1):
        oval(BUNNY,"Blush",(s*.109,.278,.121),(.033,.017,.011),-s*.13)
        oval(BUNNY,"Plum",(s*.072,.315,.143),(.017,.023,.01),s*.08)
        oval(BUNNY,"PearlWhite",(s*.072-.005,.324,.152),(.006,.007,.003))
        oval(BUNNY,"Lining",(s*.072+.004,.303,.152),(.003,.003,.002))
        wire_tube(BUNNY,"Plum",[(0.,.289,.152),(s*.007,.282,.151),(s*.015,.280,.150),
                                (s*.022,.285,.149)],.0024)
    oval(BUNNY,"Rose",(0.,.296,.155),(.013,.009,.007))
    # Pinched bow with trailing satin tails and a gold centre button.
    for s in (-1,1):
        oval(BUNNY,"Ribbon",(s*.030,.162,.137),(.019,.048,.009),s*.54)
        oval(BUNNY,"Rose",(s*.036,.205,.145),(.039,.030,.021),s*.25)
        oval(BUNNY,"Blush",(s*.039,.212,.156),(.031,.019,.014),s*.25)
        oval(BUNNY,"Rose",(s*.034,.204,.167),(.022,.005,.004),s*.18)
    oval(BUNNY,"Lemon",(0.,.205,.167),(.021,.021,.016))
    oval(BUNNY,"Cream",(-.006,.211,.182),(.006,.006,.003))
    for side in (-1,1):
        for i in range(12):
            a = -.55+.097*i
            wire_tube(BUNNY,"Thread",[(side*.189*cos(t)*(1-.094*sin(t)),
                                       .313+.134*sin(t),.008) for t in (a,a+.045)],.0012)


def star() -> None:
    # Two stuffed panels meet in a scalloped, corded side seam.
    def point(t: float, a: float) -> V:
        r = (.15+.033*cos(5*a))*cos(t)
        return (r*sin(a),max(.0045,.155+r*cos(a)),.084*sin(t))
    shell(STAR,"Lemon",(0.,0.,0.),point,100,34)
    wire_tube(STAR,"Honey",[point(0.,tau*j/125) for j in range(126)],.0045)
    def stitch(x: float, y: float) -> V:
        # Lay each stitch on the convex star panel, including the lashes.
        r = .15+.033*cos(5*atan2(x,y-.155))
        return (x,y,.084*sqrt(1-(x*x+(y-.155)**2)/(r*r))+.0006)
    for s in (-1,1):
        oval(STAR,"Blush",(s*.068,.136,.074),(.021,.011,.009))
        wire_tube(STAR,"Plum",[stitch(s*(.041+.017*cos(t)),.17-.012*sin(t))
                              for t in [pi*(.06+.88*j/12) for j in range(13)]],.0033)
    wire_tube(STAR,"Rose",[stitch(.011*cos(t),.15-.007*sin(t))
                           for t in [pi*(.06+.88*j/10) for j in range(11)]],.0029)


def dye_and_shade(group: str) -> None:
    # Bake small contact shadows in vertex dye so the piles darken under
    # the ribbon, ears, tail and seams even in the compatibility renderer.
    bodies = model.groups[group]
    points: list[Vector] = []
    faces: list[tuple[int,...]] = []
    for obj in bodies:
        start = len(points)
        points.extend(v.co.copy() for v in obj.data.vertices)
        faces.extend(tuple(i+start for i in p.vertices) for p in obj.data.polygons)
    tree = BVHTree.FromPolygons(points,faces,all_triangles=True)
    rays: list[Vector] = []
    for i in range(24):
        y = 1-(i+.5)/12
        r = sqrt(1-y*y)
        rays.append(Vector((r*cos(2.39996*i),r*sin(2.39996*i),y)))
    for obj in bodies:
        mesh = obj.data
        base = mesh.materials[0].diffuse_color
        dye = mesh.color_attributes.new(name="Dye",type="FLOAT_COLOR",domain="POINT")
        shade: list[float] = []
        for v in mesh.vertices:
            n = v.normal
            start_pos = v.co+n*.0005
            occlusion = 0.
            for ray in rays:
                weight = ray.dot(n)
                if weight>.04:
                    distance = tree.ray_cast(start_pos,ray,.066)[3]
                    if distance is not None:
                        occlusion += weight*exp(-distance/.039)
            shade.append(max(.29,1.-occlusion*.116))
        neighbors: list[list[int]] = [[] for _ in shade]
        for edge in mesh.edges:
            a,b = edge.vertices
            neighbors[a].append(b)
            neighbors[b].append(a)
        for v in mesh.vertices:
            near = neighbors[v.index]
            tone = .44*shade[v.index]+.56*sum(shade[k] for k in near)/len(near)
            dye.data[v.index].color = (base[0]*tone,base[1]*tone,base[2]*tone,1.)
        mesh.materials[0] = model.material("PearlWhite")


def build() -> None:
    bunny()
    star()
    for group in (BUNNY,STAR):
        dye_and_shade(group)
    mat = model.material("PearlWhite")
    nodes = mat.node_tree.nodes
    color = nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Dye"
    mat.node_tree.links.new(color.outputs[0],nodes["Principled BSDF"].inputs["Base Color"])
    model.finish("FloorFriends")


if __name__=="__main__":
    build()
