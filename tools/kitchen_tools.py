"""Countertop props and hardware used by kitchen.py."""
from math import sin, cos, pi
from typing import TYPE_CHECKING
if TYPE_CHECKING:
    from tools.kitchen import tube, disc, fruit, batch, ring
    from tools.interior import block, vessel, mesh, loc

# Narrow satin tiles in a staggered running bond.
for j in range(7):
    for i in range(22):
        lo=max(6.204,6.204+(i-.5*(j%2))*.22)
        hi=min(10.798,6.204+(i+1-.5*(j%2))*.22)
        if hi-lo>.05:
            block(((hi+lo)/2,1.058+j*.111,-3.783),(hi-lo-.003,.108,.017),"Ceramic",.004)
batch("Tile")
# Two maple boards, one hung behind the tap.
for x,h in ((7.37,.432),(7.56,.326)):
    block((x,1+h/2,-3.723),(.173,h,.036),"Oak",.017)
    block((x,1+h+.061,-3.723),(.071,.15,.027),"Oak",.013)
    tube([(x,1+h+.1,-3.738),(x,1+h+.1,-3.706)],.012,"Walnut")
    for u in (-.035,.035):
        block((x+u,1+h/2,-3.704),(.006,h-.05,.002),"Walnut",.001)
# Slotted draining board and crock.
for i in range(8):
    block((8.495+.033*i,1.005,-3.34),(.014,.009,.441),"Steel",.004)
x,z=8.612,-3.443
vessel(x,1.01,z,[(0,0),(.061,0),(.071,.015),(.076,.167),(.07,.172),(.063,.021),(0,.015)],"Milk")
for y in (1.039,1.05,1.165):
    ring(x,y,z,.071+(y-1.01)*.027,"Celadon",.002)
# Carved spoon, slotted turner, balloon whisk and a ladle.
for i in range(4):
    u=x+(i-1.5)*.072
    v=z+(.039 if i%2 else -.026)
    h=1.306+.034*sin(i*2)
    tube([(x+(i-1.5)*.021,1.032,z),(x+(i-1.5)*.033,1.198,v),(u,h,v)],.008,"Oak" if i<2 else "Steel")
    if i==0:
        verts=[]
        for j in range(13):
            a=pi*j/12
            for k in range(24):
                b=k*pi/12
                verts.append(loc(u+.029*sin(a)*cos(b),h+.041-.047*cos(a),v+.009*sin(a)*sin(b)))
        mesh("Spoon",verts,[(j*24+k,j*24+(k+1)%24,(j+1)*24+(k+1)%24,(j+1)*24+k) for j in range(12) for k in range(24)],"Oak")
    elif i==1:
        for k in range(5):
            block((u+.013*(k-2),h+.036,v),(.008,.081,.007),"Walnut",.003)
        for y in (h,h+.074):
            block((u,y,v),(.061,.011,.008),"Walnut",.003)
    elif i==2:
        for a in (0,.79,1.57,2.36):
            tube([(u+.03*cos(a)*sin(2*pi*j/32),h+.104*sin(pi*j/32),v+.03*sin(a)*sin(2*pi*j/32)) for j in range(33)],.0017,"Chrome")
    else:
        vessel(u,h,v,[(0,0),(.024,.006),(.038,.023),(.04,.038),(.037,.039),(.032,.022),(.018,.009),(0,.005)],"Steel")
# Prep station with riveted knife, cut citrus and oil cruet.
block((10.342,1.017,-3.571),(.687,.034,.31),"Oak",.016)
for i in range(5):
    block((10.103+.113*i,1.034,-3.571),(.006,.001,.274),"Walnut",.0004)
block((10.135,1.047,-3.49),(.162,.022,.035),"Walnut",.009)
for i in range(3):
    disc(10.08+.053*i,1.058,-3.49,.004,.002,"Steel")
blade=[loc(u,1.046,v) for u,v in [(10.211,-3.518),(10.211,-3.463),(10.339,-3.464),(10.394,-3.476),(10.46,-3.518)]]
mesh("Blade",blade,[(0,1,2,3,4)],"Steel")
tube([(10.211,1.046,-3.517),(10.46,1.046,-3.517)],.002,"Steel")
for j in range(2):
    u,v=10.352+.092*j,-3.616
    disc(u,1.035,v,.046,.011,"Citrus")
    disc(u,1.046,v,.041,.001,"Cream")
    disc(u,1.047,v,.038,.002,"Citrus")
    for i in range(8):
        tube([(u,1.049,v),(u+.038*cos(i*pi/4),1.049,v+.038*sin(i*pi/4))],.001,"Milk")
for u,h in [(10.59,.273),(10.711,.191)]:
    vessel(u,1,-3.328,[(0,0),(.048,0),(.053,.014),(.053,h*.68),(.019,h*.79),(.019,h),(0,h)],"Oil")
    disc(u,1+h,-3.328,.022,.033,"Cork")
    disc(u,1.041,-3.328,.0535,.074,"Cream")
    ring(u,1.064,-3.328,.054,"Green",.003)
# Twin coffee tins with inset labels and fluted lids.
for u in (6.327,6.509):
    disc(u,1,-3.268,.079,.178,"Celadon" if u<6.4 else "Milk")
    disc(u,1.178,-3.268,.082,.021,"Oak")
    disc(u,1.199,-3.268,.021,.013,"Brass")
    for h in (1.022,1.156):
        ring(u,h,-3.268,.079,"Brass",.002)
    block((u,1.089,-3.19),(.082,.063,.009),"Cream",.004)
    for j in range(3):
        block((u,1.077+j*.011,-3.183),(.054-.008*j,.004,.004),"Ink",.001)
batch("Tools")
