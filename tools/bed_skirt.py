"""Quilted topper, piping and a gathered, double-layered valance."""
from __future__ import annotations

from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import sys
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
from floor_friends import V, dye_and_shade, model, oval, wire_tube

model.tints.update({"Lilac":"bf9aff", "Taffy":"ffadc8", "Ivory":"fff4da",
                    "Puff":"ffe1ef", "Cherry":"ed759f", "Sheet":"fff9f5"})
GROUP = "Valance"


def cloth(group: str, dye: str, m: int, n: int, point: Callable[[float,float], V]) -> None:
    grid = [point(i/m,j/n) for j in range(n+1) for i in range(m+1)]
    faces: list[tuple[int,...]] = []
    for j in range(n):
        for i in range(m):
            a = j*(m+1)+i
            faces.append((a,a+m+1,a+m+2,a+1))
    model.smooth_solid(group,dye,(0.,0.,0.),grid,faces)


def topper(u: float, v: float) -> V:
    x,z = (u-.5)*1.392, (v-.5)*2.024
    dx,dz = max(abs(x)-.623,0.),max(abs(z)-.939,0.)
    ratio = sqrt(dx*dx+dz*dz)
    if ratio>.073:
        x -= (1-.073/ratio)*dx*(1 if x>0 else -1)
        z -= (1-.073/ratio)*dz*(1 if z>0 else -1)
    border = min(u,1.-u,v,1.-v)
    loft = abs(sin(pi*(x+z)/.165)*sin(pi*(x-z)/.165))**.63
    y = .534+.0058*loft-.063*(1.-sqrt(max(0.,1.-(min(ratio,.073)/.073)**2)))
    return x,y-.018*exp(-border*240),z


def ruffle(edge: int) -> None:
    waves = 10 if edge else 7
    def along(u: float, y: float, out: float) -> V:
        if edge:
            return edge*(.733+out),y,(u-.5)*2.095
        return (u-.5)*1.48,y,1.049+out

    for layer in range(2):
        def hem(u: float, v: float) -> V:
            t = u*tau*waves
            length = (.174 if layer==0 else .126)+.021*cos(t)+.003*sin(t*7.)
            out = .004+layer*.018+.023*v**1.6
            out += (.003+.011*v)*cos(t*3+.7*sin(t))+.004*v*sin(t*5+.65*v)
            return along(u,.268-length*v,out)
        cloth(GROUP,"Ivory" if layer==0 else "Taffy",waves*32,10,hem)
        for portion in (.89,1.):
            wire_tube(GROUP,"Puff" if portion==1. else "Cherry",
                      [hem(i/(waves*32),portion) for i in range(waves*32+1)],.0033,7)
    for y,dye,d in [(.263,"Lilac",.014),(.268,"Ivory",.004)]:
        wire_tube(GROUP,dye,[along(i/12,y,.019 if d>.01 else .032) for i in range(13)],d,10)
    for j in range(1,waves,2):
        x,y,z = along((j+.5)/waves,.217,.041)
        for s in [-1,1]:
            oval(GROUP,"Lilac",(x if edge else x+s*.027,y,z+s*.027 if edge else z),
                 (.015,.022,.031) if edge else (.031,.022,.015),.18*s)
        oval(GROUP,"Honey",(x+edge*.013,y,z+(.013 if not edge else 0.)),(.015,.015,.015))


def build() -> None:
    cloth("Topper","Sheet",144,214,topper)
    for edge in (-1,0,1):
        ruffle(edge)
    dye_and_shade(GROUP)
    mat = model.material("PearlWhite")
    node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Dye"
    mat.node_tree.links.new(node.outputs[0],mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    model.finish("BedSkirt")


if __name__=="__main__":
    build()
