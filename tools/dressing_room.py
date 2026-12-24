"""Build LIYA's empty walk-in dressing room in Blender, in bedroom world space."""
from __future__ import annotations

from math import cos, pi, sin
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
from bedroom import V, box, solid, turned

model.tints.update({"Blush": "e99fa9", "Pearl": "fff1de", "Glass": "b7c3ce",
                    "Velvet": "ed94ac", "Rug": "f4bccc", "Strip": "ffedbd"})
MID = -.86
GLASS = 5.49
AXIS = -.96
BAYS = (3.06, 4.03, 5.00)


def shell() -> None:
    # The bedroom supplies the shared 180 mm wall and the complete door assembly.
    box("Shell","Floor",(4.12,-.072,MID),(3.28,.144,3.84),.0005)
    box("Shell","Roof",(4.16,2.852,MID),(3.28,.184,3.92),.001)
    box("Shell","Lime",(5.67,1.38,MID),(.18,2.76,3.84),0.)
    for sign in (-1,1):
        box("Shell","Lime",(4.03,1.38,MID+sign*1.83),(3.10,2.76,.18),0.)
        box("Shell","Pearl",(4.03,2.703,MID+sign*1.717),(3.10,.114,.046),.004,"x")
        box("Shell","Pearl",(4.03,2.733,MID+sign*1.705),(3.10,.054,.070),.006,"x")
    # Blush plaster and wood panelling on the dressing room side of the partition.
    for lo,hi in ((-2.60,model.POCKET_Z-model.CASING),(model.POCKET_Z+model.CASING,.88)):
        mid = (lo+hi)*.5
        box("Shell","Lime",(2.482,1.38,mid),(.004,2.76,hi-lo),0.)
        box("Shell","Pearl",(2.495,.063,mid),(.024,.126,hi-lo),.002,"z")
        box("Shell","Pearl",(2.493,.74,mid),(.018,.047,hi-lo),.003,"z")
        for z in (lo+.035,hi-.035):
            box("Shell","Pearl",(2.49,.42,z),(.012,.60,.035),.002)
    box("Shell","Lime",(2.482,2.395,model.POCKET_Z),(.004,.73,2*model.CASING),0.)
    for x in (2.5,5.56):
        box("Shell","Pearl",(x,2.707,MID),(.04,.106,3.48),.004,"z")
        box("Shell","Pearl",(x,2.738,MID),(.07,.044,3.48),.006,"z")
    for x in (3.24,4.82):
        for z in (-1.76,.04):
            turned("Lighting","Brass",(x,2.754,z),.066,.012,"y",.003,48)
            turned("Lighting","Strip",(x,2.746,z),.052,.006,"y",.002,48)
    for mat,r,y,h in (("Brass",.242,2.748,.024),("Pearl",.26,2.71,.062),
                      ("Brass",.262,2.686,.012),("Strip",.242,2.672,.026)):
        turned("Lighting",mat,(4.03,y,MID),r,h,"y",.004,80)


def wardrobe(sign: int) -> None:
    # Depth is measured from the wall towards the aisle, on either bank.
    def at(x: float, y: float, depth: float) -> V:
        return (x,y,MID+sign*(1.74-depth))

    g = "Wardrobes"
    box(g,"Oak",at(4.03,1.26,.021),(2.95,2.4,.03),.002)
    box(g,"Blush",at(4.03,.065,.267),(2.90,.13,.49),.004,"x")
    box(g,"Brass",at(4.03,.027,.515),(2.90,.021,.006),.002,"x")
    for h,w,d,thick,mat in ((.135,2.97,.589,.06,"Pearl"),(2.455,2.97,.589,.056,"Pearl"),
                            (2.50,3.,.604,.05,"Blush"),(2.53,3.02,.612,.016,"Brass"),
                            (2.56,3.04,.628,.049,"Pearl")):
        box(g,mat,at(4.03,h,d*.5),(w,thick,d),.004,"x")
    for i in range(4):
        x = 2.575+i*.97
        box(g,"Pearl",at(x,1.296,.30),(.04,2.262,.553),.003)
        box(g,"Blush",at(x,1.296,.58),(.055,2.262,.022),.005)
        box(g,"Brass",at(x,1.296,.592),(.005,2.25,.003),.001)
        for h in (.194,2.392):
            box(g,"Pearl",at(x,h,.577),(.065,.051,.049),.004)
    for i,x in enumerate(BAYS):
        shelves = i==(0 if sign<0 else 2)
        levels = [2.011,.42]
        if shelves:
            # The entrance bay has two tall openings for the paired hangers.
            levels.extend((.735,1.365) if sign<0 else (.735,1.05,1.365,1.68))
        for h in levels:
            box(g,"Pearl",at(x,h,.298),(.932,.033,.526),.003,"x")
            box(g,"Oak",at(x,h,.564),(.93,.029,.009),.002,"x")
            box(g,"Brass",at(x,h-.008,.569),(.928,.003,.002),.0007,"x")
            if h>.43:
                box("Lighting","Strip",at(x,h-.018,.492),(.868,.004,.016),.001,"x")
            for dx in (-.459,.459):
                for d in (.115,.45):
                    turned(g,"Brass",at(x+dx,h-.022,d),.0058,.015,"x",0.,12)
        if shelves:
            continue
        # Brushed hanging tubes, stepped sockets and countersunk fasteners.
        turned("Rails","Brass",at(x,1.866,.30),.016,.916,"x",.001,36)
        for side in (-1,1):
            for off,rad,length in ((.462,.04,.006),(.453,.024,.018),(.44,.019,.009)):
                turned("Rails","Brass",at(x+side*off,1.866,.30),rad,length,"x",.0006,20)
            for dy in (-.031,.031):
                turned("Rails","Dark",at(x+side*.458,1.866+dy,.30),.003,.002,"x",0.,12)


def shorts_shelf() -> None:
    """A pants column beside the two original stacks of shorts."""
    name = "ShortsShelf"
    x, z = 4.063, -2.193
    for dx in (-.393, -.131, .131, .393):
        box(name, "Pearl", (x+dx,.632,z), (.012,.390,.314), .003)
        box(name, "Blush", (x+dx,.632,z+.158), (.013,.386,.005), .002)
    box(name, "Oak", (x,.632,z-.157), (.794,.390,.011), .003)
    for i in range(4):
        level = .443+.126*i
        box(name, "Pearl", (x,level,z), (.802,.012,.322), .003, "x")
        box(name, "Brass", (x,level,z+.161), (.784,.002,.003), .0007, "x")
        if i==3:
            box(name, "Blush", (x,level+.008,z), (.808,.008,.326), .003, "x")
            continue
        for side in (-1, 0, 1):
            mid = x+.262*side
            box(name, "Velvet", (mid,level+.008,z), (.246,.005,.305), .002, "x")
            # Petite porcelain daisies on the brass-edged shelf lips.
            for petal in range(5):
                angle = petal*2*pi/5
                turned(name, "Blush", (mid+.007*cos(angle),level+.007*sin(angle),z+.164),
                       .0055,.004,"z",.0015,16)
            turned(name, "Brass", (mid,level,z+.166), .0047,.004,"z",.001,16)


def satin_doors() -> None:
    """A pair of opaque cabinet doors pivoting on the two front stiles."""
    mid, height, z = BAYS[0], 1.373, -1.988
    for group,side in (("CabinetLeft",-1.),("CabinetRight",1.)):
        hinge = mid+side*.479
        model.ORIGINS[group] = (hinge,height,z)
        x = mid+side*.2405
        box(group,"Pearl",(x,height,z),(.478,1.290,.021),.004,"y",round_edge=True)
        # Three nested profiles form a raised panel with a brass pinstripe.
        for mat,r,offset,depth in (("Brass",.198,.011,.003),
                                   ("Pearl",.195,.013,.005),
                                   ("Blush",.182,.016,.004)):
            outline = [(x-r,.973-r),(x+r,.973-r)]
            outline += [(x+r*cos(pi*k/56),1.775+r*sin(pi*k/56)) for k in range(57)]
            model.panel(group,mat,outline,z+offset,depth,.0011)
        # Long satin brass pulls on two standoffs, with porcelain rosettes.
        pull = mid+side*.051
        for y in (height-.080,height+.080):
            turned(group,"Brass",(pull,y,z+.029),.009,.034,"z",.001)
            turned(group,"Pearl",(pull,y,z+.019),.016,.006,"z",.002)
        turned(group,"Brass",(pull,height,z+.046),.007,.194,"y",.003)
        for k in range(8):
            a = 2.*pi*k/8
            turned(group,"Pearl",(x+.027*cos(a),1.775+.027*sin(a),z+.019),.012,.008,"z",.003)
        turned(group,"Brass",(x,1.775,z+.022),.017,.010,"z",.004)
        for y in (.853,1.373,1.893):
            turned(group,"Brass",(hinge,y,z),.007,.070,"y",.002)
            for end in (-1.,1.):
                turned(group,"Pearl",(hinge,y+.029*end,z),.0076,.004,"y",.001)


def arch_band(radius: float, width: float, depth: float, mat: str, x: float) -> None:
    # Sweep a single moulding up both jambs, over the curve and across the foot.
    vertices: list[V] = []
    faces: list[tuple[int,...]] = []
    for r in (radius,radius+width):
        bottom = .135-(r-.52)
        profile = [(bottom,-r)] + [(1.705+r*sin(pi*i/64),-r*cos(pi*i/64))
                                    for i in range(65)] + [(bottom,r)]
        for y,z in profile:
            vertices.extend([(x,y,AXIS+z),(x+depth,y,AXIS+z)])
    n = len(vertices)//2
    for i in range(0,n,2):
        j = (i+2)%n
        faces.extend([(i,j,j+1,i+1),(i+n,j+n,j+n+1,i+n+1),
                      (i,j,j+n,i+n),(i+1,j+1,j+n+1,i+n+1)])
    solid("MirrorFrame",mat,(0.,0.,0.),vertices,faces,min(.002,width*.24))


def globe(z: float, y: float) -> None:
    vertices: list[V] = []
    faces: list[tuple[int,...]] = []
    for row in range(1,20):
        theta = pi*row/20
        for col in range(32):
            phi = 2*pi*col/32
            vertices.append((.093*sin(theta)*cos(phi),.096*cos(theta),.093*sin(theta)*sin(phi)))
            if row>1:
                k = len(vertices)-1
                j = k-col+(col+1)%32
                faces.append((k-32,k,j,j-32))
    faces.extend([tuple(range(32)),tuple(range(len(vertices)-32,len(vertices)))])
    solid("Lighting","Strip",(5.385,y,z),vertices,faces,0.)
    for face in model.groups["Lighting"][-1].data.polygons:
        face.use_smooth = True


def looking_glass() -> None:
    # The reflection is sampled on a planar face, recessed behind the gold lip.
    profile = [(.135,-.52)] + [(1.705+.52*sin(pi*i/64),-.52*cos(pi*i/64))
                                for i in range(65)] + [(.135,.52)]
    model.fabric("Mirror","Glass",[(GLASS,y,AXIS+z) for y,z in profile],
                 [(.5-z/1.04,1.-(y-.135)/2.09) for y,z in profile],
                 [(0,i,i+1) for i in range(1,len(profile)-1)])
    arch_band(.519,.016,.022,"Brass",GLASS-.011)
    arch_band(.535,.019,.024,"Strip",GLASS-.006)
    arch_band(.554,.034,.064,"Pearl",GLASS-.009)
    arch_band(.588,.009,.068,"Brass",GLASS-.005)
    box("MirrorFrame","Blush",(5.565,1.346,MID),(.029,2.69,2.43),.003)
    # Extrude the flutes along their length without tessellating hidden ends.
    rib: list[V] = [(-.011*cos(i*pi/12),y,.023*sin(i*pi/12))
                    for y in (-1.29,1.29) for i in range(-6,7)]
    edges = [(i,i+1,i+14,i+13) for i in range(12)]
    edges.extend([(12,0,13,25),tuple(range(13)),tuple(range(13,26))])
    for i in range(-24,25):
        solid("MirrorFrame","Blush",(5.551,1.354,MID+i*.048),rib,edges,0.)
    box("MirrorFrame","Pearl",(5.52,.048,MID),(.068,.096,2.38),.004,"z")
    for sign in (-1,1):
        z = AXIS+sign*.81
        turned("Lighting","Brass",(5.52,1.58,z),.087,.043,"x",.006,48)
        turned("Lighting","Brass",(5.439,1.58,z),.014,.147,"x",.002)
        turned("Lighting","Brass",(5.385,1.58,z),.014,.356,"y",.002)
        for end in (-1,1):
            turned("Lighting","Brass",(5.385,1.58+end*.172,z),.048,.033,"y",.006)
            globe(z,1.58+end*.263)


def soft_furnishings() -> None:
    # The binding follows the sculpted petals around the entire rug.
    for group,mat,center,rx,rz,profile in (
        ("PetalRug","Rug",(3.90,0.,-1.02),1.138,.765,
         [(0.,.16),(.002,.997),(.006,1.),(.012,.998),(.015,.986),(.015,.25)]),
        ("Ottoman","Velvet",(4.65,0.,-.10),.296,.296,
         [(.066,.87),(.082,.94),(.284,.995),(.307,.95),(.317,.96),(.325,1.),
          (.402,1.015),(.436,.98),(.454,.88),(.465,.64),(.461,.28),(.45,.085)])):
        vertices: list[V] = []
        faces: list[tuple[int,...]] = []
        count = 288
        for y,r in profile:
            for i in range(count):
                a = 2.*pi*i/count
                if group=="PetalRug":
                    curve = 1.+.027*cos(a*16)
                else:
                    curve = 1.-(.035 if y<.322 else .013)*(.5+.5*cos(a*20))**4
                vertices.append((r*rx*curve*cos(a),y,r*rz*curve*sin(a)))
                k = len(vertices)-1
                if k>=count:
                    j = k-i+(i+1)%count
                    faces.append((k-count,k,j,j-count))
        faces.extend([tuple(range(count)),tuple(range(len(vertices)-count,len(vertices)))])
        solid(group,mat,center,vertices,faces,0.)
        for face in model.groups[group][-1].data.polygons:
            face.use_smooth = True
    for mat,r,h,d in (("Dark",.234,.015,.029),("Brass",.253,.053,.056),
                      ("Pearl",.286,.313,.009),("Brass",.019,.454,.009)):
        turned("Ottoman",mat,(4.65,h,-.10),r,d,"y",.003,80)


if __name__ == "__main__":
    shell()
    wardrobe(-1)
    wardrobe(1)
    shorts_shelf()
    satin_doors()
    looking_glass()
    soft_furnishings()
    model.finish("Dressing")
