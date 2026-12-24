"""Make the hanging garments in LIYA's dressing room.

Run with Blender 4.5 from the project root:
    blender --background --factory-startup --python-exit-code 1 --python tools/garments.py

Coordinates are Godot metres. Every piece is cut in a hanger frame where -x is
the garment front, +y is up and z runs along the hanger arms. The finished
hanger is then swung a little on its hook so the front turns towards the aisle.
"""
from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass
from math import acos, cos, exp, pi, sin, sqrt
from pathlib import Path
from typing import Callable
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bedroom as model
import bpy
from mathutils import Vector

V = tuple[float, float, float]
Ring = list[V]
Scalar = Callable[[float], float]
Field = Callable[[float, float], float]

MID = -.86
RAIL_Y = 1.866
RAIL_DEPTH = .30
WIRE = .0024
LOOP = .016+WIRE          # hook centreline radius around the 32 mm rail
SPAN = .192               # half length of a ladies' boutique hanger arm (38.4 cm)
CREST = 1.751             # top of the hanger at its centre

model.tints.update({
    "OriginalKnit": "f49cca", "HangerBeech": "e8c9a2", "HangerChrome": "dfe3e8",
    "HoodieFleece": "a9b6ff", "HoodiePrint": "a9b6ff", "HoodieRib": "8795dc",
    "HoodieCord": "fffaf2", "HoodieChrome": "f1cc95",
    "TeePrint": "fbf5ea", "TeeJersey": "fbf5ea", "TeeRib": "f3e9d7",
    "SailorJersey": "fdfcf9", "SailorNavy": "2a3863", "SailorTape": "fdfcf9", "SailorSatin": "d93a50",
    "SundressFloral": "bfe5d3", "SundressSatin": "fffaf1",
    "LilacGingham": "c3a6ea", "LilacLace": "fffdf8", "LilacPearl": "fdf4ef", "LilacSatin": "b896e0",
    "WeddingSatin": "fffbf2", "WeddingLace": "fffdf9", "WeddingTulle": "fcf7ef", "WeddingPearl": "fff8f3",
    "SwimMain": "79ccf2", "SwimTrim": "ffffff", "SwimCoral": "ff8a9b",
    "SwimsuitRib": "ee647e", "SwimsuitTrim": "f77b93", "SwimsuitLining": "f7e3d8", "SwimsuitGold": "e8c27a",
    "StrawberryPrint": "fcd2de", "StrawberryLace": "fffcf7", "StrawberryRed": "d93b58",
    "StarryVelvet": "232d5e", "StarryGold": "f2d085",
    "KnitCable": "f3dfc1", "KnitRib": "ebd1ab", "KnitBelt": "9c613b", "KnitBuckle": "d9b27b",
    "RoseJersey": "b3a1ec", "RoseBand": "8c78cb", "RoseBinding": "fff6fc",
    "Pearl": "fff5e8", "Blush": "edb2b6",
})


# ---------------------------------------------------------------- vectors

def add(p: V, q: V) -> V:
    return (p[0]+q[0], p[1]+q[1], p[2]+q[2])


def sub(p: V, q: V) -> V:
    return (p[0]-q[0], p[1]-q[1], p[2]-q[2])


def mul(p: V, s: float) -> V:
    return (p[0]*s, p[1]*s, p[2]*s)


def dot(p: V, q: V) -> float:
    return p[0]*q[0]+p[1]*q[1]+p[2]*q[2]


def cross(p: V, q: V) -> V:
    return (p[1]*q[2]-p[2]*q[1], p[2]*q[0]-p[0]*q[2], p[0]*q[1]-p[1]*q[0])


def norm(p: V) -> V:
    length = sqrt(dot(p, p))
    return mul(p, 1./length) if length > 1e-12 else (0., 0., 0.)


def lerp(p: V, q: V, t: float) -> V:
    return add(p, mul(sub(q, p), t))


def clamp(x: float, lo: float = 0., hi: float = 1.) -> float:
    return max(lo, min(hi, x))


def smooth(e0: float, e1: float, x: float) -> float:
    t = clamp((x-e0)/(e1-e0))
    return t*t*(3.-2.*t)


def signed_pow(x: float, e: float) -> float:
    return (1. if x >= 0. else -1.)*abs(x)**e


def curve(*knots: tuple[float, float]) -> Scalar:
    """Smoothly interpolated profile through (parameter, value) knots."""
    def f(v: float) -> float:
        if v <= knots[0][0]:
            return knots[0][1]
        for (v0, y0), (v1, y1) in zip(knots, knots[1:]):
            if v <= v1:
                t = (v-v0)/(v1-v0)
                return y0+(y1-y0)*t*t*(3.-2.*t)
        return knots[-1][1]
    return f


def bezier(points: list[V], count: int) -> list[V]:
    """Evaluate a Bezier curve of any order through De Casteljau."""
    out: list[V] = []
    for k in range(count+1):
        t = k/count
        layer = list(points)
        while len(layer) > 1:
            layer = [lerp(layer[i], layer[i+1], t) for i in range(len(layer)-1)]
        out.append(layer[0])
    return out


# ---------------------------------------------------------------- placement

@dataclass(frozen=True)
class Frame:
    x: float        # world x of the hook on the rail
    bank: int       # -1 for the wardrobe on the window side, +1 opposite
    swing: float    # radians the front is turned towards the aisle

    def world(self, p: V) -> V:
        t, y, a = p[0], p[1], p[2]-LOOP
        angle = -self.bank*self.swing
        c, s = cos(angle), sin(angle)
        rail_z = MID+self.bank*(1.74-RAIL_DEPTH)
        return (self.x+t*c+a*s, y, rail_z-t*s+a*c)


# ---------------------------------------------------------------- meshes

def emit(group: str, mat: str, frame: Frame, points: list[V], faces: list[tuple[int, ...]],
         uvs: list[tuple[float, float]], shade: list[float], hubs: list[V]) -> None:
    """Create one smooth object. Faces turn away from the hubs, normals ignore UV seams."""
    world = [frame.world(p) for p in points]
    centres = [frame.world(h) for h in hubs]
    vote = 0.
    for f in faces:
        a, b, c = world[f[0]], world[f[1]], world[f[2]]
        n = cross(sub(b, a), sub(c, a))
        mid = mul(add(add(a, b), c), 1./3.)
        hub = mul(add(add(centres[f[0]], centres[f[1]]), centres[f[2]]), 1./3.)
        vote += 1. if dot(n, sub(mid, hub)) > 0. else -1.
    if vote < 0.:
        faces = [tuple(reversed(f)) for f in faces]
    mesh = bpy.data.meshes.new(group)
    mesh.from_pydata([model.coords(p) for p in world], [], faces)
    mesh.update()
    layer = mesh.uv_layers.new(name="Grain")
    for loop in mesh.loops:
        u, v = uvs[loop.vertex_index]
        layer.data[loop.index].uv = (u, 1.-v)
    colour = mesh.color_attributes.new("AO", "FLOAT_COLOR", "POINT")
    for i, value in enumerate(shade):
        colour.data[i].color = (value, value, value, 1.)
    mesh.color_attributes.active_color = colour
    for poly in mesh.polygons:
        poly.use_smooth = True
    # Weld normals across duplicated seam vertices so the cloth shades continuously.
    total: dict[tuple[int, int, int], Vector] = defaultdict(lambda: Vector((0., 0., 0.)))
    key = [tuple(round(c*20000.) for c in v.co) for v in mesh.vertices]
    for poly in mesh.polygons:
        weighted = poly.normal*poly.area
        for vi in poly.vertices:
            total[key[vi]] += weighted
    mesh.normals_split_custom_set_from_vertices(
        [tuple(total[k].normalized()) if total[k].length > 0. else (0., 0., 1.) for k in key])
    obj = bpy.data.objects.new(group, mesh)
    obj.data.materials.append(model.material(mat))
    bpy.context.collection.objects.link(obj)
    model.groups[group].append(obj)


def grid_faces(rows: int, columns: int) -> list[tuple[int, ...]]:
    """Quads over (rows+1) x (columns+1) vertices stored row by row."""
    stride = columns+1
    return [(i*stride+j, i*stride+j+1, (i+1)*stride+j+1, (i+1)*stride+j)
            for i in range(rows) for j in range(columns)]


def sweep(group: str, mat: str, frame: Frame, path: list[V], radii: list[tuple[float, float]], *,
          segments: int = 24, power: float = 1., closed: bool = False,
          side: V | Callable[[int, V], V] = (1., 0., 0.),
          ripple: Field | None = None, shade: Field | None = None) -> list[Ring]:
    """Tube along a path. radii[i] = (across U, across W) where W leans towards `side`."""
    if closed:
        path = path+[path[0]]
        radii = radii+[radii[0]]
    n = len(path)
    rings: list[Ring] = []
    points: list[V] = []
    uvs: list[tuple[float, float]] = []
    ao: list[float] = []
    hubs: list[V] = []
    length = 0.
    circumference = pi*(radii[n//2][0]+radii[n//2][1])
    for i, centre in enumerate(path):
        if closed:
            before = path[i-1] if i > 0 else path[-2]
            after = path[i+1] if i < n-1 else path[1]
        else:
            before, after = path[max(i-1, 0)], path[min(i+1, n-1)]
        tangent = norm(sub(after, before))
        if i > 0:
            length += sqrt(dot(sub(centre, path[i-1]), sub(centre, path[i-1])))
        lean = side(i, centre) if callable(side) else side
        w = sub(lean, mul(tangent, dot(lean, tangent)))
        if dot(w, w) < 1e-8:
            lean = (0., 1., 0.) if abs(tangent[1]) < .9 else (0., 0., 1.)
            w = sub(lean, mul(tangent, dot(lean, tangent)))
        w = norm(w)
        u = cross(w, tangent)
        s = i/(n-1)
        ring: Ring = []
        for j in range(segments+1):
            theta = 2.*pi*j/segments
            grow = 1.+(ripple(s, theta) if ripple else 0.)
            cu = signed_pow(cos(theta), power)*radii[i][0]*grow
            cw = signed_pow(sin(theta), power)*radii[i][1]*grow
            p = add(centre, add(mul(u, cu), mul(w, cw)))
            ring.append(p)
            points.append(p)
            uvs.append((circumference*j/segments, length))
            ao.append(shade(s, theta) if shade else 1.)
            hubs.append(centre)
        rings.append(ring)
    emit(group, mat, frame, points, grid_faces(n-1, segments), uvs, ao, hubs)
    return rings


def rim(group: str, mat: str, frame: Frame, ring: Ring, radius: float, flat: float = 1.) -> None:
    """Rolled hem along an open edge. The ring may repeat its first point."""
    loop = ring[:-1] if ring[0] == ring[-1] or sqrt(dot(sub(ring[0], ring[-1]), sub(ring[0], ring[-1]))) < 1e-7 else ring
    sweep(group, mat, frame, loop, [(radius, radius*flat)]*len(loop), segments=10, closed=True,
          side=(1., 0., 0.))


def ellipsoid(group: str, mat: str, frame: Frame, start: V, end: V, radius: tuple[float, float],
              side: V = (1., 0., 0.), segments: int = 18) -> None:
    path = [lerp(start, end, k/14) for k in range(15)]
    radii = [(max(radius[0]*sin(pi*k/14)**.8, .0003), max(radius[1]*sin(pi*k/14)**.8, .0003))
             for k in range(15)]
    sweep(group, mat, frame, path, radii, segments=segments, side=side)


# ---------------------------------------------------------------- cutting

@dataclass
class Cut:
    """A flattened tube of cloth hanging below a top edge.

    u runs around the garment from the back centre seam, v from the top edge to the hem.
    """
    top: Callable[[float, bool], float]
    shoulder: Scalar
    hem: Scalar
    width: Scalar
    depth: Scalar
    crest: float = .05
    folds: tuple[tuple[float, float, float], ...] = ()
    growth: Scalar = lambda v: v
    lobes: int = 0
    lobe: Scalar = lambda v: 0.
    power: float = .55
    rows: int = 72
    columns: int = 128

    def point(self, u: float, v: float) -> tuple[V, float]:
        s = pi*.5+2.*pi*u
        c, sn = cos(s), sin(s)
        a0, t0 = signed_pow(c, self.power), signed_pow(sn, self.power)
        front = sn < 0.
        a = self.width(v)*a0
        top = self.top(a, front)
        y = top+(self.hem(a)-top)*v
        dist = max(0., self.shoulder(a)-y)
        t = (self.depth(v)*min(1., (dist+.011)/self.crest)**.5+.0035)*t0
        g = self.growth(v)
        wave, total = 0., 1e-9
        for k, amp, phase in self.folds:
            wave += amp*sin(k*a+phase+(1.7 if front else 0.))
            total += amp
        # Natural fine secondary gravity ripples for realistic hanging cloth.
        micro = .0016*sin(47.*a+2.1*v+(.9 if front else 0.)) + .0010*sin(71.*a-1.4*v)
        t += (1. if t0 >= 0. else -1.)*t0*t0*(g*wave + (.25+.75*g)*micro)
        ripple = sin(self.lobes*s+.6) + .24*sin(self.lobes*2.*s+1.9) if self.lobes else 0.
        flare = self.lobe(v)
        a *= 1.+flare*ripple
        t *= 1.+flare*ripple
        ao = 1.-.46*g*max(0., -wave/total)*t0*t0-2.6*flare*max(0., -ripple)
        ao *= 1.-.26*exp(-dist/.016)
        return (t, y, a), clamp(ao, .36, 1.)

    def locate(self, a: float, y: float, front: bool) -> V:
        """The cloth surface on the front or back panel at width a and height y."""
        v, u = .3, .75 if front else .25
        for _ in range(6):
            x = clamp(a/self.width(v), -1., 1.)
            c = signed_pow(x, 1./self.power)
            s = 2.*pi-acos(c) if front else acos(c)
            u = ((s-pi*.5)/(2.*pi)) % 1.
            top = self.top(a, front)
            v = clamp((y-top)/(self.hem(a)-top), -.4, 1.05)
        return self.point(u, v)[0]


def tailor(group: str, mat: str, frame: Frame, cut: Cut, v0: float = 0., v1: float = 1.) -> tuple[Ring, Ring]:
    """Emit the part of a cut between v0 and v1. UV is arc length from the front centre and drop below the crest."""
    n = cut.columns
    m = max(3, round(cut.rows*(v1-v0)))
    points: list[V] = []
    uvs: list[tuple[float, float]] = []
    ao: list[float] = []
    hubs: list[V] = []
    rings: list[Ring] = []
    for i in range(m+1):
        v = v0+(v1-v0)*i/m
        ring = [cut.point(j/n, v) for j in range(n+1)]
        run = [0.]
        for j in range(1, n+1):
            d = sub(ring[j][0], ring[j-1][0])
            run.append(run[-1]+sqrt(dot(d, d)))
        half = run[n//2]
        for j, (p, shade) in enumerate(ring):
            points.append(p)
            uvs.append((run[j]-half, CREST-p[1]))
            ao.append(shade)
            hubs.append((0., p[1], 0.))
        rings.append([p for p, _ in ring])
    emit(group, mat, frame, points, grid_faces(m, n), uvs, ao, hubs)
    return rings[0], rings[-1]


def patch(group: str, mat: str, frame: Frame, cut: Cut, shape: Callable[[float, float], tuple[float, float]],
          front: bool, lift: float | Field, nu: int, nv: int, shade: Field | None = None) -> list[Ring]:
    """A piece of cloth laid on the front or back panel. shape maps (p, q) in [0, 1]^2 to (a, y)."""
    side = -1. if front else 1.
    rows: list[Ring] = []
    points: list[V] = []
    uvs: list[tuple[float, float]] = []
    ao: list[float] = []
    hubs: list[V] = []
    for j in range(nv+1):
        q = j/nv
        row: Ring = []
        for i in range(nu+1):
            p = i/nu
            a, y = shape(p, q)
            t = cut.locate(a, y, front)[0]
            h = lift(p, q) if callable(lift) else lift
            point = (t+side*h, y, a)
            row.append(point)
            points.append(point)
            uvs.append((a, CREST-y))
            ao.append(shade(p, q) if shade else 1.)
            hubs.append((t-side*.05, y, a))
        rows.append(row)
    emit(group, mat, frame, points, grid_faces(nv, nu), uvs, ao, hubs)
    return rows


def outline(rows: list[Ring]) -> Ring:
    return (rows[0]+[r[-1] for r in rows[1:]]+rows[-1][::-1][1:]+[r[0] for r in rows[::-1]][1:-1])


def on_surface(cut: Cut, trace: list[tuple[float, float]], front: bool, lift: float) -> list[V]:
    side = -1. if front else 1.
    return [(cut.locate(a, y, front)[0]+side*lift, y, a) for a, y in trace]


def tape(group: str, mat: str, frame: Frame, path: list[V], width: float, closed: bool = False) -> None:
    """A flat braid sewn flat on the cloth, broad side facing out of the panel."""
    sweep(group, mat, frame, path, [(width*.5, .0011)]*len(path), segments=12, power=.28,
          closed=closed, side=(1., 0., 0.))


# ---------------------------------------------------------------- hanger

def arm_top(a: float) -> float:
    x = min(abs(a), SPAN)/SPAN
    return CREST-.062*x**1.5-.003*x*x


def shoulder_line(over: float = .012) -> Scalar:
    """Seam line resting on the hanger, falling away beyond the arm ends."""
    def f(a: float) -> float:
        return arm_top(a)+over-max(0., abs(a)-SPAN)*1.15
    return f


def neckline(shoulder: Scalar, neck: float, front_drop: float, back_drop: float,
             vee: bool = False) -> Callable[[float, bool], float]:
    def top(a: float, front: bool) -> float:
        x = abs(a)/neck
        if x >= 1.:
            return shoulder(a)
        shape = 1.-x if vee else sqrt(1.-x*x)
        return shoulder(a)-(front_drop if front else back_drop)*shape
    return top


def hanger(frame: Frame, garment: str, bar: bool = True) -> None:
    g = "Hanger_" + garment
    model.ORIGINS[g] = frame.world((0., CREST, 0.))
    tip = SPAN+.012
    path: list[V] = []
    radii: list[tuple[float, float]] = []
    for k in range(97):
        a = -tip+2.*tip*k/96
        x = min(abs(a), SPAN)/SPAN
        end = max(0., abs(a)-SPAN)/.012
        f = max(sqrt(max(1.-end*end, 0.)), .03)
        path.append((0., CREST-.018-.062*x**1.5, a))
        radii.append(((.018-.003*x*x)*f, (.0062+.0075*x**4)*f))
    sweep(g, "HangerBeech", frame, path, radii, segments=28, power=.72)
    collar = [(0., CREST-.006+.017*k/10, 0.) for k in range(11)]
    sweep("Hangers", "HangerChrome", frame, collar, [(.0047, .0047)]*8+[(.0042, .0042), (.0034, .0034), (WIRE*1.05, WIRE*1.05)],
          segments=20)
    hook = [(0., CREST+.008+(RAIL_Y-CREST-.008)*k/12, 0.) for k in range(12)]
    for k in range(49):
        theta = pi-(pi+.82)*k/48
        hook.append((0., RAIL_Y+LOOP*sin(theta), LOOP+LOOP*cos(theta)))
    lead = norm(sub(hook[-1], hook[-2]))
    hook.extend(add(hook[-1], mul(lead, .0016*k)) for k in range(1, 5))
    wire = [(WIRE, WIRE)]*(len(hook)-4)+[(WIRE*f, WIRE*f) for f in (.96, .85, .62, .2)]
    sweep("Hangers", "HangerChrome", frame, hook, wire, segments=14)
    if not bar:
        return
    low = CREST-.178
    rod = [(0., low, -.163+.326*k/40) for k in range(41)]
    sweep(g, "HangerBeech", frame, rod,
          [(.0056*max(sqrt(max(1.-max(0., abs(p[2])-.157)**2/.006**2, 0.)), .05),)*2 for p in rod], segments=16)
    for sign in (-1., 1.):
        a = sign*.150
        top = CREST-.018-.062*(.15/SPAN)**1.5
        drop = [(0., top-(top-low+.008)*k/16, a) for k in range(17)]
        sweep(g, "HangerBeech", frame, drop, [(.0062, .0078)]*14+[(.0055, .007), (.004, .005), (.0012, .0015)],
              segments=16)


# ---------------------------------------------------------------- trims

def bow(group: str, mat: str, frame: Frame, centre: V, size: float, tail_scale: float = 1.) -> None:
    """Two puffed loops, a wrapped knot and two tails cut on the bias."""
    t0, y0, a0 = centre
    for sign in (-1., 1.):
        loop = [(t0-size*.08*sin(pi*s), y0+size*(.18*sin(pi*s)+.06*s), a0+sign*size*(.10+1.08*s))
                for s in (k/20 for k in range(21))]
        radii = [(max(size*.42*sin(pi*s**.82)**.72, .0006), max(size*.10*sin(pi*s**.82)**.72, .0006))
                 for s in (k/20 for k in range(21))]
        sweep(group, mat, frame, loop, radii, segments=22,
              ripple=lambda s, th: .08*sin(3.*th+1.)*smooth(0., .4, s)*(1.-s),
              shade=lambda s, th: .66+.34*smooth(.0, .35, s))
        tail = [(t0-size*.025+size*.055*s*(.6+.4*tail_scale), y0-size*(.10+1.35*tail_scale*s),
                 a0+sign*size*(.08+.48*s+.09*sin(pi*s)*tail_scale))
                for s in (k/22 for k in range(23))]
        sweep(group, mat, frame, tail, [(size*(.18+.06*s), .0014) for s in (k/22 for k in range(23))],
              segments=12, power=.3, shade=lambda s, th: .76+.24*smooth(0., .2, s))
    ellipsoid(group, mat, frame, (t0-size*.04, y0, a0-size*.14), (t0-size*.04, y0, a0+size*.14),
              (size*.22, size*.14))


def sleeve(group: str, mat: str, frame: Frame, path: list[V], radius: Scalar, flat: Scalar,
           gather: float = .0, folds: int = 6) -> list[Ring]:
    n = len(path)-1
    radii = [(radius(k/n), radius(k/n)*flat(k/n)) for k in range(n+1)]
    return sweep(group, mat, frame, path, radii, segments=48,
                 ripple=lambda s, th: (gather*smooth(.45, .9, s)*(1.-smooth(.93, 1., s))*sin(folds*th+9.*s)
                                       + .022*sin(3.*th+1.1+4.*s)),
                 shade=lambda s, th: 1.-.3*max(0., -sin(folds*th+9.*s))*gather/.07*smooth(.45, .9, s))


def collar_loop(cut: Cut, neck: float, lift: float, raise_by: float) -> list[V]:
    """A closed path following the neck edge just outside the cloth."""
    path: list[V] = []
    for k in range(72):
        psi = 2.*pi*k/72
        front = cos(psi) > 0.
        a = (neck+.002)*sin(psi)
        y = cut.top(a, front)
        t = cut.locate(a, y-.001, front)[0]
        path.append((t+(-lift if front else lift), y+raise_by, a))
    return path


def outward(path: list[V]) -> Callable[[int, V], V]:
    centre = mul(path[0], 0.)
    for p in path:
        centre = add(centre, mul(p, 1./len(path)))
    return lambda i, p: norm((p[0]-centre[0], 0., p[2]-centre[2]))


# ---------------------------------------------------------------- garments

def hoodie(frame: Frame, *, sweater: bool = False) -> None:
    """Shared long-sleeve block with a crew neck or bunny hood."""
    g = "Original" if sweater else "Hoodie"
    rib = "OriginalKnit" if sweater else "HoodieRib"
    jersey = "OriginalKnit" if sweater else "HoodieFleece"
    hanger(frame, g)
    shoulder = shoulder_line(.016)
    neck = .078 if sweater else .088
    cut = Cut(top=neckline(shoulder, neck, .072, .022), shoulder=shoulder,
              hem=lambda a: CREST-.69+.004*cos(a*15.),
              width=curve((0., .222), (.16, .228), (.8, .226), (.9, .217), (1., .205)),
              depth=curve((0., .052), (.5, .058), (.88, .056), (1., .046)),
              folds=((17., .007, .3), (29., .0035, 1.4), (9.5, .005, 2.2)),
              growth=lambda v: .35+.65*v, rows=84, columns=132)
    tailor(g, jersey if sweater else "HoodiePrint", frame, cut, 0., .89)
    _, hem = tailor(g, rib, frame, cut, .89, 1.)
    rim(g, rib, frame, hem, .0024)
    for sign in (-1., 1.):
        path = bezier([(-.006, shoulder(.13)-.045, sign*.13), (-.024, shoulder(.21)-.075, sign*.224),
                       (-.046, CREST-.42, sign*.204), (-.068, CREST-.60, sign*.186)], 48)
        rings = sleeve(g, jersey, frame, path,
                       lambda s: .018+.044*smooth(0., .24, s)-.018*smooth(.3, 1., s),
                       lambda s: .64, gather=.065)
        lead = norm(sub(path[-1], path[-2]))
        start = add(path[-1], mul(lead, -.008))
        cuff = [add(start, mul(lead, .08*k/12)) for k in range(13)]
        rings = sweep(g, rib, frame, cuff,
                      [(r, r*.68) for r in (.043-.007*smooth(0., .4, k/12)+.002*smooth(.8, 1., k/12)
                                            for k in range(13))],
                      segments=48, ripple=lambda s, th: .025*sin(9.*th))
        rim(g, rib, frame, rings[-1], .0024)
    if sweater:
        band = collar_loop(cut, neck, .004, .003)
        sweep(g, rib, frame, band, [(.012, .006)]*len(band), segments=16, closed=True, side=outward(band))
        return
    # Kangaroo pocket with slanted hand openings.
    y0, y1 = CREST-.598, CREST-.40
    def pocket(p: float, q: float) -> tuple[float, float]:
        half = .148 if q < .4 else .148-.046*(q-.4)/.6
        return (2.*p-1.)*half, y0+(y1-y0)*q
    rows = patch(g, "HoodieFleece", frame, cut, pocket, True,
                 lambda p, q: .0045+.006*sqrt(max(0., 1.-(2.*p-1.)**2))*(1.-.5*q), 30, 20,
                 shade=lambda p, q: 1.-.22*smooth(.82, 1., abs(2.*p-1.))*smooth(.35, .5, q))
    rim(g, "HoodieFleece", frame, outline(rows), .0028)
    # The hood lies flat down the back, tucked cleanly below the shoulder line.
    def hood(p: float, q: float) -> tuple[float, float]:
        half = (.090+.066*sin(pi*min(1., q/.85))**.7)*sqrt(max(0., 1.-q**3.2))+.012
        a = (2.*p-1.)*half
        y = min(CREST-.048-.295*q, shoulder(a)-.022)
        return a, y
    rows = patch(g, "HoodieFleece", frame, cut, hood, False,
                 lambda p, q: .005+.042*max(0., 1.-(2.*p-1.)**2)**.6*sin(pi*min(1., .16+q))**.6, 30, 26,
                 shade=lambda p, q: .82+.18*smooth(0., .25, 1.-abs(2.*p-1.)))
    rim(g, "HoodieFleece", frame, outline(rows), .0045)
    roll = collar_loop(cut, neck, .011, .004)
    sweep(g, "HoodieFleece", frame, roll, [(.017, .013)]*len(roll), segments=20, closed=True, side=outward(roll),
          shade=lambda s, th: .86+.14*max(0., sin(th)))
    # Drawcords threaded through chrome eyelets.
    for sign in (-1., 1.):
        a0 = sign*.065
        y0 = cut.top(a0, True)-.006
        trace = [(a0+sign*(.012*s+.004*s*s), y0-.15*s) for s in (k/26 for k in range(27))]
        path = on_surface(cut, trace, True, .007)
        path[0] = (cut.locate(a0, y0, True)[0]-.02, y0, a0)
        path[1] = lerp(path[0], path[2], .5)
        sweep(g, "HoodieCord", frame, path, [(.0042, .0026)]*len(path), segments=14, power=.75)
        lead = norm(sub(path[-1], path[-2]))
        tip = [add(path[-1], mul(lead, .026*k/8)) for k in range(9)]
        sweep(g, "HoodieChrome", frame, tip, [(.0036, .0034)]*7+[(.0031, .003), (.0012, .0012)], segments=14)
        eyelet_c = (cut.locate(a0, y0, True)[0]-.022, y0, a0)
        ring = [(eyelet_c[0], eyelet_c[1]+.0062*cos(2.*pi*k/20), eyelet_c[2]+.0062*sin(2.*pi*k/20)) for k in range(20)]
        sweep(g, "HoodieChrome", frame, ring, [(.0017, .0017)]*20, segments=10, closed=True)


def cat_tee(frame: Frame) -> None:
    """Use the shared beech hanger. The hook stays still as the arms swivel."""
    g = "CatTee"
    hanger(frame, g)
    shoulder = shoulder_line(.007)
    neck = .074
    cut = Cut(top=neckline(shoulder, neck, .064, .016), shoulder=shoulder,
              hem=lambda a: CREST-.70+.003*cos(a*21.+.4),
              width=curve((0., .217), (.18, .204), (1., .207)), depth=curve((0., .030), (.4, .034), (1., .032)),
              crest=.035, folds=((21., .0045, .2), (37., .0025, 1.1), (12., .0035, 2.4)),
              growth=lambda v: .3+.7*v, rows=80, columns=132)
    _, hem = tailor(g, "TeePrint", frame, cut)
    rim(g, "TeeJersey", frame, hem, .0032)
    band = collar_loop(cut, neck, .004, .003)
    sweep(g, "TeeRib", frame, band, [(.0095, .0055)]*len(band), segments=14, closed=True, side=outward(band))
    for sign in (-1., 1.):
        path = bezier([(-.006, shoulder(.13)-.03, sign*.13), (-.03, shoulder(.21)-.04, sign*.214),
                       (-.05, shoulder(.21)-.2, sign*.193)], 28)
        rings = sleeve(g, "TeeJersey", frame, path, lambda s: .02+.046*smooth(0., .32, s)+.003*s,
                       lambda s: .36+.34*(1.-smooth(0., .45, s)), gather=.02, folds=4)
        rim(g, "TeeJersey", frame, rings[-1], .003)


def sailor_top(frame: Frame) -> None:
    """White sailor blouse with a plain open V, navy cuffs and a red satin bow."""
    g = "SailorTop"
    hanger(frame, g)
    shoulder = shoulder_line(.007)
    neck, vee = .089, .110
    top = neckline(shoulder, neck, vee, .014, vee=True)
    cut = Cut(top=top, shoulder=shoulder, hem=lambda a: CREST-.63+.003*cos(a*19.),
              width=curve((0., .216), (.2, .199), (1., .206)), depth=curve((0., .033), (.5, .037), (1., .035)),
              crest=.035, folds=((19., .004, .7), (33., .0025, 2.), (11., .0035, .1)),
              growth=lambda v: .3+.7*v, rows=76, columns=132)
    _, hem = tailor(g, "SailorJersey", frame, cut)
    rim(g, "SailorJersey", frame, hem, .0032)
    bow_y = top(0., True)-.041
    bow(g, "SailorSatin", frame, (cut.locate(0., bow_y, True)[0]-.016, bow_y, 0.), .05)
    for sign in (-1., 1.):
        path = bezier([(-.006, shoulder(.13)-.03, sign*.13), (-.03, shoulder(.21)-.04, sign*.214),
                       (-.05, shoulder(.21)-.18, sign*.193)], 26)
        sleeve(g, "SailorJersey", frame, path, lambda s: .02+.047*smooth(0., .32, s),
               lambda s: .38+.32*(1.-smooth(0., .45, s)), gather=.02, folds=4)
        lead = norm(sub(path[-1], path[-2]))
        start = add(path[-1], mul(lead, -.006))
        band = [add(start, mul(lead, .034*k/6)) for k in range(7)]
        rings = sweep(g, "SailorNavy", frame, band, [(.0685, .0685*.42)]*7, segments=48)
        rim(g, "SailorNavy", frame, rings[-1], .0022)
        mid = rings[3][:-1]
        centre = band[3]
        stripe = [add(centre, mul(sub(p, centre), 1.04)) for p in mid]
        sweep(g, "SailorTape", frame, stripe, [(.0011, .0028)]*len(stripe), segments=10, power=.3, closed=True,
              side=lambda i, p, d=lead: d)


def sundress(frame: Frame) -> None:
    """Mint ditsy floral sundress with spaghetti straps and a cream sash."""
    g = "Sundress"
    hanger(frame, g, bar=False)
    def top(a: float, front: bool) -> float:
        if not front:
            return CREST-.088-.012*(a/.15)**2
        x = min(abs(a), .145)
        return CREST-.092+.015*sin(pi*x/.145)-.02*exp(-(a/.024)**2)
    waist = CREST-.305
    bodice = Cut(top=top, shoulder=lambda a: top(a, False)+.2, hem=lambda a: waist,
                 width=curve((0., .148), (.5, .141), (1., .133)), depth=curve((0., .05), (.5, .054), (1., .047)),
                 crest=.001, folds=((23., .002, .4),), growth=lambda v: v, power=.6, rows=26, columns=132)
    first, _ = tailor(g, "SundressFloral", frame, bodice)
    rim(g, "SundressFloral", frame, first, .0032)
    skirt = Cut(top=lambda a, front: waist+.008, shoulder=lambda a: waist+.2,
                hem=lambda a: CREST-.94+.012*sin(a*23.+.5),
                width=curve((0., .136), (.25, .17), (1., .243)), depth=curve((0., .052), (.3, .08), (1., .128)),
                crest=.001, folds=((19., .006, .4), (11., .008, 1.9)), growth=lambda v: v**1.2,
                lobes=9, lobe=lambda v: .1*smooth(0., 1., v)**1.1, power=.7, rows=72, columns=176)
    _, hem = tailor(g, "SundressFloral", frame, skirt)
    rim(g, "SundressFloral", frame, hem, .0036)
    sash: list[V] = []
    for k in range(96):
        s = pi*.5+2.*pi*k/96
        c, sn = cos(s), sin(s)
        w, d = .1385, .056
        sash.append((d*signed_pow(sn, .7), waist+.003, w*signed_pow(c, .7)))
    sweep(g, "SundressSatin", frame, sash, [(.017, .0034)]*len(sash), segments=14, power=.4, closed=True,
          side=outward(sash))
    bow(g, "SundressSatin", frame, (skirt.locate(0., waist, True)[0]-.012, waist+.004, 0.), .046)
    for sign in (-1., 1.):
        a_front, a_arm = sign*.086, sign*.118
        crest_y = arm_top(a_arm)
        knots = [(bodice.locate(a_front, top(a_front, True)-.004, True)[0]-.001, top(a_front, True)-.004, a_front),
                 (-.026, CREST-.05, sign*.103), (-.011, crest_y+.0015, a_arm), (0., crest_y+.0035, a_arm),
                 (.011, crest_y+.0015, a_arm), (.026, CREST-.05, sign*.103),
                 (bodice.locate(a_front, top(a_front, False)-.004, False)[0]+.001, top(a_front, False)-.004, a_front)]
        path: list[V] = []
        for i in range(len(knots)-1):
            p0, p1 = knots[max(i-1, 0)], knots[i]
            p2, p3 = knots[i+1], knots[min(i+2, len(knots)-1)]
            for k in range(8):
                t = k/8
                path.append(tuple(.5*((2.*p1[c])+(-p0[c]+p2[c])*t+(2.*p0[c]-5.*p1[c]+4.*p2[c]-p3[c])*t*t
                                      +(-p0[c]+3.*p1[c]-3.*p2[c]+p3[c])*t*t*t) for c in range(3)))
        path.append(knots[-1])
        sweep(g, "SundressFloral", frame, path, [(.0032, .0024)]*len(path), segments=12,
              side=lambda i, p: (0., 1., 0.))


def lilac_dress(frame: Frame) -> None:
    """Lilac gingham puff sleeve dress with a lace Peter Pan collar and pearl buttons."""
    g = "LilacDress"
    hanger(frame, g)
    shoulder = shoulder_line()
    neck = .07
    top = neckline(shoulder, neck, .056, .015)
    waist = CREST-.34
    bodice = Cut(top=top, shoulder=shoulder, hem=lambda a: waist,
                 width=curve((0., .219), (.3, .182), (1., .162)), depth=curve((0., .044), (.5, .048), (1., .046)),
                 crest=.045, folds=((25., .0025, .3), (13., .002, 1.)), growth=lambda v: .4+.6*v,
                 rows=40, columns=132)
    tailor(g, "LilacGingham", frame, bodice)
    upper = Cut(top=lambda a, front: waist+.008, shoulder=lambda a: waist+.2,
                hem=lambda a: CREST-.625+.006*sin(a*29.),
                width=curve((0., .164), (1., .214)), depth=curve((0., .047), (1., .09)),
                crest=.001, folds=((21., .004, .9),), lobes=8, lobe=lambda v: .055*v, power=.68,
                rows=36, columns=160)
    _, mid_hem = tailor(g, "LilacGingham", frame, upper)
    rim(g, "LilacGingham", frame, mid_hem, .0024)
    lower = Cut(top=lambda a, front: CREST-.615, shoulder=lambda a: CREST-.4,
                hem=lambda a: CREST-.935+.01*sin(a*31.+1.),
                width=curve((0., .206), (.16, .226), (1., .252)), depth=curve((0., .084), (.18, .106), (1., .132)),
                crest=.001, folds=((17., .006, .2), (31., .003, 1.3)), lobes=13,
                lobe=lambda v: .045+.05*v, power=.72, rows=40, columns=192)
    _, hem = tailor(g, "LilacGingham", frame, lower)
    rim(g, "LilacLace", frame, hem, .0026)
    belt: list[V] = []
    for k in range(96):
        s = pi*.5+2.*pi*k/96
        belt.append((.0495*signed_pow(sin(s), .68), waist+.004, .1665*signed_pow(cos(s), .68)))
    sweep(g, "LilacSatin", frame, belt, [(.009, .003)]*len(belt), segments=12, power=.4, closed=True,
          side=outward(belt))
    bow(g, "LilacSatin", frame, (upper.locate(0., waist, True)[0]-.012, waist+.005, 0.), .04)
    # Peter Pan collar: rounded halves meeting at the front, lying over the shoulders.
    for sign in (-1., 1.):
        for front in (True, False):
            def petal(p: float, q: float, s: float = sign, f: bool = front) -> tuple[float, float]:
                # psi runs from the centre front (0) over the shoulder (pi/2) to the centre back (pi).
                psi = p*pi*.5 if f else pi*.5+p*pi*.5
                if f:
                    width = .052*sqrt(max(0., 1.-(1.-min(1., psi/.62))**2))
                else:
                    width = .052-.012*(psi-pi*.5)/(pi*.5)
                a_in = s*(neck+.004)*sin(psi)
                y_in = top(a_in, f)+.002
                return a_in+s*width*q*.72*sin(psi), y_in-width*q*.7
            rows = patch(g, "LilacLace", frame, bodice, petal, front, .0042, 18, 6)
            rim(g, "LilacLace", frame, rows[-1], .0026)
    for i in range(4):
        y = top(0., True)-.03-.068*i
        t = bodice.locate(0., y, True)[0]-.004
        ellipsoid(g, "LilacPearl", frame, (t+.0002, y, 0.), (t-.0062, y, 0.), (.0058, .0058), side=(0., 1., 0.))
    for sign in (-1., 1.):
        path = bezier([(-.006, shoulder(.13)-.035, sign*.13), (-.025, shoulder(.21)-.05, sign*.214),
                       (-.045, shoulder(.21)-.17, sign*.19)], 30)
        rings = sweep(g, "LilacGingham", frame, path,
                      [(r, r*.86) for r in (.02+.046*smooth(0., .4, k/30)-.012*smooth(.6, 1., k/30)
                                            for k in range(31))],
                      segments=60, ripple=lambda s, th: .07*smooth(.1, .5, s)*sin(11.*th)*(1.-smooth(.8, 1., s)),
                      shade=lambda s, th: 1.-.28*max(0., -sin(11.*th))*smooth(.1, .5, s)*(1.-smooth(.8, 1., s)))
        lead = norm(sub(path[-1], path[-2]))
        start = add(path[-1], mul(lead, -.004))
        band = [add(start, mul(lead, .018*k/4)) for k in range(5)]
        rings = sweep(g, "LilacLace", frame, band, [(.0545, .0545*.86)]*5, segments=48)
        rim(g, "LilacLace", frame, rings[-1], .0028)


def wedding_dress(frame: Frame) -> None:
    """Ivory bridal gown with off-shoulder lace sleeves, pearls and layered tulle ballgown skirt."""
    g = "WeddingDress"
    hanger(frame, g, bar=False)
    def top(a: float, front: bool) -> float:
        if not front:
            return CREST-.096-.014*(a/.155)**2
        x = min(abs(a), .155)
        return CREST-.096+.018*sin(pi*x/.155)-.028*exp(-(a/.026)**2)
    waist = CREST-.32
    bodice = Cut(top=top, shoulder=lambda a: top(a, False)+.2, hem=lambda a: waist,
                 width=curve((0., .155), (.55, .142), (1., .132)), depth=curve((0., .052), (.5, .056), (1., .048)),
                 crest=.001, folds=((25., .0018, .2),), growth=lambda v: v, power=.62, rows=30, columns=140)
    neck_ring, _ = tailor(g, "WeddingLace", frame, bodice)
    rim(g, "WeddingLace", frame, neck_ring, .0028)
    # Delicate pearl beading along the sweetheart neckline.
    for k in range(13):
        a = -.11+.22*k/12
        y = top(a, True)-.004
        t = bodice.locate(a, y, True)[0]-.003
        ellipsoid(g, "WeddingPearl", frame, (t+.001, y, a), (t-.0045, y, a), (.0042, .0042), side=(0., 1., 0.), segments=12)
    # Full floor-length bridal satin underskirt.
    underskirt = Cut(top=lambda a, front: waist+.008, shoulder=lambda a: waist+.2,
                     hem=lambda a: CREST-1.22+.010*sin(a*21.+.3),
                     width=curve((0., .135), (.25, .178), (.65, .220), (1., .240)),
                     depth=curve((0., .050), (.25, .096), (.65, .136), (1., .158)),
                     crest=.001, folds=((15., .005, .2),), growth=lambda v: v**1.1,
                     lobes=11, lobe=lambda v: .062*smooth(0., 1., v)**1.1, power=.74, rows=80, columns=196)
    _, satin_hem = tailor(g, "WeddingSatin", frame, underskirt)
    rim(g, "WeddingSatin", frame, satin_hem, .0030)
    # Sheer-look Chantilly lace overskirt cleanly outside the satin underskirt.
    overskirt = Cut(top=lambda a, front: waist+.010, shoulder=lambda a: waist+.2,
                    hem=lambda a: CREST-1.14+.012*sin(a*21.+.3),
                    width=curve((0., .143), (.25, .192), (.65, .236), (1., .256)),
                    depth=curve((0., .058), (.25, .108), (.65, .150), (1., .174)),
                    crest=.001, folds=((15., .005, .2),), growth=lambda v: v**1.1,
                    lobes=11, lobe=lambda v: .072*smooth(0., 1., v)**1.1, power=.74, rows=74, columns=204)
    _, lace_hem = tailor(g, "WeddingLace", frame, overskirt)
    rim(g, "WeddingLace", frame, lace_hem, .0032)
    # Upper pleated tulle bustle peplum cleanly cascading over the lace overskirt.
    peplum = Cut(top=lambda a, front: waist+.010, shoulder=lambda a: waist+.2,
                 hem=lambda a: CREST-.68+.014*sin(a*21.+.3),
                 width=curve((0., .150), (.35, .196), (1., .234)),
                 depth=curve((0., .065), (.35, .112), (1., .148)),
                 crest=.001, folds=((15., .005, .2),), growth=lambda v: v**1.1,
                 lobes=11, lobe=lambda v: .082*smooth(0., 1., v), power=.74, rows=48, columns=196)
    _, pep_hem = tailor(g, "WeddingTulle", frame, peplum)
    rim(g, "WeddingTulle", frame, pep_hem, .0024)
    # Satin cummerbund waist sash and couture bow with long flowing bridal ribbon streamers.
    sash: list[V] = []
    for k in range(96):
        s = pi*.5+2.*pi*k/96
        sash.append((.068*signed_pow(sin(s), .72), waist+.004, .154*signed_pow(cos(s), .72)))
    sweep(g, "WeddingSatin", frame, sash, [(.022, .0040)]*len(sash), segments=14, power=.4, closed=True,
          side=outward(sash))
    # Delicate pearl accent row along the upper waist sash edge.
    for k in range(11):
        a = -.09+.18*k/10
        t = bodice.locate(a, waist+.018, True)[0]-.008
        ellipsoid(g, "WeddingPearl", frame, (t+.001, waist+.018, a), (t-.004, waist+.018, a),
                  (.0036, .0036), side=(0., 1., 0.), segments=10)
    bow_c = (peplum.locate(0., waist, True)[0]-.015, waist+.004, 0.)
    bow(g, "WeddingSatin", frame, bow_c, .056, tail_scale=2.8)
    ellipsoid(g, "WeddingPearl", frame, (bow_c[0]-.001, bow_c[1], 0.), (bow_c[0]-.009, bow_c[1], 0.),
              (.0070, .0070), side=(0., 1., 0.))
    # Graceful draped off-the-shoulder pleated bardot lace sleeves wrapping the upper arms.
    for sign in (-1., 1.):
        drape = bezier([(-.044, top(sign*.135, True)-.014, sign*.122),
                        (-.036, CREST-.162, sign*.184),
                        (.002, CREST-.172, sign*.192),
                        (.038, top(sign*.135, False)-.016, sign*.132)], 32)
        sweep(g, "WeddingLace", frame, drape,
              [(r, r*.28) for r in (.012+.024*sin(pi*k/32)**.75 for k in range(33))],
              segments=24, ripple=lambda s, th: .12*sin(6.*th)*sin(pi*s),
              shade=lambda s, th: .78+.22*sin(pi*s))
        # Fine translucent hanger loops holding the gown on the wooden arms.
        a_front, a_arm = sign*.095, sign*.122
        crest_y = arm_top(a_arm)
        knots = [(bodice.locate(a_front, top(a_front, True)-.004, True)[0]-.001, top(a_front, True)-.004, a_front),
                 (-.026, CREST-.05, sign*.108), (-.011, crest_y+.0015, a_arm), (0., crest_y+.0035, a_arm),
                 (.011, crest_y+.0015, a_arm), (.026, CREST-.05, sign*.108),
                 (bodice.locate(a_front, top(a_front, False)-.004, False)[0]+.001, top(a_front, False)-.004, a_front)]
        path: list[V] = []
        for i in range(len(knots)-1):
            p0, p1 = knots[max(i-1, 0)], knots[i]
            p2, p3 = knots[i+1], knots[min(i+2, len(knots)-1)]
            for k in range(7):
                t = k/7
                path.append(tuple(.5*((2.*p1[c])+(-p0[c]+p2[c])*t+(2.*p0[c]-5.*p1[c]+4.*p2[c]-p3[c])*t*t
                                      +(-p0[c]+3.*p1[c]-3.*p2[c]+p3[c])*t*t*t) for c in range(3)))
        path.append(knots[-1])
        sweep(g, "WeddingSatin", frame, path, [(.0024, .0018)]*len(path), segments=10,
              side=lambda i, p: (0., 1., 0.))


def swimsuit(frame: Frame) -> None:
    """Realistic sculpted ribbed rose-coral one-piece swimsuit with high-cut legs, low scoop back and gold hardware."""
    g = "Swimsuit"
    hanger(frame, g, bar=False)
    y_strap = CREST-.106
    y_arm = CREST-.245
    y_hip = CREST-.465
    y_crotch = CREST-.665
    a_strap = .092
    a_gusset = .034

    def half_width(v: float, front: bool) -> float:
        # v in [0, 1] from strap top (0) -> underarm (0.24) -> waist (0.46) -> high hip (0.64) -> gusset (1.0).
        if v <= .24:
            t = v/.24
            return a_strap+(.146-a_strap)*sin(pi*.5*t)**1.25
        if v <= .46:
            t = (v-.24)/.22
            return .146-.020*sin(pi*.5*t)
        if v <= .64:
            t = (v-.46)/.18
            return .126+(.164-.126)*sin(pi*.5*t)**1.2
        t = (v-.64)/.36
        # The two bindings follow the same curve on the hanging suit.
        return a_gusset+(.164-a_gusset)*(1.-t)**1.85

    def top_y(p: float, front: bool) -> float:
        # p in [-1, 1] across the top neckline between strap attachment points.
        x = abs(p)
        if front:
            # Flattering sweetheart-scoop front neckline dipping to a soft V-notch at center bust.
            return y_strap-.062*(1.-x*x)**1.15-.016*exp(-(x/.22)**2)
        # Deep graceful U-scoop open back dropping to mid-back.
        return y_strap-.215*(1.-x*x)**1.1

    def panel_point(p: float, v: float, front: bool, inset: float = 0.) -> tuple[V, float]:
        w = half_width(v, front)
        a = p*w
        y0 = top_y(p, front)
        y = y0+(y_crotch-y0)*v
        edge = sqrt(max(0., 1.-p*p))
        # Natural 3D swimsuit contouring: smooth sculpted bust cups in front, soft hip/seat curve in back.
        bust = .026*exp(-((v-.22)/.14)**2)*(.42+.58*sin(pi*min(1., abs(p)/.58))**1.15) if front else 0.
        # Gentle horizontal side-seam ruching (real boutique swimwear gather at waist sides, smooth center).
        waist_ruche = .0018*sin(y*130.)*exp(-((v-.46)/.13)**2)*(abs(p)**1.6) if front else 0.
        seat = .020*exp(-((v-.68)/.18)**2) if not front else 0.
        base_d = .024+.012*sin(pi*v)+bust+seat+waist_ruche
        # Leg opening gently gapes open in 3D while side seams (v in 0.24..0.64) meet seamlessly at t = 0.
        gape = .012*sin(pi*clamp((v-.64)/.36)) if v > .64 else 0.
        top_gape = .012*(1.-smooth(0., .24, v))
        d = base_d*edge + gape*(1.-.6*edge) + top_gape*(1.-.5*edge) - inset
        d = max(.0015, d)
        t = -d if front else d
        # Subtle shadow in bust cleavage, gentle side ruching and underarm curve.
        cleavage = .16*exp(-(p/.18)**2)*exp(-((v-.22)/.14)**2) if front else 0.
        ruche_ao = .14*max(0., -sin(y*130.))*exp(-((v-.46)/.13)**2)*(abs(p)**1.6) if front else 0.
        ao = clamp(1.-cleavage-ruche_ao-.16*(1.-edge)*smooth(.22, .66, v), .48, 1.)
        return (t, y, a), ao

    nu, nv = 64, 72
    front_grid: list[list[V]] = []
    back_grid: list[list[V]] = []
    for front, grid, mat in ((True, front_grid, "SwimsuitRib"), (False, back_grid, "SwimsuitRib")):
        pts: list[V] = []
        uvs: list[tuple[float, float]] = []
        ao_list: list[float] = []
        hubs: list[V] = []
        for j in range(nv+1):
            v = j/nv
            row: list[V] = []
            for i in range(nu+1):
                p = -1.+2.*i/nu
                pt, shade = panel_point(p, v, front)
                row.append(pt)
                pts.append(pt)
                uvs.append((pt[2], CREST-pt[1]))
                ao_list.append(shade)
                hubs.append((.04 if front else -.04, pt[1], pt[2]*.4))
            grid.append(row)
        emit(g, mat, frame, pts, grid_faces(nv, nu), uvs, ao_list, hubs)

    # Soft matte interior swim lining inset behind the front & back panels (visible through the open U-back!).
    for front in (True, False):
        pts, uvs, ao_list, hubs = [], [], [], []
        for j in range(nv+1):
            v = j/nv
            for i in range(nu+1):
                p = -1.+2.*i/nu
                pt, shade = panel_point(p, v, front, inset=.0035)
                pts.append(pt)
                uvs.append((pt[2], CREST-pt[1]))
                ao_list.append(shade*.72)
                # Point normals inward towards the hollow center so lining faces the viewer through openings!
                hubs.append((-.08 if front else .08, pt[1], pt[2]*.4))
        emit(g, "SwimsuitLining", frame, pts, grid_faces(nv, nu), uvs, ao_list, hubs)

    # Rounded closed bottom gusset smoothly wrapping underneath from front crotch to back crotch.
    g_pts: list[V] = []
    g_uvs: list[tuple[float, float]] = []
    g_ao: list[float] = []
    g_hubs: list[V] = []
    g_steps = 10
    for k in range(g_steps+1):
        ang = pi*k/g_steps
        for i in range(nu+1):
            pf, pb = front_grid[-1][i], back_grid[-1][i]
            mid = lerp(pf, pb, .5)
            half_t = (pb[0]-pf[0])*.5
            pt = (mid[0]-half_t*cos(ang), mid[1]-.010*sin(ang), mid[2])
            g_pts.append(pt)
            g_uvs.append((pt[2], CREST-pt[1]+.01*k/g_steps))
            g_ao.append(.68+.20*sin(ang))
            g_hubs.append((mid[0], mid[1]+.04, mid[2]))
    emit(g, "SwimsuitRib", frame, g_pts, grid_faces(g_steps, nu), g_uvs, g_ao, g_hubs)

    # Crisp elasticized swim binding along the top neckline + armholes + deep U-scoop back.
    arm_end = round(nv*.24)
    top_loop = (front_grid[0] +
                [front_grid[j][-1] for j in range(1, arm_end+1)] +
                [back_grid[j][-1] for j in range(arm_end-1, -1, -1)] +
                back_grid[0][::-1][1:] +
                [back_grid[j][0] for j in range(1, arm_end+1)] +
                [front_grid[j][0] for j in range(arm_end-1, 0, -1)])
    rim(g, "SwimsuitTrim", frame, top_loop, .0028, flat=.75)

    # Crisp elasticized binding along both high-cut curved leg openings.
    hip_start = round(nv*.64)
    for col in (0, nu):
        leg_loop = ([front_grid[j][col] for j in range(hip_start, nv+1)] +
                    [back_grid[j][col] for j in range(nv, hip_start, -1)])
        rim(g, "SwimsuitTrim", frame, leg_loop, .0028, flat=.75)

    # Sleek thin adjustable swimsuit straps arching over the hanger arms + tiny 18k gold O-rings.
    for sign in (-1., 1.):
        a_f, a_arm = sign*a_strap, sign*.112
        crest_y = arm_top(a_arm)
        pf_top = panel_point(sign, 0., True)[0]
        pb_top = panel_point(sign, 0., False)[0]
        knots = [pf_top, (pf_top[0]-.004, CREST-.052, sign*.102),
                 (-.010, crest_y+.0018, a_arm), (0., crest_y+.0038, a_arm), (.010, crest_y+.0018, a_arm),
                 (pb_top[0]+.004, CREST-.052, sign*.102), pb_top]
        path: list[V] = []
        for i in range(len(knots)-1):
            p0, p1 = knots[max(i-1, 0)], knots[i]
            p2, p3 = knots[i+1], knots[min(i+2, len(knots)-1)]
            for k in range(7):
                t = k/7
                path.append(tuple(.5*((2.*p1[c])+(-p0[c]+p2[c])*t+(2.*p0[c]-5.*p1[c]+4.*p2[c]-p3[c])*t*t
                                      +(-p0[c]+3.*p1[c]-3.*p2[c]+p3[c])*t*t*t) for c in range(3)))
        path.append(knots[-1])
        sweep(g, "SwimsuitTrim", frame, path, [(.0046, .0018)]*len(path), segments=12, power=.45,
              side=lambda i, p: (0., 1., 0.))
        # Tiny gold O-ring at the front strap attachment point.
        ring_c = (pf_top[0]-.001, pf_top[1]+.005, pf_top[2])
        oring = [(ring_c[0], ring_c[1]+.0055*cos(2.*pi*k/18), ring_c[2]+.0055*sin(2.*pi*k/18)) for k in range(18)]
        sweep(g, "SwimsuitGold", frame, oring, [(.0014, .0014)]*18, segments=8, closed=True)


def swim_dress(frame: Frame) -> None:
    """Resort sky-blue bathing dress with built-in one-piece swim briefs, ruffled neckline and coral bow."""
    g = "SwimDress"
    hanger(frame, g, bar=False)
    def top(a: float, front: bool) -> float:
        if not front:
            return CREST-.145-.035*(1.-(a/.145)**2)
        x = min(abs(a), .142)
        return CREST-.106+.010*sin(pi*x/.142)-.018*exp(-(a/.028)**2)
    hip = CREST-.42
    bodice = Cut(top=top, shoulder=lambda a: top(a, False)+.2, hem=lambda a: hip,
                 width=curve((0., .146), (.5, .134), (1., .144)), depth=curve((0., .044), (.5, .048), (1., .045)),
                 crest=.001, folds=((21., .0015, .3),), growth=lambda v: v, power=.62, rows=30, columns=132)
    top_ring, _ = tailor(g, "SwimMain", frame, bodice)
    rim(g, "SwimTrim", frame, top_ring, .0026)
    # Built-in swim brief bottom visible slightly under the flared swim skirt for authentic bathing-dress realism.
    brief = Cut(top=lambda a, front: hip+.008, shoulder=lambda a: hip+.2,
                hem=lambda a: CREST-.655+.14*(abs(a)/.144)**1.8,
                width=curve((0., .140), (.55, .122), (1., .036)), depth=curve((0., .042), (.6, .036), (1., .018)),
                crest=.001, folds=(), growth=lambda v: v, power=.65, rows=22, columns=108)
    _, br_hem = tailor(g, "SwimMain", frame, brief)
    rim(g, "SwimTrim", frame, br_hem, .0022)
    # Cascading ruffled flounce around the neckline.
    flounce = Cut(top=lambda a, front: top(a, front)+.002, shoulder=lambda a: CREST+.1,
                  hem=lambda a: CREST-.220+.010*sin(a*35.),
                  width=curve((0., .149), (.5, .178), (1., .204)), depth=curve((0., .048), (.5, .062), (1., .078)),
                  crest=.001, folds=((29., .004, .5),), lobes=14, lobe=lambda v: .085*v, power=.62,
                  rows=24, columns=168)
    _, fl_hem = tailor(g, "SwimMain", frame, flounce)
    rim(g, "SwimTrim", frame, fl_hem, .0024)
    # Bouncy flared swim mini skirt.
    skirt = Cut(top=lambda a, front: hip+.012, shoulder=lambda a: hip+.2,
                hem=lambda a: CREST-.620+.012*sin(a*27.+.6),
                width=curve((0., .144), (.35, .185), (1., .224)), depth=curve((0., .048), (.35, .074), (1., .102)),
                crest=.001, folds=((23., .004, .4),), lobes=11, lobe=lambda v: .092*v, power=.68,
                rows=36, columns=168)
    _, sk_hem = tailor(g, "SwimMain", frame, skirt)
    rim(g, "SwimTrim", frame, sk_hem, .0028)
    # White waist trim band and coral-pink chest bow.
    band: list[V] = []
    for k in range(88):
        s = pi*.5+2.*pi*k/88
        band.append((.053*signed_pow(sin(s), .66), hip+.008, .150*signed_pow(cos(s), .66)))
    sweep(g, "SwimTrim", frame, band, [(.0082, .0028)]*len(band), segments=10, power=.4, closed=True,
          side=outward(band))
    bow(g, "SwimCoral", frame, (bodice.locate(0., top(0., True)-.014, True)[0]-.014, top(0., True)-.014, 0.), .042)
    # Camisole straps over the hanger.
    for sign in (-1., 1.):
        a_front, a_arm = sign*.084, sign*.112
        crest_y = arm_top(a_arm)
        knots = [(bodice.locate(a_front, top(a_front, True)-.004, True)[0]-.001, top(a_front, True)-.004, a_front),
                 (-.026, CREST-.052, sign*.100), (-.011, crest_y+.0015, a_arm), (0., crest_y+.0035, a_arm),
                 (.011, crest_y+.0015, a_arm), (.026, CREST-.052, sign*.100),
                 (bodice.locate(a_front, top(a_front, False)-.004, False)[0]+.001, top(a_front, False)-.004, a_front)]
        path: list[V] = []
        for i in range(len(knots)-1):
            p0, p1 = knots[max(i-1, 0)], knots[i]
            p2, p3 = knots[i+1], knots[min(i+2, len(knots)-1)]
            for k in range(7):
                t = k/7
                path.append(tuple(.5*((2.*p1[c])+(-p0[c]+p2[c])*t+(2.*p0[c]-5.*p1[c]+4.*p2[c]-p3[c])*t*t
                                      +(-p0[c]+3.*p1[c]-3.*p2[c]+p3[c])*t*t*t) for c in range(3)))
        path.append(knots[-1])
        sweep(g, "SwimMain", frame, path, [(.0052, .0024)]*len(path), segments=12,
              side=lambda i, p: (0., 1., 0.))


def strawberry_dress(frame: Frame) -> None:
    """Strawberry-milk pink puff-sleeve pinafore dress with white lace apron and cherry bow."""
    g = "StrawberryDress"
    hanger(frame, g)
    shoulder = shoulder_line(.008)
    neck = .072
    top = neckline(shoulder, neck, .058, .016)
    waist = CREST-.34
    bodice = Cut(top=top, shoulder=shoulder, hem=lambda a: waist,
                 width=curve((0., .215), (.3, .178), (1., .158)), depth=curve((0., .044), (.5, .048), (1., .046)),
                 crest=.045, folds=((25., .0022, .3),), growth=lambda v: .4+.6*v, rows=38, columns=132)
    tailor(g, "StrawberryPrint", frame, bodice)
    skirt = Cut(top=lambda a, front: waist+.008, shoulder=lambda a: waist+.2,
                hem=lambda a: CREST-.90+.010*sin(a*27.+.3),
                width=curve((0., .162), (.3, .202), (1., .246)), depth=curve((0., .048), (.3, .082), (1., .126)),
                crest=.001, folds=((19., .005, .4), (11., .006, 1.8)), growth=lambda v: v**1.15,
                lobes=11, lobe=lambda v: .085*smooth(0., 1., v), power=.70, rows=64, columns=176)
    _, hem = tailor(g, "StrawberryPrint", frame, skirt)
    rim(g, "StrawberryLace", frame, hem, .0034)
    # Cute white scalloped pinafore apron overlay with ruffled curved hem on the front.
    def apron(p: float, q: float) -> tuple[float, float]:
        half = (.086+.042*q)*sqrt(max(.15, 1.-.22*q**4))
        scallop = .008*abs(sin(pi*7.*p))*q
        return (2.*p-1.)*half, waist-.002-(.34+scallop)*q
    rows = patch(g, "StrawberryLace", frame, skirt, apron, True,
                 lambda p, q: .0045+.0035*sin(pi*7.*p)*q, 32, 24,
                 shade=lambda p, q: .88+.12*sin(pi*p))
    rim(g, "StrawberryLace", frame, outline(rows), .0026)
    # White lace collar around neck.
    for sign in (-1., 1.):
        for front in (True, False):
            def petal(p: float, q: float, s: float = sign, f: bool = front) -> tuple[float, float]:
                psi = p*pi*.5 if f else pi*.5+p*pi*.5
                width = .048*sqrt(max(0., 1.-(1.-min(1., psi/.62))**2)) if f else .048-.010*(psi-pi*.5)/(pi*.5)
                a_in = s*(neck+.004)*sin(psi)
                y_in = top(a_in, f)+.002
                return a_in+s*width*q*.72*sin(psi), y_in-width*q*.68
            rows = patch(g, "StrawberryLace", frame, bodice, petal, front, .0042, 16, 6)
            rim(g, "StrawberryLace", frame, rows[-1], .0024)
    # Cherry-red velvet waist ribbon and bow.
    belt: list[V] = []
    for k in range(96):
        s = pi*.5+2.*pi*k/96
        belt.append((.052*signed_pow(sin(s), .68), waist+.004, .166*signed_pow(cos(s), .68)))
    sweep(g, "StrawberryRed", frame, belt, [(.013, .0032)]*len(belt), segments=12, power=.4, closed=True,
          side=outward(belt))
    bow(g, "StrawberryRed", frame, (skirt.locate(0., waist, True)[0]-.014, waist+.004, 0.), .048)
    # Puff sleeves with white lace cuffs.
    for sign in (-1., 1.):
        path = bezier([(-.006, shoulder(.13)-.035, sign*.13), (-.024, shoulder(.21)-.05, sign*.212),
                       (-.042, shoulder(.21)-.165, sign*.188)], 28)
        sweep(g, "StrawberryPrint", frame, path,
              [(r, r*.84) for r in (.02+.044*smooth(0., .4, k/28)-.012*smooth(.6, 1., k/28) for k in range(29))],
              segments=54, ripple=lambda s, th: .065*smooth(.1, .5, s)*sin(10.*th)*(1.-smooth(.8, 1., s)),
              shade=lambda s, th: 1.-.26*max(0., -sin(10.*th))*smooth(.1, .5, s)*(1.-smooth(.8, 1., s)))
        lead = norm(sub(path[-1], path[-2]))
        start = add(path[-1], mul(lead, -.004))
        band = [add(start, mul(lead, .018*k/4)) for k in range(5)]
        rings = sweep(g, "StrawberryLace", frame, band, [(.053, .053*.84)]*5, segments=44)
        rim(g, "StrawberryLace", frame, rings[-1], .0024)


def starry_dress(frame: Frame) -> None:
    """Midnight-indigo starry velvet midi evening dress with champagne-gold satin sash."""
    g = "StarryDress"
    hanger(frame, g, bar=False)
    def top(a: float, front: bool) -> float:
        if not front:
            return CREST-.094-.012*(a/.15)**2
        x = min(abs(a), .148)
        return CREST-.096+.014*sin(pi*x/.148)-.034*exp(-(a/.030)**2)
    waist = CREST-.315
    bodice = Cut(top=top, shoulder=lambda a: top(a, False)+.2, hem=lambda a: waist,
                 width=curve((0., .150), (.5, .140), (1., .132)), depth=curve((0., .048), (.5, .052), (1., .046)),
                 crest=.001, folds=((23., .0018, .6),), growth=lambda v: v, power=.62, rows=28, columns=132)
    neck_ring, _ = tailor(g, "StarryVelvet", frame, bodice)
    rim(g, "StarryGold", frame, neck_ring, .0022)
    skirt = Cut(top=lambda a, front: waist+.008, shoulder=lambda a: waist+.2,
                hem=lambda a: CREST-1.06+.012*sin(a*21.+.2),
                width=curve((0., .136), (.28, .178), (1., .244)), depth=curve((0., .050), (.30, .088), (1., .136)),
                crest=.001, folds=((17., .007, .5), (11., .008, 2.0)), growth=lambda v: v**1.15,
                lobes=10, lobe=lambda v: .092*smooth(0., 1., v)**1.1, power=.70, rows=74, columns=184)
    _, hem = tailor(g, "StarryVelvet", frame, skirt)
    rim(g, "StarryGold", frame, hem, .0026)
    sash: list[V] = []
    for k in range(96):
        s = pi*.5+2.*pi*k/96
        sash.append((.054*signed_pow(sin(s), .7), waist+.003, .139*signed_pow(cos(s), .7)))
    sweep(g, "StarryGold", frame, sash, [(.016, .0032)]*len(sash), segments=14, power=.4, closed=True,
          side=outward(sash))
    bow(g, "StarryGold", frame, (skirt.locate(0., waist, True)[0]-.012, waist+.004, 0.), .046)
    for sign in (-1., 1.):
        a_front, a_arm = sign*.088, sign*.118
        crest_y = arm_top(a_arm)
        knots = [(bodice.locate(a_front, top(a_front, True)-.004, True)[0]-.001, top(a_front, True)-.004, a_front),
                 (-.026, CREST-.05, sign*.104), (-.011, crest_y+.0015, a_arm), (0., crest_y+.0035, a_arm),
                 (.011, crest_y+.0015, a_arm), (.026, CREST-.05, sign*.104),
                 (bodice.locate(a_front, top(a_front, False)-.004, False)[0]+.001, top(a_front, False)-.004, a_front)]
        path: list[V] = []
        for i in range(len(knots)-1):
            p0, p1 = knots[max(i-1, 0)], knots[i]
            p2, p3 = knots[i+1], knots[min(i+2, len(knots)-1)]
            for k in range(7):
                t = k/7
                path.append(tuple(.5*((2.*p1[c])+(-p0[c]+p2[c])*t+(2.*p0[c]-5.*p1[c]+4.*p2[c]-p3[c])*t*t
                                      +(-p0[c]+3.*p1[c]-3.*p2[c]+p3[c])*t*t*t) for c in range(3)))
        path.append(knots[-1])
        sweep(g, "StarryVelvet", frame, path, [(.0042, .0024)]*len(path), segments=12,
              side=lambda i, p: (0., 1., 0.))


def knit_dress(frame: Frame) -> None:
    """Cozy honey-butter cable-knit turtleneck sweater dress with cinnamon belt."""
    g = "KnitDress"
    hanger(frame, g)
    shoulder = shoulder_line(.015)
    neck = .074
    waist = CREST-.36
    cut = Cut(top=neckline(shoulder, neck, .042, .016), shoulder=shoulder,
              hem=lambda a: CREST-.88+.005*cos(a*19.),
              width=curve((0., .214), (.22, .185), (.42, .166), (.72, .196), (1., .215)),
              depth=curve((0., .046), (.42, .048), (.75, .064), (1., .078)),
              crest=.042, folds=((19., .0045, .4), (11., .005, 1.7)),
              growth=lambda v: .3+.7*v, lobes=7, lobe=lambda v: .04*smooth(.4, 1., v),
              power=.62, rows=84, columns=140)
    tailor(g, "KnitCable", frame, cut, 0., .92)
    _, hem = tailor(g, "KnitRib", frame, cut, .92, 1.)
    rim(g, "KnitRib", frame, hem, .0024)
    # Cozy folded ribbed turtleneck collar.
    roll = collar_loop(cut, neck, .009, .012)
    sweep(g, "KnitRib", frame, roll, [(.024, .014)]*len(roll), segments=20, closed=True, side=outward(roll),
          shade=lambda s, th: .86+.14*max(0., sin(th)))
    # Long cozy sleeves with ribbed cuffs.
    for sign in (-1., 1.):
        path = bezier([(-.006, shoulder(.13)-.042, sign*.13), (-.022, shoulder(.21)-.07, sign*.218),
                       (-.042, CREST-.40, sign*.198), (-.062, CREST-.58, sign*.182)], 44)
        sleeve(g, "KnitCable", frame, path,
               lambda s: .018+.038*smooth(0., .24, s)-.015*smooth(.3, 1., s),
               lambda s: .66, gather=.045)
        lead = norm(sub(path[-1], path[-2]))
        start = add(path[-1], mul(lead, -.006))
        cuff = [add(start, mul(lead, .072*k/10)) for k in range(11)]
        rings = sweep(g, "KnitRib", frame, cuff,
                      [(r, r*.70) for r in (.038-.005*smooth(0., .4, k/10) for k in range(11))],
                      segments=42, ripple=lambda s, th: .02*sin(9.*th))
        rim(g, "KnitRib", frame, rings[-1], .0022)
    # Cinnamon leather waist belt with brushed brass buckle.
    belt: list[V] = []
    for k in range(96):
        s = pi*.5+2.*pi*k/96
        belt.append((.052*signed_pow(sin(s), .62), waist, .172*signed_pow(cos(s), .62)))
    sweep(g, "KnitBelt", frame, belt, [(.013, .0036)]*len(belt), segments=12, power=.35, closed=True,
          side=outward(belt))
    bt = cut.locate(0., waist, True)[0]-.008
    buckle = [(bt, waist-.017, -.016), (bt, waist+.017, -.016), (bt, waist+.017, .016), (bt, waist-.017, .016)]
    sweep(g, "KnitBuckle", frame, buckle, [(.0032, .0024)]*4, segments=10, closed=True, side=(1., 0., 0.))


@dataclass(frozen=True)
class RackFrame(Frame):
    """Front-facing hanger coordinates, measured down from its brass rail."""
    height: float
    z: float

    def world(self, p: V) -> V:
        return self.x+p[2],self.height+p[1],self.z-p[0]


def satin_hanger(frame: RackFrame) -> None:
    """One shaped hanger with strap notches and a lower bar with spring clips."""
    g = "SatinRack"
    hook = [(0.,-.077,0.),(0.,-.032,0.),(0.,0.,0.)]
    for k in range(1,41):
        a = (pi+.85)*k/40
        hook.append((.014*(1.-cos(a)),.014*sin(a),0.))
    sweep(g,"Brass",frame,hook,[(.002,.002)]*len(hook),segments=12,side=(0.,0.,1.))
    model.turned(g,"Brass",frame.world((0.,-.061,0.)),.0045,.015,"y",.001)
    wood: Ring = []
    for k in range(81):
        x = (k-40)*.0025
        notch = .004*exp(-((abs(x)-.065)/.006)**2)
        wood.append((0.,-.071-.015*(x/.10)**2-notch,x))
    sweep(g,"Oak",frame,wood,[(.009,.007)]*len(wood),power=.60,segments=16)
    model.box(g,"Brass",frame.world((.011,-.336,0.)),(.205,.006,.006),.0028,"x")
    for side in (-1.,1.):
        x = side*.091
        model.turned(g,"Pearl",frame.world((0.,-.086,side*.10)),.010,.005,"x",.002)
        model.box(g,"Brass",frame.world((.011,-.209,x)),(.003,.255,.003),.001)
        # The two jaws meet on the waistband, with the hinge above it.
        for depth in (-.006,.010):
            model.box(g,"Pearl",frame.world((depth,-.353,x)),(.017,.035,.005),.002)
        model.turned(g,"Brass",frame.world((.002,-.342,x)),.009,.021,"x",.001)
        model.turned(g,"Blush",frame.world((-.009,-.36,x)),.005,.003,"z",.001)
    for k in range(5):
        a = 2.*pi*k/5.
        model.turned(g,"Pearl",frame.world((-.009,-.071+.006*sin(a),.006*cos(a))),.004,.003,"z",.001)
    model.turned(g,"Brass",frame.world((-.011,-.071,0.)),.004,.003,"z",.001)


def hanging_top(frame: RackFrame) -> None:
    """Soft shaped panels, an elastic hem and two continuous over-hanger ribbons."""
    g = "Satin1"
    def edge(x: float, front: bool) -> float:
        inner = min(1.,abs(x)/.065)
        outer = smooth(.065,.101,abs(x))
        depth = .048 if front else .068
        return -.157-depth*(1.-inner**1.7)-.062*outer

    cut = Cut(top=edge,shoulder=lambda x:-.082,
              hem=lambda x:-.284-.008*(1.-(x/.102)**2)+.0014*sin(93.*x),
              width=lambda v:.101-.006*sin(pi*v)-.003*v,
              depth=lambda v:.008+.009*sin(pi*v),
              folds=((134.,.0026,.4),(205.,.0014,1.3),(61.,.003,.9)),
              growth=lambda v:.32+.60*v,rows=32,columns=112)
    neck, lower = tailor(g,"RoseJersey",frame,cut,0.,.87)
    _,hem = tailor(g,"RoseBand",frame,cut,.87,1.)
    for path in (neck,lower,hem):
        rim(g,"RoseBinding",frame,path,.00155)
    for side in (-1.,1.):
        x = .065*side
        a = cut.locate(x,edge(x,True)-.002,True)
        b = cut.locate(x,edge(x,False)-.002,False)
        path = bezier([a,(-.010,-.121,x),(-.009,-.091,x),(-.009,-.08,x)],12)
        path += [(-.009*cos(pi*k/16),-.08+.012*sin(pi*k/16),x) for k in range(1,17)]
        path += bezier([(.009,-.08,x),(.009,-.091,x),(.010,-.121,x),b],12)[1:]
        sweep(g,"RoseBand",frame,path,[(.0013,.004)]*len(path),side=(0.,0.,1.),segments=12,power=.4)
        for dx in (-.0036,.0036):
            trim = [add(p,(0.,0.,dx)) for p in path]
            sweep(g,"RoseBinding",frame,trim,[(.00065,.00065)]*len(trim),segments=8)
    bow(g,"RoseBinding",frame,cut.locate(0.,edge(0.,True)-.004,True),.011,.65)


def hanging_briefs(frame: RackFrame) -> None:
    """Thin bikini hip strap between the clips with curved triangular front and back panels."""
    g = "Satin1"
    cols,rows = 56,32
    band_v = .055
    for front in (True,False):
        sign = -1. if front else 1.
        def panel(u: float, v: float) -> V:
            fall = clamp((v-band_v)/(1.-band_v))
            # Wide open thin-strap sides (36 mm front / 28 mm back) tapering into the
            # curved triangular bikini panels and narrow bottom fold.
            inset = .037 if front else .028
            width = .101-inset*smooth(0.,.065,fall)
            width -= (.079-inset)*sin(fall*pi*.5)**(1.18 if front else 1.55)
            x = width*u
            y = -.358-.132*v-.010*(1.-u*u)*(1.-v)
            edge = sqrt(max(0.,1.-u*u))
            ripple = .0022*sin(106.*x+2.*v)+.0014*sin(184.*x-4.*v)
            depth = (.005+.009*sin(pi*v)+ripple)*edge+.0026*sin(pi*fall)
            return sign*depth*(1.-smooth(.89,1.,v)),y,x

        for material,lo,hi,n in (("RoseBand",0.,band_v,4),("RoseJersey",band_v,1.,rows)):
            pts: Ring = []
            for j in range(n+1):
                v = lo+(hi-lo)*j/n
                pts.extend(panel(2.*i/cols-1.,v) for i in range(cols+1))
            emit(g,material,frame,pts,grid_faces(n,cols),[(p[2],-p[1]) for p in pts],
                 [.86+.14*min(1.,abs(p[0])/.012) for p in pts], [(-sign*.03,p[1],p[2]) for p in pts])
        for v in (0.,band_v):
            edge_path = [panel(2.*i/cols-1.,v) for i in range(cols+1)]
            sweep(g,"RoseBinding",frame,edge_path,[(.0012,.0012)]*len(edge_path),segments=10)
        for side in (-1.,1.):
            binding = [panel(side,band_v+(1.-band_v)*i/rows) for i in range(rows+1)]
            sweep(g,"RoseBinding",frame,binding,[(.0016,.0016)]*len(binding),segments=10)
        if front:
            bow(g,"RoseBinding",frame,panel(0.,band_v*.52),.009,.50)


def satin_rack() -> dict[str, tuple[str, V]]:
    """Three upper and four lower hangers share a single cloth mesh."""
    slots: list[V] = []
    for count,height in ((3,1.916),(4,1.286)):
        model.turned("SatinRack","Brass",(3.06,height,-2.21),.012,.926,"x",.001)
        for sign in (-1.,1.):
            model.turned("SatinRack","Brass",(3.06+.456*sign,height,-2.21),.024,.018,"x",.003)
        for i in range(count):
            x = 3.06+(i-(count-1)*.5)*.888/count
            frame = RackFrame(x,-1,0.,height,-2.196)
            satin_hanger(frame)
            if not slots:
                hanging_top(frame)
                hanging_briefs(frame)
            slots.append((x,height,frame.z))
    return {f"Satin{i+1}": ("Satin1", sub(slot,slots[0])) for i,slot in enumerate(slots) if i}


if __name__ == "__main__":
    # Bank -1 (left wardrobe): Casual tops, cozy knit, sailor, real one-piece swimsuit & strawberry dress.
    hoodie(Frame(3.74, -1, .14))
    cat_tee(Frame(4.016, -1, .14))
    knit_dress(Frame(4.30, -1, .14))
    hoodie(Frame(4.51, -1, .14), sweater=True)
    sailor_top(Frame(4.72, -1, .14))
    swimsuit(Frame(5.00, -1, .18))
    strawberry_dress(Frame(5.28, -1, .14))
    # Bank +1 (right wardrobe): Floral, starry, resort bathing dress, lilac gingham & couture wedding gown.
    sundress(Frame(2.80, 1, .15))
    starry_dress(Frame(3.09, 1, .14))
    swim_dress(Frame(3.35, 1, .16))
    lilac_dress(Frame(3.78, 1, .15))
    wedding_dress(Frame(4.20, 1, .18))
    model.finish("Garments", satin_rack())
