"""Six pairs with a common sole origin for the wardrobe and LIYA's rig."""
from __future__ import annotations

from math import cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
Point = tuple[float, float, float]
Row = tuple[float, float, float, float]
IVORY = "fff5e8"
MILK = "fffafa"
INK = "492743"
GOLD = "ffbc54"
BLUSH = "ff8497"


def signed(x: float, exponent: float) -> float:
    return abs(x)**exponent * (-1 if x < 0 else 1)


class Shoe:
    """One mesh per shoe. Dimensions below are in mm."""

    def __init__(self) -> None:
        self.vertices: list[Point] = []
        self.faces: list[tuple[int, ...]] = []
        self.colors: list[str] = []

    def rings(self, loops: list[list[Point]], dye: str, cap: bool = True) -> None:
        n = len(loops[0])
        first = len(self.vertices)
        for j, loop in enumerate(loops):
            offset = len(self.vertices)
            self.vertices.extend(loop)
            self.colors.extend([dye]*n)
            if j:
                for k in range(n):
                    u, v = offset+k, offset+(k+1)%n
                    self.faces.append((u-n, u, v, v-n))
        if cap:
            self.faces.append(tuple(range(first, first+n)))
            self.faces.append(tuple(reversed(range(len(self.vertices)-n, len(self.vertices)))))

    @staticmethod
    def outline(row: Row, t: float) -> Point:
        h, w, back, toe = row
        z = (back+toe)*.5+(toe-back)*.5*signed(sin(t), .83)
        # Round the heel. Forefoot shaping is shared with the sole and trim.
        heel = min(1.,max(0.,-z/45))
        x = w*signed(cos(t), .84)*(1+.076*sin(t)-.044*heel*cos(3*t))
        return x, h+7*max(0., (z-73)/56)**2, z

    def loft(self, rows: list[Row], dye: str, cap: bool = True) -> None:
        self.rings([[self.outline(row, tau*i/48) for i in range(48)] for row in rows], dye, cap)

    def oval(self, center: Point, radii: Point, dye: str, spin: float = 0.) -> None:
        a, b, c = center
        loops: list[list[Point]] = []
        for j in range(9):
            phi = -1.56+j*3.12/8
            loop: list[Point] = []
            for i in range(16):
                t = tau*i/16
                x, y = radii[0]*cos(t)*cos(phi), radii[1]*sin(phi)
                loop.append((a+x*cos(spin)-y*sin(spin), b+y*cos(spin)+x*sin(spin),
                             c+radii[2]*cos(phi)*sin(t)))
            loops.append(loop)
        self.rings(loops, dye)

    def piping(self, path: list[Point], radius: float, dye: str) -> None:
        loops: list[list[Point]] = []
        normal = Vector((0., 0., 1.))
        for i, p in enumerate(path):
            d = (Vector(path[min(len(path)-1, i+1)])-Vector(path[max(i-1, 0)])).normalized()
            if abs(normal.dot(d)) > .97:
                normal = d.orthogonal().normalized()
            u = normal.cross(d).normalized()
            normal = d.cross(u).normalized()
            loop: list[Point] = []
            for j in range(8):
                t = tau*j/8
                v = Vector(p)+radius*(u*cos(t)-normal*sin(t))
                loop.append((v.x, v.y, v.z))
            loops.append(loop)
        self.rings(loops, dye)

    def star(self, x: float, y: float, z: float, r: float, dye: str) -> None:
        loops: list[list[Point]] = []
        for depth, size in [(-2., .88), (0., 1.), (2., .92), (3.5, .36)]:
            ring: list[Point] = []
            for i in range(10):
                t = tau*i/10
                length = size*r*(.54 if i%2 else 1.)
                ring.append((x+sin(t)*length, y+cos(t)*length, z+depth))
            loops.append(ring)
        self.rings(loops, dye)

    def sole(self, dark: str, lining: str, high: bool) -> None:
        h = 24 if high else 15
        self.loft([(1,46,-120,121),(2,49,-124,125),(5,51,-126,127),
                   (9,50,-125,126)], dark)
        # Swept rubber grip ribs. Their lowest points are the walking plane.
        for i in range(23):
            z = -113+10*i
            span = 44*(1-(abs(z)/121)**2.5)**.48
            grip: list[Point] = []
            for j in range(-8,9):
                depth = z+4*abs(j)/8
                grip.append((span*j/8,1.9+7*max(0.,(depth-73)/56)**2,depth))
            self.piping(grip,1.9,dark)
        self.loft([(6,50,-125,127),(8,52,-127,129),(h,52,-127,129),
                   (h+3,49,-124,126)], IVORY)
        self.loft([(h,47,-121,124),(h+4,49,-124,126),(h+7,45,-120,122),
                   (h+7,41,-114,116),(h+5,36,-107,110)], lining)
        self.piping([self.outline((h-3,52.2,-127,129), tau*i/56) for i in range(57)], .84, dark)
        for i in range(56):
            self.piping([self.outline((h+5,48,-123,125),tau*(i+t)/56)
                         for t in (.0,.30,.60)], .62, IVORY)

    def band(self, start: float, end: float, low: float, peak: float,
             color: str, trim: str, width: float = 47.) -> None:
        # Quilted arch with an inner lining, a turned edge and twin piping.
        loops: list[list[Point]] = []
        for j in range(13):
            f = j/12
            z = start+(end-start)*f
            h = peak+(low-peak)*f+3.2*sin(pi*f)
            section: list[Point] = []
            for inner in (0, 1):
                for i in range(25):
                    t = pi*((24-i) if inner else i)/24
                    section.append(((width-4*inner)*cos(t),
                                    21+(h-21-4*inner)*sin(t)**.72, z+4*sin(t)))
            loops.append(section)
        self.rings(loops, color)
        for loop in (loops[0], loops[-1]):
            self.piping(loop[:25], 1.7, trim)
        for loop in (loops[2],loops[-3]):
            for a,b in zip(loop[:24],loop[1:25]):
                self.piping([a,tuple(Vector(a).lerp(Vector(b),.6))],.52,IVORY)

    def bow(self, height: float, front: float, color: str, shade: str) -> None:
        for sign in (-1, 1):
            self.oval((sign*13,height-7,front-2),(7,14,4),shade,sign*.56)
            self.oval((sign*16,height+3,front),(15,10,7),color,sign*.28)
            self.oval((sign*15,height+2,front+5),(10,2.6,2),shade,sign*.24)
        self.oval((0,height,front+4),(8,8,7),color)
        self.oval((0,height,front+10),(4,4,3),GOLD)

    def face(self, y: float, z: float, bunny: bool) -> None:
        for s in (-1, 1):
            self.oval((s*14,y+16,z-6),(8,23 if bunny else 10,7),MILK,-s*.22)
            self.oval((s*14,y+18,z-1),(4,17 if bunny else 6,4),BLUSH,-s*.22)
        self.oval((0,y,z),(28,19,10),MILK)
        for s in (-1, 1):
            self.oval((s*10,y+1,z+9.5),(2.5,3.6,1.8),INK)
            self.oval((s*10-.6,y+2.3,z+11),(.82,.82,.6),MILK)
            self.oval((s*17,y-5,z+7.7),(4,2.6,1.4),BLUSH)
            self.piping([(0,y-3,z+10),(s*2.6,y-5.5,z+10),(s*5,y-4,z+10)], .78, INK)
        self.oval((0,y-2.2,z+10),(2.3,1.6,1.2),BLUSH)

    def slide(self, design: int, base: str, piping: str) -> None:
        self.sole(piping, IVORY, False)
        self.band(2,72,54,89,base,piping,46.)
        if design == 0:
            for i in range(7):
                t = tau*i/7
                self.oval((16*sin(t),66+16*cos(t),73-5*cos(t)),(7,12,6),MILK,-t)
            self.oval((0,66,76),(11,11,7),GOLD)
        elif design == 1:
            self.face(70,73,True)
        else:
            self.star(0,69,74,26,IVORY)
            self.star(0,69,78,20,GOLD)
            for s in (-1,1):
                self.star(s*31,54,76,8,MILK)
                self.oval((s*24,67,70),(3,3,3),IVORY)

    def counter(self, jane: bool, color: str) -> None:
        """Wrap a padded, stitched heel counter around the back of the last."""
        rows: list[list[Point]] = []
        for j in range(33):
            t = pi*(1.12+.76*j/32)
            fullness = sin(pi*j/32)**.7
            low = 17 if jane else 44
            high = low+6+(35 if jane else 27)*fullness
            ring: list[Point] = []
            for rise, swell in ((0,0),(.12,1),(.46,1),(.93,.85),(1,.6),(1,-2),(0,-2)):
                h = low+(high-low)*rise
                bulge = swell*(1+2.8*fullness)
                ring.append(self.outline((h,48+bulge,-123-bulge,121),t))
            rows.append(ring)
        self.rings(rows,color)
        for a,b in zip(rows,rows[1:]):
            v = Vector(a[3]).lerp(Vector(b[3]),.59)
            self.piping([a[3],(v.x,v.y,v.z)],.53,IVORY)

    def closed(self, design: int, base: str, trim: str) -> None:
        jane = design == 0
        self.sole(trim, base, not jane)
        h = (73, 99, 135)[design]
        lip = 39 if jane else 6
        self.loft([(17 if jane else 26,48,-123,124),(34,49,-123,124),
                   (50,48,-123,121),(59,47,-122,111),(64,46,-122,88),
                   (66,45,-122,55),(h-6,43,-121,lip),(h,42,-119,lip-4),
                   (h+1,37,-115,lip-9),(h-7,34,-112,lip-13),(35,35,-108,4)], base)
        self.loft([(h-6,43,-122,lip+4),(h,44,-121,lip-1),(h+4,41,-118,lip-4),
                   (h+4,37,-115,lip-9),(h-3,34,-112,lip-12)], trim if jane else IVORY, False)
        self.loft([(h+1,37,-115,lip-9),(h-7,35,-112,lip-12),(44,32,-108,lip-13)], INK, False)
        self.counter(jane,("db648a","f59c6a","9987e4")[design])
        if jane:
            self.band(-15,4,87,108,trim,IVORY,45)
            self.bow(73,88,IVORY,BLUSH)
            self.piping([self.outline((50,48,-123,121),pi*t/40)
                         for t in range(41)],1.12,trim)
            self.oval((46,64,-6),(5,13,12),GOLD)
            self.oval((50,64,-6),(4,8,7),IVORY)
            return
        self.loft([(25,49,-124,126),(32,50,-124,125),(39,50,-124,125),
                   (43,49,-124,124),(44,48,-124,123)], IVORY)
        self.piping([self.outline((44,49,-124,124),tau*j/48) for j in range(49)],1.15,trim)
        # A heel pull loop anchored into the padded collar.
        for dx in (-3.,0.,3.):
            self.piping([(dx,h-20,-119),(dx,h,-124),(dx,h+12,-122),
                         (dx,h+14,-118),(dx,h+12,-114),(dx,h-4,-113)],1.85,trim)
        for j in range(36):
            self.piping([self.outline((h-7,43.5,-122,lip+2),tau*(j+t)/36)
                         for t in (.0,.33,.66)],.6,IVORY)
        # Inclined tongue and raised eyelet facings intersect the vamp
        # along their full length, including on the taller boot.
        self.loft([(54,36,-45,86),(65,35,-38,76),(h-2,32,-25,35),
                   (h+4,29,-20,31),(h+6,26,-18,27)], trim)
        for side in (-1,1):
            panels: list[list[Point]] = []
            for j in range(13):
                t = j/12
                panels.append([(side*(28+10*cos(a*pi/12)),64+t*(h-61),
                                51-39*t+15*sin(a*pi/12)) for a in range(24)])
            self.rings(panels,base)
            self.piping([(side*34,64+t*(h-61)/12,63-39*t/12) for t in range(13)],.67,IVORY)
        rows = 4 if design == 1 else 6
        for i in range(rows):
            t = i/(rows-1)
            y, z = 69+t*(h-72), 62-38*t
            for s in (-1,1):
                self.oval((s*27,y,z),(5.6,5.6,4),GOLD)
                self.oval((s*27,y,z+3),(3.7,3.7,2),INK)
                if i+1<rows:
                    dy, dz = (h-72)/(rows-1), -38/(rows-1)
                    self.piping([(s*27*cos(pi*j/12),y+dy*j/12,
                                  z+5+dz*j/12+(10+2.8*s)*sin(pi*j/12))
                                 for j in range(13)],2.45,IVORY)
        if design == 1:
            self.face(74,86,False)
        else:
            self.star(0,99,63,17,GOLD)
            for i in range(3):
                self.oval(((i-1)*12,62,104),(2,1.7,2.7),trim)

    @staticmethod
    def last(x: float, h: float, z: float, side: int) -> Point:
        # Local +X is the outer edge before mirroring. Give the big toe
        # length on the inside and round off the shorter little-toe side.
        # Shape the entire assembly so the seams and grips follow the sole.
        toe = max(0., (z-40)/89)
        outside = max(0., x/50)
        arch = max(0.,1-((z+27)/60)**2)**2 * max(0.,-x/50)
        x += 4*arch-15*toe**2
        z -= 8*outside*toe
        # Both meshes point down Godot -Z in bind space, just like the feet.
        return side*x/1000,z/1000,h/1000

    def emit(self, name: str, side: int, center: Point, angle: float) -> None:
        mesh = bpy.data.meshes.new(name)
        verts: list[Point] = [self.last(x,h,z,side) for x,h,z in self.vertices]
        mesh.from_pydata(verts, [], self.faces)
        if side>0:
            mesh.flip_normals()
        for poly in mesh.polygons:
            poly.use_smooth = True
        ink = mesh.color_attributes.new(name="Dye", type="FLOAT_COLOR", domain="POINT")
        uv = mesh.uv_layers.new(name="Finish")
        weave = mesh.uv_layers.new(name="Weave")
        palette = {d: tuple((v/255)**2.2 for v in bytes.fromhex(d))+(1.,) for d in set(self.colors)}
        for j, dye in enumerate(self.colors):
            ink.data[j].color = palette[dye]
        for loop in mesh.loops:
            dye = self.colors[loop.vertex_index]
            x,h,z = self.vertices[loop.vertex_index]
            uv.data[loop.index].uv = (1. if dye==GOLD else 0., 1.-h/1000)
            weave.data[loop.index].uv = ((x+.53*h)/1000,1.-(z+.82*h)/1000)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = (center[0],-center[2],center[1])
        obj.rotation_euler.z = pi+angle
        mesh.update()


def build() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    styles = [("RoseMary", "ee779a","ad3f64"),("ApricotKitty","ffbc82","eb6c65"),
              ("LilacStar","b7a5f9","7562be"),("MintDaisy","7edebd","339d99"),
              ("PeonyBunny","ff9ab4","d05f8a"),("BluebellSky","89c7ff","5361a8")]
    for i,(name, color, trim) in enumerate(styles):
        shoe = Shoe()
        if i<3:
            shoe.closed(i,color,trim)
        else:
            shoe.slide(i-3,color,trim)
        # Names always follow the wearer. Facing the aisle reverses the
        # display order, independently of which ankle receives each mesh.
        for suffix,side in (("L",-1),("R",1)):
            origin = (3.06+(i%3-1)*.293-side*.062,.4365 if i<3 else .165,-2.191-.002*side)
            shoe.emit(name+suffix,side,origin,-.052*side+.047*(1-i%3))
    folder = ROOT/".local"/"world"
    folder.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/"ShoeShelves.blend"))
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"desktop"/"shoe_shelves.glb"),
                              export_format="GLB",export_yup=True,export_vertex_color="ACTIVE")


if __name__ == "__main__":
    build()
