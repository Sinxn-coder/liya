"""Dining service in metres, built by rooms.py."""
from math import pi, sin, cos, exp
from typing import TYPE_CHECKING
if TYPE_CHECKING:
    from tools.interior import material, block, vessel, cord, mesh, loc
    from tools.workspace import rail

for name, tint in dict(Ivory="fff1d7", Jade="247875", Ink="183658", Crystal="caefff",
                       Waterline="afdced", Apple="bf1923", Mandarin="ff8012", Pear="adc337",
                       Leaf="49782c", Grape="54254a", Honey="e2ac62", Teak="e1b58b").items():
    material(name,tint,.18 if name in ("Ivory","Jade","Ink","Crystal","Waterline") else .42)

def ring(x: float,y: float,z: float,r: float,t: float,m: str) -> None:
    cord([loc(x+r*cos(i*pi/40),y,z+r*sin(i*pi/40)) for i in range(80)],t,m,True)

block((8.58,.75,2.9),(2.53,.078,1.21),"Teak",.026)
block((8.58,.705,2.9),(2.47,.036,1.15),"Walnut",.014)
for s in (-1,1):
    block((8.58,.658,2.9+s*.402),(2.03,.085,.046),"Teak",.008)
    block((8.58,.712,2.9+s*.575),(2.414,.004,.002),"Brass",.001)
block((8.58,.791,2.9),(.637,.004,1.204),"Linen",.002)
for s in (-1,1):
    for d in (.284,.300):
        block((8.58+s*d,.7932,2.9),(.005,.0005,1.202),"Ecru",.0002)
    for side in (-1,1):
        x,z=8.58+.696*side,2.9+.343*s
        block((x,.792,z),(.591,.006,.438),"Indigo",.003)
        for a in (-1,1):
            block((x,.7952,z+a*.201),(.557,.0005,.002),"Honey",.0002)
        vessel(x,.795,z,[(0,.005),(.076,.005),(.078,0),(.084,0),(.086,.004),(.12,.013),(.144,.024),(.145,.027),(.143,.029),(.119,.021),(.09,.012),(0,.012)],"Ivory")
        for r,h in [(.142,.029),(.137,.0275),(.102,.016)]:
            ring(x,.795+h,z,r,.0012,"Ink")
        vessel(x,.807,z,[(0,.005),(.034,.005),(.035,0),(.042,0),(.043,.008),(.062,.018),(.077,.038),(.085,.062),(.086,.078),(.084,.08),(.081,.078),(.078,.057),(.068,.035),(.048,.019),(.029,.014),(0,.014)],"Jade")
        ring(x,.886,z,.084,.0016,"Honey")
        for h in (.066,.07):
            ring(x,.807+h,z,.0855,.0008,"Ivory")
        # Tea cup and saucer beyond the mat.
        u,v=x+.197*s,z-.284*s
        vessel(u,.789,v,[(0,0),(.045,0),(.079,.012),(.078,.016),(.046,.007),(0,.007)],"Jade")
        vessel(u,.796,v,[(0,0),(.032,0),(.034,.007),(.045,.017),(.052,.067),(.051,.073),(.048,.073),(.041,.023),(0,.009)],"Ivory")
        ring(u,.869,v,.05,.0013,"Brass")
        ring(u,.854,v,.051,.002,"Ink")
        vessel(u,.796,v,[(.046,.059),(.044,.058),(0,.058)],"Tea")
        rail([(u+s*(.045+.034*sin(i*pi/24)),.838+.024*cos(i*pi/24),v) for i in range(25)],.005,"Ivory")
        u=x+.198*s
        block((u,.800,z-.076*s),(.065,.01,.021),"Jade",.005)
        for d in (-1,1):
            for j in range(3):
                t1,t2=[(0,.73),(.73,.76),(.76,1)][j]
                def stick(t: float) -> tuple:
                    return (u+d*(.008+.004*t),.812-.012*t,z+s*(.264*t-.132))
                rail([stick(t1),stick(t2)],[.0035,.0045,.0046][j],["Walnut","Brass","Ink"][j])

# Thick foot, hollow walls and a pinched pouring lip.
x,z=8.59,2.61
profile=[(0,0),(.072,0),(.083,.005),(.086,.018),(.086,.155),(.084,.177),(.076,.20),(.063,.224),(.061,.24),(.066,.263),(.069,.266),(.069,.269),(.065,.27),(.062,.265),(.057,.24),(.059,.223),(.072,.198),(.08,.176),(.082,.155),(.082,.019),(.077,.012),(0,.012)]
verts,faces=[],[]
for j,(r,h) in enumerate(profile):
    for i in range(96):
        a=i*pi/48
        lip=max(0,(h-.23)/.04)*max(0,-cos(a))**24
        verts.append(loc(x+r*cos(a)-.032*lip,.793+h+.01*lip,z-r*sin(a)))
        if j:
            k=(j-1)*96+i
            l=(j-1)*96+(i+1)%96
            faces.append((k,l,l+96,k+96))
mesh("Pitcher",verts,faces,"Crystal")
rail([(x+.068+.079*sin(i*pi/48)+.014*i/48,.928+.08*cos(i*pi/48),z) for i in range(49)],.011,"Crystal")
vessel(x,.793,z,[(0,.013),(.077,.013),(.0819,.019),(.0819,.154),(.0815,.163),(.080,.166),(.078,.164),(.073,.163),(0,.163)],"Waterline")

x,z=8.58,3.085
vessel(x,.793,z,[(0,0),(.076,0),(.08,.011),(.115,.026),(.153,.053),(.179,.09),(.184,.108),(.182,.113),(.176,.112),(.168,.092),(.145,.061),(.109,.036),(.074,.021),(0,.021)],"Ivory")
for h,r in [(.112,.18),(.102,.183),(.097,.181)]:
    ring(x,.793+h,z,r,.0018,"Ink")

def fruit(u: float,y: float,v: float,r: float,kind: str) -> None:
    points,quads=[],[]
    apple=kind=="Apple"
    pear=kind=="Pear"
    for j in range(25):
        b=pi*(j/24-.5)
        for i in range(36):
            a=i*pi/18
            t=sin(b)
            radius=r*cos(b)*(1+.035*cos(5*a)*t*t+(.12*t if apple else -.38*t if pear else 0))
            height=t*(1.42 if pear else .93)
            if apple:
                height-=.24*exp(-40*(1-t))-.13*exp(-35*(1+t))
            points.append(loc(u+radius*cos(a),y+r*height,v-radius*sin(a)))
            if j:
                k=(j-1)*36+i
                l=(j-1)*36+(i+1)%36
                quads.append((k,l,l+36,k+36))
    mesh(kind,points,quads,kind)
    if apple or pear:
        h=y+r*(1.38 if pear else .67)
        rail([(u,h,v),(u+.004,h+.014,v),(u+.011,h+.024,v)],.002,"Walnut")
        leaf=[loc(u+.005+.052*t,h+.017+.011*sin(t*pi)+.003*side,v+.02*t+side*.013*sin(t*pi)) for t in (0,.25,.5,.75,1) for side in (-1,0,1)]
        mesh("Leaf",leaf,[(i,i+1,i+4,i+3) for i in range(12) if i%3!=2],"Leaf")

fruit(x,.862,z,.05,"Mandarin")
for j,kind in enumerate(["Pear","Apple","Mandarin","Apple","Pear","Mandarin"]):
    a=j*pi/3
    fruit(x+.104*cos(a),.905 if kind=="Pear" else .894,z+.104*sin(a),.044,kind)
fruit(x-.023,.953,z+.013,.048,"Apple")
for j,n in enumerate((7,5,3)):
    for i in range(n):
        a=2*pi*i/n+j
        fruit(x+.056+(.038-.009*j)*cos(a),.937+.028*j,z+.035+(.038-.009*j)*sin(a),.017,"Grape")
