"""Blender furnishings. Invoked by workspace.py in house coordinates."""
import bpy
from math import sin, cos, pi, exp
from typing import TYPE_CHECKING
if TYPE_CHECKING:
    from tools.workspace import group, rail
    from tools.interior import block, vessel, pillow, mesh, loc

def finish(name: str) -> None:
    bpy.ops.object.select_all(action="SELECT")
    for obj in bpy.context.scene.objects:
        if obj.name in ("Studio","Swivel","Shoji"):
            obj.select_set(False)
    group(name)

block((0,0,0),(2.32,2.69,.036),"Chalk")
for x in (-1.132,1.132):
    block((x,0,0),(.086,2.72,.113),"Walnut")
for y in (-1.308,1.308):
    block((0,y,0),(2.35,.103,.105),"Walnut")
for j in range(-4,5):
    block((j*.218,0,0),(.021,2.61,.082),"Oak",.003)
for y in (-1.04,-.977,-.55,-.123,.302,.73,1.117):
    block((0,y,0),(2.22,.022,.073),"Oak",.003)
for i in range(-7,8):
    block((i*.14,-1.17,0),(.054,.19,.071),"Oak")
for y in (-.33,-.09):
    rail([(-.85,y,.038),(-.85,y,.102)],.017,"Brass")
rail([(-.85,-.359,.102),(-.85,-.061,.102)],.019,"Walnut")
finish("Shoji")
# Slatted oak frame and upholstered headboard.
block((-3,.188,9),(2.13,.322,2.71),"Walnut",.036)
block((-3,.347,9),(2.42,.118,3.04),"Oak",.036)
block((-3,.763,10.474),(2.48,1.06,.127),"Walnut",.046)
for i in range(23):
    block((-4.155+i*.105,.831,10.398),(.065,.871,.049),"Oak",.014)
for x in (-3.55,-2.45):
    pillow(x,.96,10.318,1.086,.528,.152,0,"Linen")
pillow(-3,.524,9,2.228,.265,2.897,0,"Ecru")
for side in (-1,1):
    x=-3+1.652*side
    block((x,.309,10.014),(.636,.597,.624),"Walnut",.027)
    for j in range(2):
        block((x,.216+j*.24,9.686),(.574,.222,.037),"Oak")
        rail([(x-.065,.202+j*.24,9.642),(x+.065,.202+j*.24,9.642)],.011,"Brass")
    vessel(x,.61,10,[(.103,0),(.112,.021),(.018,.051),(.015,.27)],"Brass")
    vessel(x,.84,10,[(.186,0),(.156,.247),(.15,.247),(.18,0)],"Washi")
# Four spindle-backed chairs and wheel-thrown place settings.
from runpy import run_path
run_path(str(base/"tools/dining.py"), init_globals=globals())
for sign in (-1,1):
    x=8.58+sign*.989
    for s in (-1,1):
        rail([(x+.108*sign,0,2.9+s*.49),(x,.7,2.9+s*.392)],.048,"Walnut")
    rail([(x,.635,2.4),(x,.635,3.4)],.047,"Walnut")
    for s in (-1,1):
        x=8.58+sign*.696
        z=2.9+s*1.077
        pillow(x,.464,z,.557,.09,.494,0,"Linen")
        block((x,.414,z),(.518,.042,.472),"Oak",.021)
        for a in (-1,1):
            for b in (-1,1):
                rail([(x+a*.234,0,z+b*.222),(x+a*.19,.41,z+b*.168)],.024,"Walnut")
        for j in range(-3,4):
            rail([(x+j*.07,.423,z+s*.19),(x+j*.076,.898,z+s*(.302-.005*j*j))],.014,"Oak")
        rail([(x+j*.039,.889-.004*abs(j),z+s*(.302-.0014*j*j)) for j in range(-7,8)],.037,"Walnut")
# Stair carcass, tread nosings, integral step lights and continuous rails.
for i in range(18):
    y=.18*(i+1)
    z=5.4+.29*i
    block((8.56,y-.032,z),(1.728,.064,.327),"Oak",.012)
    block((8.56,y-.12,z-.125),(1.63,.142,.036),"Walnut",.004)
    block((8.56,y-.066,z-.149),(1.53,.012,.01),"Washi",.002)
    for side in (-1,1):
        x=8.56+side*.85
        rail([(x,y,z),(x,y+.931,z)],.017,"Graphite")
        vessel(x,y,z,[(.039,0),(.039,.042),(.018,.062)],"Brass")
for side in (-1,1):
    x=8.56+side*.85
    rail([(x,1.049,5.298),(x,4.241,10.437),(x,4.241,10.79)],.048,"Walnut")
    rail([(x,.052,5.4),(x,3.112,10.33)],.074,"Walnut")
    for j in range(8):
        rail([(8.5+side*2.5,3.22,10.565+j*.33),(8.5+side*2.5,4.39,10.565+j*.33)],.019,"Graphite")
    rail([(8.5+side*2.5,4.41,10.515),(8.5+side*2.5,4.41,12.92)],.046,"Oak")
for j in range(16):
    block((8.5,3.13,10.544+j*.159),(5.04,.2,.155),"Oak")
for j in range(25):
    rail([(6+j*.208,3.23,12.92),(6+j*.208,4.387,12.92)],.018,"Graphite")
rail([(6,4.41,12.92),(11,4.41,12.92)],.044,"Oak")
pillow(7.27,3.43,11.7,1.3,.26,.56,0,"Indigo")
for j in range(16):
    block((10.89,1.58,6.45+j*.27),(.1,3.16,.056),"Oak")
# Framed layered landscape, woven bedside rug and reading accessories.
block((-3,.004,8.45),(3.82,.024,3.92),"Indigo",.011)
block((-3,.017,8.45),(3.68,.008,3.78),"Linen",.003)
for side in (-1,1):
    for gap in (0,.062):
        block((-3,.022,8.45+side*(1.82-gap)),(3.65,.005,.022),"Ecru",.002)
        block((-3+side*(1.775-gap),.022,8.45),(.016,.005,3.64),"Ecru",.002)
    for i in range(85):
        x=-4.82+i*.043
        rail([(x,.011,8.45+side*1.95),(x+.009*sin(i),.001,8.45+side*(2.031+.013*cos(i)))],.005,"Ecru")
block((-3,1.963,10.774),(2.39,1.066,.052),"Walnut",.019)
block((-3,1.963,10.74),(2.31,.993,.026),"Chalk",.009)
block((-3,1.963,10.718),(2.164,.858,.022),"Ecru",.005)
verts=[loc(-3.59+.188*cos(t*pi/48),2.125+.188*sin(t*pi/48),10.697) for t in range(96)]
mesh("Sun",verts,[tuple(range(96))],"Ochre")
for j,mat in enumerate(["Ash","Linen","Piping","Indigo"]):
    verts,faces=[],[]
    for i in range(129):
        t=i/128
        x=-4.082+2.164*t
        y=1.957-.105*j+.083*sin(7*t+j*1.9)+.038*cos(17*t+j)+.012*sin(41*t)
        y+=.26*exp(-((t-.68)/.093)**2) if j==0 else 0
        verts.extend([loc(x,h,10.692-.004*j) for h in (1.534,max(1.535,y))])
        if i:
            faces.append((2*i-2,2*i,2*i+1,2*i-1))
    mesh("Ridges",verts,faces,mat)
for i in range(3):
    block((-1.42,.63+.041*i,9.85),(.258,.04,.17),["Ochre","Indigo","Linen"][i],.007,.081*i)
    block((-1.42,.632+.041*i,9.844),(.248,.024,.17),"Chalk",.004,.081*i)
vessel(-4.78,.612,9.84,[(.04,0),(.072,.059),(.052,.108),(.028,.13),(.028,.16)],"Celadon")
for i in range(6):
    x=-4.78+.15*cos(i*2.4)
    y=.9+.08*sin(i)
    rail([(-4.78,.75,9.84),(x,y,9.85+.04*sin(i))],.0028,"Piping")
    for j in range(3):
        block((x+.018*sin(j*2),y+.013*cos(j*2),9.848+.04*sin(i)),(.044,.034,.032),"Chalk",.015)
# Genkan stonework, eaves and battens.
for j in range(4):
    for k in range(3):
        block((9.455+.43*j,.021,5.13+k*.47),(.426,.043,.464),"Piping")
for side in (-1,1):
    block((11.8,1.24,5.6+side*.79),(.14,2.48,.14),"Oak")
    block((11.8,.148,5.6+side*.79),(.18,.29,.18),"Graphite")
block((11.75,2.52,5.6),(2,.19,2.32),"Walnut")
block((11,2.73,5.6),(.23,.95,1.43),"Walnut")
for j in range(11):
    block((11.14,2.74,4.97+j*.126),(.06,.811,.047),"Oak")
finish("Rooms")
from runpy import run_path
run_path(str(base/"tools/bedding.py"),init_globals=globals())
