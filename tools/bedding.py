"""Editable duvet and pillowcases, built after the room has been batched."""
from math import cos, sin, pi, exp, sqrt
from typing import TYPE_CHECKING
import bpy
if TYPE_CHECKING:
    from tools.interior import material, loc, mesh, mats, power, cord
    from tools.workspace import group

material("SeaMist","799e96",.94)
material("Sateen","f5e7cc",.89)
material("Binding","38615e",.83)
material("Honey","dda15d",.78)

def finish_linen(name: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects:
        if obj.name.split(".")[0] in ("SeaMist","Sateen","Binding","Honey"):
            obj.select_set(True)
    group(name)

def cushion(side: int) -> None:
    def point(a: float,b: float) -> tuple[float,float,float]:
        u,v = power(cos(a),.63),power(sin(a),.63)
        x,z = .504*u*power(cos(b),.84),.323*v*power(cos(b),.87)
        corners = abs(u*v)**5
        crease = .009*sin(38*u+v*6)*abs(v)**8+.007*sin(29*v-3*u)*abs(u)**8
        y = .162*sin(b)*(1-.34*corners*cos(b)**2)+.032*corners*cos(b)+1.42*crease*sin(4*b)*cos(b)**2
        y += .007*sin(13*a+side)*cos(b)**5
        y -= .014*exp(-((abs(b)-.18)/.08)**2)*sin(5*b)
        x *= 1+.024*sin(3*a+side)*cos(b)
        z *= 1+.026*cos(4*a+side)*cos(b)
        y -= .017*exp(-((x/.162)**2+(z/.14)**2))*max(0,sin(b))
        return loc(-3+.542*side+x+.093*side*z,.817+y+.146*z,9.924+z-.093*side*x)
    verts,faces = [],[]
    for j in range(45):
        for i in range(128):
            verts.append(point(pi*i/64,pi*(j/44-.5)))
            if j:
                a=(j-1)*128+i
                b=(j-1)*128+(i+1)%128
                faces.append((a,a+128,b+128,b))
    mesh("Case",verts,faces,"Sateen")
    cord([point(pi*i/128,0) for i in range(256)],.004,"Binding",True)
    cord([point(pi*i/128,.092) for i in range(256)],.002,"Honey",True)
    finish_linen("PillowWest" if side<0 else "PillowEast")

for side in (-1,1):
    cushion(side)

def quilt(u: float,v: float) -> tuple[float,float,float]:
    # Quarter-round transitions at the mattress edges and a turned-back cuff.
    edge = max(0,(abs(u)-.76)/.24)
    foot = max(0,(.17-v)/.17)
    x = min(abs(u),.76)*1.365+.119*(1-exp(-5*edge))
    z = 7.626+2.44*max(0,v-.17)-.174*(1-exp(-5*foot))
    x *= -1 if u<0 else 1
    drape = sqrt((.337*edge**1.6)**2+(.314*foot**1.6)**2)
    waves = sin(22*u+6*v)+.44*sin(46*u-17*v)+.25*cos(71*u+9*v)
    x += edge*.019*sin(54*v+6*u)
    z += .021*foot*waves+.013*sin(9*u)*v**9
    loft = .012*cos(7*pi*u+sin(10*v))*cos(8*pi*v+sin(8*u))
    loft += .042*exp(-((v-.74+.12*sin(4*u))/.054)**2)*exp(-((u-.34)/.45)**2)
    loft += .035*exp(-((u+.32+.14*sin(3*v))/.054)**2)*exp(-((v-.66)/.38)**2)
    loft += .017*cos(47*u+8*v)*exp(-((v-.84)/.12)**2)
    loft += .013*sin(30*v+12*u)*exp(-((u+.59)/.14)**2)
    folds = .012*waves+.009*sin(26*v+7*u)+.006*cos(7*u-13*v)
    y = .734-drape+folds*(1+edge)+loft+.055*exp(-640*(v-.93)**2)
    y -= .018*exp(-2700*(v-.866)**2)
    return loc(-3+x,y,z)

verts,faces = [],[]
for j in range(129):
    for i in range(145):
        verts.append(quilt(i/72-1,j/128))
        if j and i:
            k=j*145+i
            faces.append((k-146,k-145,k,k-1))
cover = mesh("Quilt",verts,faces,"SeaMist")
for name in ("Sateen","Binding","Honey"):
    cover.data.materials.append(mats[name])
for p in cover.data.polygons:
    row,col=divmod(p.index,144)
    if row>=111:
        p.material_index=1
    if row in (2,108,110,125) or col in (1,142):
        p.material_index=2
    if row in (5,114,123):
        p.material_index=3
cover.modifiers.new("Cotton batting","SOLIDIFY").thickness=.035
rim=cover.modifiers.new("Soft edge","BEVEL")
rim.width=.009
rim.segments=3
rim.limit_method="ANGLE"
rim.angle_limit=1.15
finish_linen("Duvet")
