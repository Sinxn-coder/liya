"""Build the split indoor unit and two bedside switches, in Godot metres."""
from __future__ import annotations

import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as m

m.tints.update({
    "PearlShell": "fcf9ee", "CoolTrim": "d7d8db", "Joint": "565864",
    "Outlet": "171d28", "Metal": "d6aa83", "DisplayLED": "bafffb",
    "Locator": "ffc988", "Chill": "74deff", "Glyph": "9b7d71",
})
X, Y, Z = 1.058, 2.405, -2.60
SWITCH = .035


def casing(group: str, mat: str, width: float, profile: list[tuple[float, float]],
           bevel: float) -> None:
    """Extrude a side section along the length of the unit."""
    n = len(profile)
    pts = [(s * width * .5, y, z) for s in (-1, 1) for y, z in profile]
    faces = [tuple(range(n)), tuple(range(n, n * 2))]
    faces.extend((i, (i+1) % n, (i+1) % n+n, i+n) for i in range(n))
    m.solid(group, mat, (X, Y, Z), pts, faces, bevel, "x", round_edge=True)


def display() -> None:
    # Individual light pipes behind the smoked fascia. A seven-segment 23 °C.
    group = "Readout"
    for x, segments in ((.298, "abdeg"), (.318, "abcdg"), (.346, "adef")):
        for index, (dx, dy) in enumerate(((0,1),(1,.5),(1,-.5),(0,-1),(-1,-.5),(-1,.5),(0,0))):
            if "abcdefg"[index] not in segments:
                continue
            size = (.012, .0022, .0013) if dx == 0 else (.0022, .0117, .0013)
            m.box(group, "DisplayLED", (X+x+dx*.0067, Y+.049+.013*dy, Z+.2361), size, .00056)
    m.turned(group, "DisplayLED", (X+.333, Y+.060, Z+.2361), .0026, .0014, "z")
    m.turned(group, "Chill", (X+.375, Y+.047, Z+.2361), .0025, .0014, "z")


def indoor_unit() -> None:
    g = "IndoorUnit"
    # Hidden rear mounting plate, rounded return cover and recessed service joint.
    m.box(g, "Joint", (X,Y,Z+.009), (.892,.246,.018), .008)
    casing(g, "CoolTrim", .993, [(.139,.013),(.142,.162),(.102,.196),
           (-.076,.174),(-.147,.104),(-.147,.017)], .023)
    casing(g, "Joint", .973, [(.139,.112),(.14,.18),(.05,.211),
           (-.074,.209),(-.143,.11),(-.143,.09)], .009)
    # Curved snap-on filter cover, with independent lower lip and fascia.
    casing(g, "PearlShell", .991, [(.141,.158),(.144,.185),(.140,.209),
           (.128,.223),(.107,.230),(.066,.233),(.028,.232),(-.018,.227),
           (-.054,.217),(-.063,.210),(-.066,.184),(-.038,.163)], .011)
    m.box(g, "Metal", (X,Y-.051,Z+.217), (.942,.0038,.0036), .0016)
    m.box(g, "Joint", (X+.333,Y+.049,Z+.2326), (.125,.045,.0055), .0027)
    display()
    # Model the return grille with a recessed filter and separate horizontal ribs.
    m.box(g, "Outlet", (X,Y+.141,Z+.09), (.874,.004,.127), .002)
    for i in range(13):
        m.box(g, "CoolTrim", (X,Y+.144,Z+.03+i*.010), (.882,.005,.003), .001)
    for x in (-.37,-.18,0.,.18,.37):
        m.box(g, "CoolTrim", (X+x,Y+.144,Z+.092), (.005,.005,.128), .0012)
    # Side cheeks, hinge caps, heat exchanger and banks of directional vanes.
    m.box(g, "Outlet", (X,Y-.098,Z+.147), (.926,.092,.054), .013)
    for i in range(9):
        m.box(g, "Joint", (X,Y-.134+i*.008,Z+.174), (.893,.002,.007), .0008)
    for i in range(25):
        m.box(g, "Joint", (X-.426+i*.0355,Y-.101,Z+.181), (.002,.068,.018), .0009)
    for s in (-1, 1):
        x = X+s*.478
        m.box(g, "PearlShell", (x,Y-.093,Z+.165), (.043,.105,.100), .016, round_edge=True)
        m.turned(g, "CoolTrim", (X+s*.455,Y-.070,Z+.210), .011,.013,"x")
        m.box(g, "CoolTrim", (X+s*.495,Y+.009,Z+.115), (.003,.112,.015), .0012)
    m.box(g, "CoolTrim", (X,Y-.145,Z+.134), (.948,.018,.079), .008)
    # The lower edge is the pivot. The free upper edge tips out into the room.
    m.ORIGINS["Deflector"] = (X,Y-.14,Z+.20)
    casing("Deflector","PearlShell",.906,[(-.142,.194),(-.144,.203),(-.127,.211),
           (-.089,.216),(-.068,.213),(-.067,.206),(-.088,.207),(-.122,.202)], .003)
    m.box("Deflector","CoolTrim",(X,Y-.070,Z+.211),(.891,.002,.006),.0009)
    # A small inlaid cherry blossom and five stamens, no commercial logo.
    for i in range(5):
        a = i * 2*pi/5
        m.turned(g, "Metal", (X+.007*cos(a),Y+.032+.007*sin(a),Z+.2326),.0043,.0018,"z",.0004,16)


def switches() -> None:
    g = "WallPlate"
    m.box(g,"Joint",(SWITCH,1.06,Z+.003),(.129,.197,.006),.0025)
    m.box(g,"PearlShell",(SWITCH,1.06,Z+.010),(.138,.206,.017),.008,round_edge=True)
    m.box(g,"Metal",(SWITCH,1.06,Z+.018),(.116,.179,.003),.0013)
    m.box(g,"Joint",(SWITCH,1.06,Z+.0195),(.112,.175,.003),.0013)
    for name, y in (("LampKey",1.103),("AirKey",1.017)):
        m.ORIGINS[name] = (SWITCH,y,Z+.022)
        m.box(name,"PearlShell",(SWITCH,y,Z+.022),(.108,.083,.013),.005, round_edge=True)
        m.box(name,"Glyph",(SWITCH+.027,y+.023,Z+.0286),(.023,.0046,.0012),.0005)
        m.box(name,"Locator" if name=="LampKey" else "Chill",
              (SWITCH+.027,y+.023,Z+.0293),(.020,.0025,.0008),.00034)
        x = SWITCH-.004
        z = Z+.0287
        if name=="LampKey":
            m.turned(name,"Glyph",(x,y,z),.006,.0011,"z",.0003,24)
            for i in range(8):
                a = i*pi/4
                m.box(name,"Glyph",(x+.011*cos(a),y+.011*sin(a),z),
                      (.005,.00145,.001),.00043,"x",-a)
        else:
            for i in range(6):
                a = i*pi/3
                m.box(name,"Glyph",(x+.007*cos(a),y+.007*sin(a),z),
                      (.014,.00145,.001),.0004,"x",-a)
                for s in (-1,1):
                    b = a+s*.81
                    m.box(name,"Glyph",(x+.008*cos(a)+.002*cos(b),y+.008*sin(a)+.002*sin(b),z),
                          (.005,.0013,.0009),.00035,"x",-b)


def pulleys() -> None:
    # Fixed fairlead on the left end of the traverse rod and lower tensioner.
    g = "Brackets"
    for name,y in (("Drive",2.474),("Tensioner",1.006)):
        z = 1.658
        m.ORIGINS[name] = (-2.124,y,z)
        m.turned(g,"Metal",(-2.294,y,z),.049,.012,"x",.003,40)
        m.turned(g,"CoolTrim",(-2.214,y,z),.017,.16,"x",.002)
        m.turned(g,"Joint",(-2.143,y,z),.049,.008,"x",.002,40)
        m.turned(name,"Metal",(-2.124,y,z),.0315,.022,"x",.002,48)
        m.turned(name,"PetalBlush",(-2.109,y,z),.045,.009,"x",.003,48)
        m.turned(name,"Metal",(-2.102,y,z),.037,.006,"x",.002,40)
        m.turned(name,"PearlShell",(-2.098,y,z),.032,.005,"x",.002,40)
        m.turned(g,"Metal",(-2.093,y,z),.009,.008,"x",.002)
        for i in range(6):
            a = i*pi/3
            m.turned(name,"Metal",(-2.095,y+.022*cos(a),z+.022*sin(a)),.004,.002,"x",.0005,14)
    m.box(g,"Metal",(-2.161,2.50,1.645),(.027,.032,.068),.01)


if __name__ == "__main__":
    indoor_unit()
    switches()
    pulleys()
    m.finish("Comfort")
