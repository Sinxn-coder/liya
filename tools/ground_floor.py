"""Build the contiguous hall and living room. All dimensions are in metres."""
from __future__ import annotations

from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
from bedroom import V, box, fabric, lathe, panel, turned

model.tints.update({"Pearl": "fff2db", "Sage": "abc8bf", "Inlay": "e5bb83",
                    "Rose": "ec9faf", "Silk": "ffe7c8", "Reed": "ab7451"})
H = model.H
AXIS = 1.058
WINDOW = .78
WEST, EAST = -2.30, 3.86
GALLERY = 5.58
BACK, FRONT = -9.94, -4.90
ENTRY, THRESHOLD = -4.72, -2.78
MOON = -3.75


def environment() -> None:
    # Each Solid group exports one box collider, including the glazing.
    for name, right, rear, front in (("Hall", GALLERY, ENTRY, THRESHOLD),
                                     ("Living", EAST, BACK, FRONT)):
        x = (WEST + right) / 2
        z = (rear + front) / 2
        box("Solid"+name+"Boards", "Floor", (x, -.072, z), (right-WEST, .144, front-rear), 0.)
        overlap = .04 if name == "Hall" else 0.
        box("Solid"+name+"Ceiling", "Roof", (x, 2.852, z-overlap/2),
            (right-WEST, .184, front-rear-overlap), 0.)
        box("Solid"+name+"West", "Lime", (WEST-.09, H/2, z), (.18, H, front-rear), 0.)
        box("Solid"+name+"East", "Lime", (right+.09, H/2, z), (.18, H, front-rear), 0.)
    box("SolidSill", "Floor", (AXIS, -.072, -4.81), (2.28, .144, .18), 0.)
    for side, lo, hi in (("Left", WEST-.18, AXIS-1.14), ("Right", AXIS+1.14, GALLERY+.18)):
        box("SolidPortal"+side, "Lime", ((lo+hi)/2, H/2, -4.81), (hi-lo, H, .18), 0.)
    box("SolidLintel", "Lime", (AXIS, 2.60, -4.81), (2.28, .32, .18), 0.)
    # The old north wall remains the south wall of the gallery. Cover only
    # its outward-facing surface, leaving the existing hinged leaf in place.
    for lo, hi in ((WEST, .548), (1.568, GALLERY)):
        box("GalleryPlaster", "Lime", ((lo+hi)/2, H/2, THRESHOLD-.004), (hi-lo,H,.008), 0.)
    for s in (-1, 1):
        box("GalleryCasing", "Oak", (AXIS+s*.526,1.092,-2.805), (.087,2.184,.05), .004)
        box("GalleryCasing", "Inlay", (AXIS+s*.55,1.082,-2.831), (.008,2.164,.004))
    box("GalleryCasing", "Oak", (AXIS,2.199,-2.805), (1.17,.084,.05), .004,"x")


def trim(along_z: bool, edge: float, sign: int, lo: float, hi: float, low: bool = True) -> None:
    """Stacked base, inset panelling, picture rail and ceiling cornice."""
    span = hi-lo
    mid = (hi+lo)*.5

    def strip(mat: str, center: float, y: float, length: float, height: float, depth: float) -> None:
        d = edge + sign*depth*.5
        box("Joinery", mat, (d,y,center) if along_z else (center,y,d),
            (depth,height,length) if along_z else (length,height,depth),
            min(.003, depth*.22), ("z" if along_z else "x") if length>height else "y")

    for y, h, d in ((2.705,.11,.026), (2.73,.06,.064), (2.748,.024,.092), (2.657,.018,.039)):
        strip("Pearl", mid, y, span, h, d)
    if not low:
        return
    strip("Sage", mid, .395, span, .79, .012)
    count = max(1, round(span/.67))
    for i in range(count+1):
        strip("Pearl", lo+.021+(span-.042)*i/count, .401, .042, .646, .024)
    for y, h, d in ((.054,.108,.038), (.109,.025,.043), (.745,.084,.029), (.795,.032,.055)):
        strip("Pearl",mid,y,span,h,d)
    strip("Inlay",mid,.769,span,.008,.031)


def mouldings() -> None:
    for edge, sign in ((WEST, 1), (EAST, -1)):
        trim(True, edge, sign, BACK, FRONT)
    for edge, sign in ((WEST, 1), (GALLERY, -1)):
        trim(True, edge, sign, ENTRY, THRESHOLD)
    for edge, sign, gap, limit in ((THRESHOLD-.008,-1,.58,GALLERY),
                                   (ENTRY,1,1.248,GALLERY), (FRONT,-1,1.248,EAST)):
        for lo, hi in ((WEST,AXIS-gap), (AXIS+gap,limit)):
            trim(False,edge,sign,lo,hi)
        trim(False,edge,sign,AXIS-gap,AXIS+gap,False)
    for lo, hi in ((WEST,WINDOW-2.10), (WINDOW+2.10,EAST)):
        trim(False,BACK,1,lo,hi)
    trim(False,BACK,1,WINDOW-2.10,WINDOW+2.10,False)
    # Fluted oak returns at the far end of the hall.
    for s in (-1,1):
        for i in range(10):
            box("Fluting","Reed",(GALLERY-.024,1.735,MOON+s*(.548+.041*i)),
                (.046,1.848,.027),.006)


def portal() -> None:
    # A tangent quarter circle joins the jamb to a flat header. The narrow
    # brass line is a separate sweep on both faces of the oak surround.
    for s in (-1, 1):
        def arc(r: float) -> list[tuple[float,float]]:
            return [(AXIS+s*(.72+r*cos(pi*i/48)), 2.02+r*sin(pi*i/48)) for i in range(25)]

        panel("Spandrels","Lime",arc(.42)+[(AXIS+s*1.14,2.44)],-4.81,.18)
        for inner,outer,depth,mat in ((.377,.528,.248,"Oak"), (.488,.499,.252,"Inlay"),
                                     (.388,.40,.256,"Pearl")):
            panel("Arch",mat,arc(inner)+arc(outer)[::-1],-4.81,depth,.001)
            box("Arch",mat,(AXIS+s*(.72+(inner+outer)/2),1.01,-4.81),
                (outer-inner,2.02,depth),.001)
            if s == 1:
                box("Arch",mat,(AXIS,2.02+(inner+outer)/2,-4.81),(1.44,outer-inner,depth),.001,"x")
        box("Arch","Oak",(AXIS+s*1.17,.095,-4.81),(.18,.19,.30),.006)
        box("Arch","Brass",(AXIS+s*1.17,.186,-4.81),(.184,.017,.306),.003)


def moon_window() -> None:
    # A glazed, circular reveal over the end wall, with a slim lattice.
    for material, radius, depth in (("Oak",.728,.048), ("Brass",.68,.054), ("Pearl",.668,.058)):
        turned("MoonFrame",material,(WEST+depth*.5,1.71,MOON),radius,depth,"x",.003,96)
    points: list[V] = [(WEST+.06,1.71,MOON)]
    uv = [(.5,.5)]
    for i in range(96):
        t = tau*i/96
        points.append((WEST+.06,1.71+.632*sin(t),MOON+.632*cos(t)))
        uv.append((.5-.31*cos(t),.5-.46*sin(t)))
    fabric("MoonView","View",points,uv,[(0,i+1,1+(i+1)%96) for i in range(96)])
    for s in (-1,1):
        for off in (.345, .405):
            length = 2*sqrt(.632**2-off**2)
            box("MoonFrame","Oak",(WEST+.076,1.71,MOON+s*off),(.026,length,.018),.003)
        box("MoonFrame","Oak",(WEST+.076,1.71+s*.306,MOON),(.026,.022,1.12),.003,"z")


def drape(s: int) -> None:
    cols, rows = 96, 48
    pts: list[V] = []
    uv: list[tuple[float,float]] = []
    quads: list[tuple[int,...]] = []
    for j in range(rows+1):
        v = j/rows
        gather = exp(-((v-.61)*5.4)**2)
        for i in range(cols+1):
            u = i/cols
            phase = 12*pi*u+.29*sin(v*6+u*9+s)
            width = .86-.55*gather+.11*v**3
            x = WINDOW+s*(2.54-width*u-.18*gather+.024*sin(v*5+u))
            y = 2.55-2.51*v+.016*v*v*cos(phase)+.011*sin(pi*u)*sin(pi*v)
            z = BACK+.233+(.063-.038*gather+.016*v)*cos(phase)+.037*sin(pi*u)
            pts.append((x,y,z))
            uv.append((u,v))
            k = len(pts)-1
            if i and j:
                quads.append((k-cols-2,k-cols-1,k,k-1))
    fabric("Drapery","Rose",pts,uv,quads)


def picture_window() -> None:
    for s in (-1,1):
        box("SolidPicture","Lime",(WINDOW+s*2.635,H/2,BACK-.09),(1.07,H,.18),0.)
    for y,h in ((.188,.376),(2.59,.34)):
        box("SolidPicture","Lime",(WINDOW,y,BACK-.09),(4.2,h,.18),0.)
    fabric("GardenView","View",[(WINDOW+x,y,BACK-.142) for x,y in
            ((-2.1,2.42),(2.1,2.42),(2.1,.376),(-2.1,.376))],
            [(0.,.09),(1.,.09),(1.,.91),(0.,.91)],[(3,2,1,0)])
    box("Glazing","Oak",(WINDOW,.371,BACK-.012),(4.39,.08,.29),.008,"x")
    box("Glazing","Pearl",(WINDOW,.177,BACK+.016),(4.20,.354,.032),.004,"x")
    for i in range(-3,4):
        x = WINDOW+i*.697
        size = .082 if abs(i)==3 else .045
        box("Glazing","Oak",(x,1.40,BACK-.05),(size,2.05,.118),.003)
        box("Glazing","Pearl",(x,1.40,BACK+.012),(size*.72,2.05,.018),.002)
        if abs(i)==2:
            for y in (1.06,1.24):
                turned("Glazing","Brass",(x,y,BACK+.044),.012,.052,"z")
            turned("Glazing","Brass",(x,1.15,BACK+.071),.011,.204,"y",.003)
    for y in (1.954,2.42):
        box("Glazing","Pearl",(WINDOW,y,BACK-.023),(4.27,.048,.10),.003,"x")
    turned("Rod","Brass",(WINDOW,2.555,BACK+.23),.016,5.22,"x")
    for s in (-1,1):
        turned("Rod","Brass",(WINDOW+s*2.61,2.555,BACK+.23),.039,.07,"x",.021)
        turned("Rod","Oak",(WINDOW+s*2.564,2.555,BACK+.115),.018,.23,"z")
        drape(s)


def lamps() -> None:
    for x in (-1.08, AXIS, 3.16, 4.93):
        turned("HallLights","Brass",(x,2.725,MOON),.167,.068,"y",.005,48)
        turned("HallLights","Silk",(x,2.689,MOON),.151,.027,"y",.01,48)
    center = (WINDOW,2.76,(FRONT+BACK)/2)
    lathe("Lantern","Brass",center,[(0.,0.),(.11,0.),(.11,-.044),(.014,-.065),
                                    (.014,-.20),(.103,-.20),(.103,-.215),(0.,-.215)],48)
    profile = [(.094,-.20),(.25,-.222),(.392,-.263),(.427,-.316),
               (.401,-.394),(.314,-.44),(.117,-.476),(0.,-.476)]
    lathe("Lantern","Silk",center,profile,96)
    for r,y in (profile[3], profile[6]):
        turned("Lantern","Brass",(WINDOW,2.76+y,center[2]),r+.004,.013,"y",.003,96)
    # Slender rails frame the white ceiling, with mitred colours at the corners.
    for sign in (-1,1):
        box("Canopy","Inlay",(WINDOW+sign*2.85,2.756,center[2]),(.018,.008,4.58),.001,"z")
        box("Canopy","Inlay",(WINDOW,2.756,center[2]+sign*2.29),(5.718,.008,.018),.001,"x")


if __name__ == "__main__":
    environment()
    mouldings()
    portal()
    moon_window()
    picture_window()
    lamps()
    model.finish("GroundFloor")
