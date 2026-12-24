"""Build ultra-realistic luxury makeup and vanity sets for LIYA's wardrobe shelves in Blender 4.5."""
from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass
from math import atan2, cos, hypot, pi, sin, sqrt
from pathlib import Path
import bmesh
import bpy
from mathutils import Matrix, Vector

BASE = Path(__file__).resolve().parents[1]
OUT = BASE / ".local" / "world"
OUT.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.context.scene.unit_settings.system = "METRIC"

V = tuple[float, float, float]
RGBA = tuple[float, float, float, float]

groups: dict[str, list[bpy.types.Object]] = defaultdict(list)
shades: dict[str, bpy.types.Material] = {}

MATERIAL_TINTS: dict[str, str] = {
    "RoseGold": "eab59c",
    "Lacquer": "fae2e6",
    "PowderPan": "e799a8",
    "LipBullet": "c83652",
    "Bristle": "6e4f45",
    "CrystalGlass": "f7e2e8",
    "VanityMirror": "dce6f2",
    "QuiltedLeather": "f4c4cf",
    "Marble": "faf6f2",
    "SpongeVelvet": "f9d5df",
}


def coords(p: V) -> Vector:
    return Vector((p[0], -p[2], p[1]))


def hex_rgba(code: str, alpha: float = 1.0) -> RGBA:
    raw = bytes.fromhex(code.lstrip("#"))
    # Store linear RGB in FLOAT_COLOR so glTF COLOR_0 decodes to exact shades.
    return ((raw[0] / 255.0) ** 2.2, (raw[1] / 255.0) ** 2.2, (raw[2] / 255.0) ** 2.2, alpha)


def get_material(name: str) -> bpy.types.Material:
    if name in shades:
        return shades[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    r, g, b, _ = hex_rgba(MATERIAL_TINTS[name])
    mat.diffuse_color = (r, g, b, 1.0)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.25 if name in ("RoseGold", "CrystalGlass", "Lacquer") else 0.55
        if name in ("RoseGold", "VanityMirror"):
            bsdf.inputs["Metallic"].default_value = 0.9
    shades[name] = mat
    return mat


@dataclass(frozen=True)
class Pose:
    group: str
    origin: Vector
    basis: Matrix  # 3x3 rotation in Godot coordinates (x, y, z), det = +1

    def apply(self, p: V) -> V:
        v = self.origin + self.basis @ Vector(p)
        return (v.x, v.y, v.z)

    def child(self, offset: V, yaw: float = 0.0, pitch: float = 0.0, roll: float = 0.0) -> Pose:
        rot = (
            Matrix.Rotation(yaw, 3, "Y")
            @ Matrix.Rotation(pitch, 3, "X")
            @ Matrix.Rotation(roll, 3, "Z")
        )
        return Pose(self.group, self.origin + self.basis @ Vector(offset), self.basis @ rot)


def shelf_pose(group: str, x: float, y: float, z: float, front: float) -> Pose:
    # front = -1.0 faces -Z (right tower); front = +1.0 faces +Z (left wardrobe shelf).
    yaw = pi if front < 0.0 else 0.0
    return Pose(group, Vector((x, y, z)), Matrix.Rotation(yaw, 3, "Y"))


def emit_mesh(
    pose: Pose,
    mat: str,
    points: list[V],
    faces: list[tuple[int, ...]],
    color: RGBA,
    uvs: list[tuple[float, float]] | None = None,
    smooth: bool = True,
    bevel: float = 0.0,
    vert_colors: list[RGBA] | None = None,
) -> None:
    world_pts = [coords(pose.apply(p)) for p in points]
    mesh = bpy.data.meshes.new(pose.group)
    mesh.from_pydata(world_pts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    uv_layer = bm.loops.layers.uv.new("UVMap")
    if uvs is not None:
        for face in bm.faces:
            for loop in face.loops:
                u, v = uvs[loop.vert.index]
                loop[uv_layer].uv = (u, v)
    else:
        for face in bm.faces:
            for loop in face.loops:
                co = loop.vert.co
                loop[uv_layer].uv = ((co.x - co.y) * 4.0 + 0.5, co.z * 4.0)
    if bevel > 0.0:
        sharp = [e for e in bm.edges if e.calc_face_angle(0.0) > 0.42]
        if sharp:
            bmesh.ops.bevel(
                bm, geom=sharp, offset=bevel, segments=2, profile=0.5,
                affect="EDGES", clamp_overlap=True,
            )
            if uvs is None:
                for face in bm.faces:
                    for loop in face.loops:
                        co = loop.vert.co
                        loop[uv_layer].uv = ((co.x - co.y) * 4.0 + 0.5, co.z * 4.0)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    colour = mesh.color_attributes.new("Tint", "FLOAT_COLOR", "POINT")
    for idx in range(len(mesh.vertices)):
        c = vert_colors[idx] if (vert_colors is not None and idx < len(vert_colors)) else color
        colour.data[idx].color = c
    mesh.color_attributes.active_color = colour
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    mesh.update()
    obj = bpy.data.objects.new(pose.group, mesh)
    obj.data.materials.append(get_material(mat))
    bpy.context.collection.objects.link(obj)
    groups[pose.group].append(obj)


# ----------------------------------------------------------------- Primitives

def rounded_box(
    pose: Pose,
    mat: str,
    size: V,
    color: RGBA,
    bevel: float = 0.0018,
    smooth: bool = True,
    uv_scale: float = 8.0,
) -> None:
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    # Center vertically so y=0 is bottom of box!
    pts = [
        (sx * hx, hy + sy * hy, sz * hz)
        for sz in (-1.0, 1.0)
        for sy in (-1.0, 1.0)
        for sx in (-1.0, 1.0)
    ]
    faces = [
        (0, 1, 3, 2),
        (4, 6, 7, 5),
        (0, 4, 5, 1),
        (2, 3, 7, 6),
        (0, 2, 6, 4),
        (1, 5, 7, 3),
    ]
    uvs = [((p[0] + p[2]) * uv_scale + 0.5, p[1] * uv_scale) for p in pts]
    emit_mesh(pose, mat, pts, faces, color, uvs=None if bevel > 0.0 else uvs, smooth=smooth, bevel=bevel)


def lathe_y(
    pose: Pose,
    mat: str,
    profile: list[tuple[float, float]],
    color: RGBA,
    segments: int = 24,
    rx_scale: float = 1.0,
    rz_scale: float = 1.0,
    power: float = 1.0,
    smooth: bool = True,
) -> None:
    """Revolve (radius, y) around local +Y with optional superellipse cross-section."""
    pts: list[V] = []
    uvs: list[tuple[float, float]] = []
    rings: list[list[int]] = []
    y_min = min(y for _, y in profile)
    y_span = max(max(y for _, y in profile) - y_min, 1e-5)

    def spow(val: float, e: float) -> float:
        return (1.0 if val >= 0.0 else -1.0) * (abs(val) ** e)

    for r, y in profile:
        v_coord = (y - y_min) / y_span
        if r <= 1e-6:
            idx = len(pts)
            pts.append((0.0, y, 0.0))
            uvs.append((0.5, v_coord))
            rings.append([idx])
        else:
            start = len(pts)
            for i in range(segments):
                a = 2.0 * pi * i / segments
                cx = spow(cos(a), power) * r * rx_scale
                cz = spow(sin(a), power) * r * rz_scale
                pts.append((cx, y, cz))
                uvs.append((i / segments, v_coord))
            rings.append(list(range(start, start + segments)))

    faces: list[tuple[int, ...]] = []
    if len(rings[0]) > 1:
        faces.append(tuple(rings[0]))
    if len(rings[-1]) > 1:
        faces.append(tuple(reversed(rings[-1])))
    for r0, r1 in zip(rings, rings[1:]):
        if len(r0) == 1 and len(r1) > 1:
            p = r0[0]
            for i in range(segments):
                faces.append((p, r1[i], r1[(i + 1) % segments]))
        elif len(r0) > 1 and len(r1) == 1:
            p = r1[0]
            for i in range(segments):
                faces.append((r0[i], p, r0[(i + 1) % segments]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                j = (i + 1) % segments
                faces.append((r0[i], r1[i], r1[j], r0[j]))
    emit_mesh(pose, mat, pts, faces, color, uvs=uvs, smooth=smooth)


def tube_path(
    pose: Pose,
    mat: str,
    path: list[V],
    radii: list[float],
    color: RGBA,
    sides: int = 10,
    closed: bool = False,
) -> None:
    if closed:
        path = path + [path[0]]
        radii = radii + [radii[0]]
    pts: list[V] = []
    uvs: list[tuple[float, float]] = []
    rings: list[list[int]] = []
    up = Vector((0.0, 1.0, 0.0))
    n = len(path)
    for i, p in enumerate(path):
        prev_p = Vector(path[(i - 1) % (n - 1)] if closed else path[max(0, i - 1)])
        next_p = Vector(path[(i + 1) % (n - 1)] if closed else path[min(n - 1, i + 1)])
        tang = (next_p - prev_p).normalized()
        if tang.length < 1e-6:
            tang = Vector((0.0, 1.0, 0.0))
        ref = up if abs(tang.dot(up)) < 0.92 else Vector((1.0, 0.0, 0.0))
        side = tang.cross(ref).normalized()
        norm = side.cross(tang).normalized()
        start = len(pts)
        r = radii[i]
        v_t = i / max(1, n - 1)
        for s in range(sides):
            a = 2.0 * pi * s / sides
            off = (side * cos(a) + norm * sin(a)) * r
            pts.append((p[0] + off.x, p[1] + off.y, p[2] + off.z))
            uvs.append((s / sides, v_t))
        rings.append(list(range(start, start + sides)))
    faces: list[tuple[int, ...]] = []
    if not closed:
        faces.append(tuple(rings[0]))
        faces.append(tuple(reversed(rings[-1])))
    limit = n - 1
    for i in range(limit):
        r0 = rings[i]
        r1 = rings[0] if (closed and i == limit - 1) else rings[i + 1]
        for s in range(sides):
            ns = (s + 1) % sides
            faces.append((r0[s], r1[s], r1[ns], r0[ns]))
    emit_mesh(pose, mat, pts, faces, color, uvs=uvs, smooth=True)


def flat_disc(
    pose: Pose,
    mat: str,
    rx: float,
    rz: float,
    height: float,
    color: RGBA,
    segments: int = 28,
    dome: float = 0.0,
    power: float = 1.0,
) -> None:
    """Thin tablet/mirror/pan with clean planar top UV in [0, 1] x [0, 1]."""
    def spow(val: float, e: float) -> float:
        return (1.0 if val >= 0.0 else -1.0) * (abs(val) ** e)

    pts: list[V] = []
    uvs: list[tuple[float, float]] = []
    # Bottom centre + ring, intermediate ring, top ring + domed centre
    pts.append((0.0, 0.0, 0.0))
    uvs.append((0.5, 0.5))
    bot_start = len(pts)
    for i in range(segments):
        a = 2.0 * pi * i / segments
        ux, uz = spow(cos(a), power), spow(sin(a), power)
        pts.append((ux * rx, 0.0, uz * rz))
        uvs.append((0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
    top_outer = len(pts)
    for i in range(segments):
        a = 2.0 * pi * i / segments
        ux, uz = spow(cos(a), power), spow(sin(a), power)
        pts.append((ux * rx, height, uz * rz))
        uvs.append((0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
    mid_ring = len(pts)
    for i in range(segments):
        a = 2.0 * pi * i / segments
        ux, uz = spow(cos(a), power) * 0.55, spow(sin(a), power) * 0.55
        pts.append((ux * rx, height + dome * 0.72, uz * rz))
        uvs.append((0.5 + 0.275 * cos(a), 0.5 + 0.275 * sin(a)))
    top_center = len(pts)
    pts.append((0.0, height + dome, 0.0))
    uvs.append((0.5, 0.5))

    faces: list[tuple[int, ...]] = []
    for i in range(segments):
        j = (i + 1) % segments
        faces.append((0, bot_start + j, bot_start + i))
        faces.append((bot_start + i, bot_start + j, top_outer + j, top_outer + i))
        faces.append((top_outer + i, top_outer + j, mid_ring + j, mid_ring + i))
        faces.append((mid_ring + i, mid_ring + j, top_center))
    emit_mesh(pose, mat, pts, faces, color, uvs=uvs, smooth=True)


def satin_bow(pose: Pose, color: RGBA, scale: float = 0.016) -> None:
    lathe_y(
        pose.child((0.0, 0.0, 0.0), pitch=pi * 0.5),
        "Lacquer",
        [(0.0, -0.18 * scale), (0.22 * scale, -0.12 * scale), (0.22 * scale, 0.12 * scale), (0.0, 0.18 * scale)],
        color, segments=12,
    )
    for side in (-1.0, 1.0):
        loop = [
            (0.0, 0.0, 0.0),
            (side * 0.55 * scale, 0.34 * scale, 0.08 * scale),
            (side * 1.05 * scale, 0.20 * scale, 0.04 * scale),
            (side * 0.96 * scale, -0.22 * scale, 0.04 * scale),
            (0.0, -0.04 * scale, 0.0),
        ]
        tube_path(pose, "Lacquer", loop, [0.07 * scale, 0.16 * scale, 0.20 * scale, 0.15 * scale, 0.06 * scale], color, sides=8)
        tail = [
            (side * 0.12 * scale, -0.05 * scale, 0.02 * scale),
            (side * 0.45 * scale, -0.55 * scale, 0.07 * scale),
            (side * 0.72 * scale, -1.05 * scale, 0.09 * scale),
        ]
        tube_path(pose, "Lacquer", tail, [0.09 * scale, 0.12 * scale, 0.05 * scale], color, sides=6)


# --------------------------------------------------------- Luxury Makeup Items

ROSE_GOLD = hex_rgba("eeb59e", 1.0)
CHAMPAGNE_GOLD = hex_rgba("edd19e", 1.0)
CHROME_SILVER = hex_rgba("e2e7ee", 1.0)
PIANO_BLACK = hex_rgba("1e1a1d", 1.0)
IVORY_ENAMEL = hex_rgba("fcf5ee", 1.0)
SAKURA_SHELL = hex_rgba("f9ced9", 1.0)
BLUSH_CASE = hex_rgba("f2b3c4", 1.0)
MIRROR_TINT = hex_rgba("e6eef8", 1.0)


def vanity_tray(
    pose: Pose,
    width: float,
    depth: float,
    marble: bool = False,
    oval: bool = False,
) -> float:
    """Mirrored rose-gold gallery tray or oval Carrara marble vanity tray. Returns top Y."""
    pwr = 1.0 if oval else 0.32
    rx, rz = width * 0.5, depth * 0.5
    # Four tiny brass ball feet
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            fx = sx * rx * (0.66 if oval else 0.82)
            fz = sz * rz * (0.66 if oval else 0.82)
            lathe_y(
                pose.child((fx, 0.0, fz)),
                "RoseGold",
                [(0.0, 0.0), (0.005, 0.002), (0.006, 0.0045), (0.004, 0.007), (0.0, 0.008)],
                ROSE_GOLD, segments=10,
            )
    if marble:
        flat_disc(pose.child((0.0, 0.004, 0.0)), "Marble", rx, rz, 0.011, hex_rgba("faf6f1", 1.0), 40, dome=0.0005, power=pwr)
        ring_pts = []
        steps = 40
        for i in range(steps):
            a = 2.0 * pi * i / steps
            ca, sa = cos(a), sin(a)
            ux = (1.0 if ca >= 0 else -1.0) * (abs(ca) ** pwr)
            uz = (1.0 if sa >= 0 else -1.0) * (abs(sa) ** pwr)
            ring_pts.append((ux * (rx + 0.0018), 0.010, uz * (rz + 0.0018)))
        tube_path(pose, "RoseGold", ring_pts, [0.0028] * steps, CHAMPAGNE_GOLD, sides=8, closed=True)
        return 0.0155
    else:
        flat_disc(pose.child((0.0, 0.004, 0.0)), "RoseGold", rx + 0.004, rz + 0.004, 0.005, ROSE_GOLD, 40, power=pwr)
        flat_disc(pose.child((0.0, 0.009, 0.0)), "VanityMirror", rx - 0.002, rz - 0.002, 0.0025, MIRROR_TINT, 40, power=pwr)
        # Raised double gallery wire rail on miniature corner/perimeter posts
        steps = 40
        rail_lo: list[V] = []
        rail_hi: list[V] = []
        for i in range(steps):
            a = 2.0 * pi * i / steps
            ca, sa = cos(a), sin(a)
            ux = (1.0 if ca >= 0 else -1.0) * (abs(ca) ** pwr)
            uz = (1.0 if sa >= 0 else -1.0) * (abs(sa) ** pwr)
            rail_lo.append((ux * rx, 0.014, uz * rz))
            rail_hi.append((ux * rx, 0.025, uz * rz))
        tube_path(pose, "RoseGold", rail_lo, [0.0018] * steps, ROSE_GOLD, sides=7, closed=True)
        tube_path(pose, "RoseGold", rail_hi, [0.0022] * steps, ROSE_GOLD, sides=7, closed=True)
        for k in range(8):
            idx = (k * steps) // 8
            px, _, pz = rail_lo[idx]
            lathe_y(
                pose.child((px, 0.009, pz)),
                "RoseGold",
                [(0.0025, 0.0), (0.0022, 0.016), (0.0038, 0.0185), (0.0, 0.0205)],
                ROSE_GOLD, segments=8,
            )
        return 0.0115


def open_eyeshadow_palette(
    pose: Pose,
    width: float,
    depth: float,
    cols: int,
    rows: int,
    palette_colors: list[tuple[str, float]],
    case_hex: str = "f8ceda",
    trim_gold: RGBA = ROSE_GOLD,
    open_deg: float = 106.0,
    round_pans: bool = False,
) -> None:
    """Luxury hinged eyeshadow palette with interior mirror, pressed matte/shimmer pans & dual brush."""
    case_col = hex_rgba(case_hex, 1.0)
    h_base = 0.011
    # Outer lower palette body + gold rim bezel
    rounded_box(pose, "Lacquer", (width, h_base, depth), case_col, bevel=0.0025)
    rounded_box(pose.child((0.0, h_base - 0.0015, 0.0)), "RoseGold", (width + 0.002, 0.0025, depth + 0.002), trim_gold, bevel=0.0008)
    # Front magnetic gold clasp
    rounded_box(pose.child((0.0, 0.003, depth * 0.5 + 0.0015)), "RoseGold", (0.024, 0.007, 0.004), trim_gold, bevel=0.001)

    # Recessed pan deck
    brush_slot_d = 0.018
    pan_area_d = depth - 0.022 - brush_slot_d
    pan_z_center = -brush_slot_d * 0.5 + 0.002
    pan_area_w = width - 0.022
    cell_w = pan_area_w / cols
    cell_d = pan_area_d / rows

    idx = 0
    for r in range(rows):
        for c in range(cols):
            px = -pan_area_w * 0.5 + (c + 0.5) * cell_w
            pz = pan_z_center - pan_area_d * 0.5 + (r + 0.5) * cell_d
            shade_hex, mode = palette_colors[idx % len(palette_colors)]
            idx += 1
            pw = cell_w * 0.41
            pd = cell_d * 0.40
            pwr = 1.0 if round_pans else 0.35
            flat_disc(
                pose.child((px, h_base - 0.0002, pz)),
                "RoseGold", pw + 0.0016, pd + 0.0016, 0.0016, trim_gold, 20, power=pwr,
            )
            flat_disc(
                pose.child((px, h_base + 0.0006, pz)),
                "PowderPan", pw, pd, 0.0018, hex_rgba(shade_hex, mode), 22, dome=0.0014, power=pwr,
            )

    # Dual-ended palette eyeshadow brush resting in front recess
    bz = depth * 0.5 - 0.014
    bw = pan_area_w * 0.76
    rounded_box(pose.child((0.0, h_base - 0.0005, bz)), "Lacquer", (bw + 0.014, 0.0016, 0.011), PIANO_BLACK, bevel=0.0005)
    tube_path(
        pose, "Lacquer",
        [(-bw * 0.28, h_base + 0.0032, bz), (bw * 0.28, h_base + 0.0032, bz)],
        [0.0024, 0.0024], IVORY_ENAMEL, sides=10,
    )
    for side in (-1.0, 1.0):
        tube_path(
            pose, "RoseGold",
            [(side * bw * 0.26, h_base + 0.0032, bz), (side * bw * 0.37, h_base + 0.0032, bz)],
            [0.0025, 0.0022], trim_gold, sides=10,
        )
        b_pose = pose.child((side * bw * 0.37, h_base + 0.0032, bz), roll=-side * pi * 0.5)
        lathe_y(
            b_pose, "Bristle",
            [(0.0021, 0.0), (0.0033, 0.005), (0.0036, 0.010), (0.0024, 0.014), (0.0, 0.016)],
            hex_rgba("f6d5df", 1.0), segments=12, rz_scale=0.62,
        )

    # Cylindrical gold rear hinge + tilted upper mirror lid
    hinge_z = -depth * 0.5 + 0.003
    tube_path(
        pose, "RoseGold",
        [(-width * 0.44, h_base, hinge_z), (width * 0.44, h_base, hinge_z)],
        [0.0032, 0.0032], trim_gold, sides=12,
    )
    # Lid starts flat with hinge at z=0 extending +z by `depth`, then pitches up by -(180 - open_deg) or open_deg from closed:
    # Closed lid extends from hinge_z toward +Z (pitch = 0). Opening swings lid upward and slightly back by `open_deg` around X:
    # At pitch = -open_deg (around +X: +Z rotates toward +Y! Let's check: R_x(theta) sends (0,0,1) -> (0, -sin(theta), cos(theta))).
    # So to rotate (0,0,+depth) UP to +Y and slightly BACK toward -Z (angle > 90 deg), sin(theta) must be negative -> pitch = -radians(open_deg)!
    lid_pose = pose.child((0.0, h_base + 0.002, hinge_z), pitch=-open_deg * pi / 180.0)
    lid_center = lid_pose.child((0.0, 0.0, depth * 0.5))
    rounded_box(lid_center, "Lacquer", (width, 0.007, depth), case_col, bevel=0.0022)
    # When opened > 90 deg, the underside of the lid ( originally y = 0, normal -Y ) faces FORWARD (+Z) and slightly DOWN!
    # Let's check R_x(-106 deg) applied to local -Y = (0, -1, 0):
    # R_x(theta) * (0, y, z) = (0, y*cos - z*sin, y*sin + z*cos).
    # For y = -1, z = 0, theta = -106 deg: cos(-106) = -0.275, sin(-106) = -0.961 -> (0, +0.275, +0.961) -> FACING DIRECTLY FORWARD (+Z) AND SLIGHTLY UP!!
    # So placing the mirror on the local underside (pitched by pi around X so its +Y top normal points along local -Y!) puts the mirror facing straight toward the viewer!
    mirror_pose = lid_center.child((0.0, 0.0002, 0.0), pitch=pi)
    flat_disc(mirror_pose, "RoseGold", width * 0.45, depth * 0.43, 0.0012, trim_gold, 28, power=0.22)
    flat_disc(mirror_pose.child((0.0, 0.0008, 0.0)), "VanityMirror", width * 0.425, depth * 0.405, 0.0010, MIRROR_TINT, 28, power=0.22)


def hollow_rim(pose: Pose, radius: float, y: float, tube_r: float = 0.0022, metal: RGBA = ROSE_GOLD, segs: int = 28) -> None:
    ring = [(radius * cos(2.0 * pi * i / segs), y, radius * sin(2.0 * pi * i / segs)) for i in range(segs)]
    tube_path(pose, "RoseGold", ring, [tube_r] * segs, metal, sides=8, closed=True)


def round_powder_compact(
    pose: Pose,
    radius: float,
    case_hex: str,
    pan_hex: str,
    pan_mode: float,
    is_cushion: bool = False,
    open_deg: float = 104.0,
) -> None:
    """Open luxury blush, starburst highlighter, or cushion foundation compact with puff."""
    case_col = hex_rgba(case_hex, 1.0)
    h = 0.013 if not is_cushion else 0.019
    lathe_y(
        pose, "Lacquer",
        [(0.0, 0.0), (radius * 0.88, 0.0), (radius, 0.003), (radius, h - 0.002), (radius * 0.94, h), (0.0, h)],
        case_col, segments=32,
    )
    hollow_rim(pose, radius * 0.98, h - 0.001, 0.0022, CHAMPAGNE_GOLD, 32)
    if is_cushion:
        flat_disc(pose.child((0.0, h + 0.0005, 0.0)), "SpongeVelvet", radius * 0.77, radius * 0.77, 0.0022, hex_rgba(pan_hex, 0.9), 28, dome=0.0015)
        # Plump velvet ribbon makeup puff resting beside the front rim
        puff = pose.child((radius * 0.55, 0.0, radius * 0.85), yaw=0.35, roll=-0.16)
        lathe_y(
            puff, "SpongeVelvet",
            [(0.0, 0.0), (radius * 0.58, 0.001), (radius * 0.65, 0.0045), (radius * 0.58, 0.0085), (0.0, 0.0095)],
            hex_rgba("fff7f2", 1.0), segments=24,
        )
        rounded_box(puff.child((0.0, 0.0088, 0.0)), "Lacquer", (radius * 1.26, 0.0018, 0.009), SAKURA_SHELL, bevel=0.0004)
    else:
        flat_disc(
            pose.child((0.0, h + 0.0004, 0.0)),
            "PowderPan", radius * 0.79, radius * 0.79, 0.0022, hex_rgba(pan_hex, pan_mode), 32, dome=0.0022,
        )

    hinge_z = -radius * 0.95
    lid_hinge = pose.child((0.0, h + 0.0015, hinge_z), pitch=-open_deg * pi / 180.0)
    lid_c = lid_hinge.child((0.0, 0.0, radius * 0.95))
    lathe_y(
        lid_c, "Lacquer",
        [(0.0, 0.0), (radius * 0.96, 0.0), (radius, 0.002), (radius * 0.95, 0.0065), (radius * 0.62, 0.0085), (0.0, 0.009)],
        case_col, segments=32,
    )
    hollow_rim(lid_c, radius * 0.98, 0.0015, 0.0018, CHAMPAGNE_GOLD, 32)
    m_pose = lid_c.child((0.0, 0.0002, 0.0), pitch=pi)
    flat_disc(m_pose, "VanityMirror", radius * 0.80, radius * 0.80, 0.0012, MIRROR_TINT, 28)


def bullet_lipstick(
    pose: Pose,
    shade_hex: str,
    case_hex: str = "1e1a1d",
    uncapped: bool = True,
    square_case: bool = False,
    metal: RGBA = ROSE_GOLD,
) -> None:
    """Luxury lipstick with chiseled teardrop bullet tip (when uncapped) & matching cap."""
    pwr = 0.35 if square_case else 1.0
    r = 0.0108
    case_col = hex_rgba(case_hex, 1.0)
    # Lower weighted base + gold waist collar
    lathe_y(
        pose, "Lacquer",
        [(0.0, 0.0), (r, 0.0), (r, 0.031), (r * 0.93, 0.032)],
        case_col, segments=24, power=pwr,
    )
    lathe_y(
        pose, "RoseGold",
        [(r * 0.95, 0.030), (r * 1.03, 0.0315), (r * 1.03, 0.0375), (r * 0.88, 0.0385)],
        metal, segments=24, power=pwr,
    )
    if not uncapped:
        lathe_y(
            pose, "Lacquer",
            [(r * 0.94, 0.038), (r * 1.01, 0.039), (r * 1.01, 0.079), (r * 0.94, 0.082), (0.0, 0.0825)],
            case_col, segments=24, power=pwr,
        )
        lathe_y(
            pose, "RoseGold",
            [(0.0, 0.0822), (r * 0.55, 0.0828), (0.0, 0.0834)],
            metal, segments=18, power=pwr,
        )
        return

    # Gold inner twist barrel
    br = r * 0.80
    lathe_y(
        pose, "RoseGold",
        [(br, 0.038), (br, 0.057), (br * 0.93, 0.058), (0.0, 0.058)],
        metal, segments=24,
    )
    # Sculpted chiseled slanted lipstick bullet!
    wr = br * 0.80
    rings_n = 12
    segs = 24
    pts: list[V] = []
    uvs: list[tuple[float, float]] = []
    ring_ids: list[list[int]] = []
    for ir in range(rings_n + 1):
        t = ir / rings_n
        start = len(pts)
        rad = wr * (1.0 - 0.14 * (t ** 2.2))
        for j in range(segs):
            a = 2.0 * pi * j / segs
            # Classic angled teardrop bevel facing forward (+Z)
            cz = sin(a)
            cx = cos(a)
            top_bevel_y = 0.083 - 0.0095 * cz
            y = 0.056 + (top_bevel_y - 0.056) * t
            pts.append((cx * rad, y, cz * rad))
            uvs.append((j / segs, t))
        ring_ids.append(list(range(start, start + segs)))
    # Smoothly domed bevel cap center
    apex = len(pts)
    pts.append((0.0, 0.0838, -0.0012))
    uvs.append((0.5, 1.0))
    faces: list[tuple[int, ...]] = []
    for ir in range(rings_n):
        r0, r1 = ring_ids[ir], ring_ids[ir + 1]
        for j in range(segs):
            nj = (j + 1) % segs
            faces.append((r0[j], r1[j], r1[nj], r0[nj]))
    top_r = ring_ids[-1]
    for j in range(segs):
        faces.append((top_r[j], top_r[(j + 1) % segs], apex))
    emit_mesh(pose, "LipBullet", pts, faces, hex_rgba(shade_hex, 1.0), uvs=uvs, smooth=True)


def lipstick_cap_standing(pose: Pose, case_hex: str, square_case: bool = False, metal: RGBA = ROSE_GOLD) -> None:
    pwr = 0.35 if square_case else 1.0
    r = 0.0109
    lathe_y(
        pose, "Lacquer",
        [(r * 0.90, 0.0), (r, 0.001), (r, 0.041), (r * 0.93, 0.044), (0.0, 0.0445)],
        hex_rgba(case_hex, 1.0), segments=22, power=pwr,
    )
    lathe_y(pose, "RoseGold", [(r * 0.88, 0.0), (r * 1.02, 0.0015), (r * 1.02, 0.004), (r * 0.88, 0.0045)], metal, segments=22, power=pwr)


def lip_gloss_vial(pose: Pose, shade_hex: str, square: bool = True, open_wand: bool = False) -> None:
    pwr = 0.32 if square else 1.0
    r = 0.0112
    # Thick crystal glass vial showing rich inner gloss fill (alpha=0.22 signals clear glass w/ liquid fill)
    lathe_y(
        pose, "CrystalGlass",
        [(0.0, 0.0), (r * 0.95, 0.0), (r, 0.003), (r, 0.062), (r * 0.72, 0.066), (r * 0.56, 0.073), (0.0, 0.073)],
        hex_rgba(shade_hex, 0.22), segments=24, power=pwr,
    )
    lathe_y(
        pose, "RoseGold",
        [(r * 0.62, 0.064), (r * 0.92, 0.065), (r * 0.92, 0.071), (r * 0.62, 0.072)],
        ROSE_GOLD, segments=24, power=pwr,
    )
    if not open_wand:
        lathe_y(
            pose, "Lacquer",
            [(r * 0.88, 0.071), (r * 0.93, 0.072), (r * 0.90, 0.106), (0.0, 0.108)],
            SAKURA_SHELL, segments=24, power=pwr,
        )
    else:
        wand = pose.child((0.020, 0.0, 0.006), roll=-0.28, pitch=0.10)
        lathe_y(
            wand, "Lacquer",
            [(0.0, 0.0), (r * 0.86, 0.001), (r * 0.90, 0.034), (0.0, 0.035)],
            SAKURA_SHELL, segments=20, power=pwr,
        )
        tube_path(wand, "Lacquer", [(0.0, 0.035, 0.0), (0.0, 0.082, 0.0)], [0.0018, 0.0016], IVORY_ENAMEL, sides=8)
        doe = wand.child((0.0, 0.082, 0.0), pitch=0.28)
        lathe_y(
            doe, "LipBullet",
            [(0.0016, 0.0), (0.0032, 0.004), (0.0028, 0.011), (0.0, 0.014)],
            hex_rgba(shade_hex, 1.0), segments=12, rz_scale=0.68,
        )


def nail_polish_bottle(pose: Pose, shade_hex: str, round_bottle: bool = False) -> None:
    pwr = 1.0 if round_bottle else 0.30
    rx = 0.0155
    rz = 0.0155 if round_bottle else 0.0125
    lathe_y(
        pose, "CrystalGlass",
        [(0.0, 0.0), (1.0, 0.0), (1.05, 0.004), (1.02, 0.036), (0.85, 0.041), (0.38, 0.045), (0.38, 0.052), (0.0, 0.052)],
        hex_rgba(shade_hex, 0.24), segments=24, rx_scale=rx, rz_scale=rz, power=pwr,
    )
    lathe_y(
        pose, "RoseGold",
        [(0.0065, 0.049), (0.0072, 0.050), (0.0062, 0.082), (0.0, 0.0835)],
        CHAMPAGNE_GOLD, segments=18,
    )


def makeup_brush(
    pose: Pose,
    handle_len: float,
    ferrule_len: float,
    bristle_len: float,
    bristle_rx: float,
    bristle_rz: float,
    style: str = "dome",
    handle_hex: str = "faf1eb",
    tip_dust_hex: str = "f6cdd8",
) -> None:
    """Realistic tapered wooden handle, crimped rose-gold ferrule, and two-tone bristle head."""
    # Handle from y = 0 up to handle_len
    r_base = min(0.0062, max(0.0028, bristle_rx * 0.42))
    lathe_y(
        pose, "Lacquer",
        [
            (0.0, 0.0),
            (r_base * 0.72, 0.003),
            (r_base * 1.05, handle_len * 0.28),
            (r_base * 0.92, handle_len * 0.72),
            (r_base * 0.85, handle_len),
        ],
        hex_rgba(handle_hex, 1.0), segments=14,
    )
    # Double-crimped rose-gold ferrule
    fy = handle_len
    r_fer_top = max(r_base * 0.88, min(0.0095, bristle_rx * 0.62))
    lathe_y(
        pose, "RoseGold",
        [
            (r_base * 0.87, fy),
            (r_base * 0.92, fy + ferrule_len * 0.18),
            (r_base * 0.84, fy + ferrule_len * 0.23),
            (r_base * 0.94, fy + ferrule_len * 0.28),
            (r_fer_top, fy + ferrule_len),
            (0.0, fy + ferrule_len),
        ],
        ROSE_GOLD, segments=16,
        rz_scale=max(0.45, bristle_rz / max(bristle_rx, 1e-4)) if style in ("fan", "flat") else 1.0,
    )
    # Sculpted bristle head with UV.y running 0 (root) -> 1 (dipped plush tip!)
    by = fy + ferrule_len * 0.96
    segs = 18
    rows = 9
    pts: list[V] = []
    uvs: list[tuple[float, float]] = []
    rings: list[list[int]] = []
    for ir in range(rows + 1):
        t = ir / rows
        if style == "fan":
            wx = r_fer_top * 0.55 + (bristle_rx - r_fer_top * 0.55) * (t ** 0.72)
            wz = 0.0022 * (1.0 - 0.35 * t)
            arch = 0.006 * sin(pi * 0.5 * t)
        elif style == "taper":
            swell = sin(pi * (0.18 + 0.76 * t))
            wx = r_fer_top + (bristle_rx - r_fer_top) * swell * (1.0 - 0.55 * t * t)
            wz = wx * (bristle_rz / max(bristle_rx, 1e-4))
            arch = 0.0
        else:
            # Plush dome / angled blush / kabuki
            swell = sin(pi * (0.16 + 0.78 * t)) ** 0.75
            wx = r_fer_top * (1.0 - t) + bristle_rx * swell
            wz = r_fer_top * (1.0 - t) + bristle_rz * swell
            arch = 0.0
        start = len(pts)
        for j in range(segs):
            a = 2.0 * pi * j / segs
            cx, cz = cos(a) * wx, sin(a) * wz
            slant = 0.006 * (cx / max(wx, 1e-4)) * t if style == "angled" else 0.0
            fan_drop = -0.005 * (cx / max(wx, 1e-4)) ** 2 * t if style == "fan" else 0.0
            y = by + bristle_len * t + slant + fan_drop + arch * 0.0
            pts.append((cx, y, cz))
            uvs.append((j / segs, t))
        rings.append(list(range(start, start + segs)))
    apex = len(pts)
    pts.append((0.0025 if style == "angled" else 0.0, by + bristle_len * 1.04, 0.0))
    uvs.append((0.5, 1.0))
    faces: list[tuple[int, ...]] = []
    for ir in range(rows):
        r0, r1 = rings[ir], rings[ir + 1]
        for j in range(segs):
            nj = (j + 1) % segs
            faces.append((r0[j], r1[j], r1[nj], r0[nj]))
    for j in range(segs):
        faces.append((rings[-1][j], rings[-1][(j + 1) % segs], apex))
    emit_mesh(pose, "Bristle", pts, faces, hex_rgba(tip_dust_hex, 1.0), uvs=uvs, smooth=True)


def brush_cup_bouquet(
    pose: Pose,
    cup_r: float,
    cup_h: float,
    crystal: bool = False,
    full_set: bool = True,
) -> None:
    """Fluted porcelain or brass-trimmed crystal cup holding a fanned bouquet of makeup brushes."""
    mat = "CrystalGlass" if crystal else "Marble"
    col = hex_rgba("f9e9ef", 0.08) if crystal else hex_rgba("fcf7f2", 1.0)
    segs = 28 if not crystal else 8
    lathe_y(
        pose, mat,
        [
            (0.0, 0.0), (cup_r * 0.90, 0.0), (cup_r * 0.96, 0.005),
            (cup_r, cup_h - 0.002), (cup_r * 0.86, cup_h),
            (cup_r * 0.82, 0.014), (0.0, 0.014),
        ],
        col, segments=segs,
    )
    hollow_rim(pose, cup_r * 0.93, cup_h, 0.0026, ROSE_GOLD, segs)
    specs = [
        # (dx, dz, pitch, roll, h_len, f_len, b_len, brx, brz, style, handle_hex, dust_hex)
        (0.000, -0.004, -0.06,  0.03, 0.095, 0.034, 0.040, 0.021, 0.019, "dome",   "faf1eb", "f7d6df"),
        (-0.012, 0.005,  0.11,  0.18, 0.090, 0.032, 0.034, 0.016, 0.013, "angled", "f7ccd8", "f49cb2"),
        (0.013,  0.004,  0.10, -0.19, 0.092, 0.032, 0.034, 0.025, 0.004, "fan",    "faf1eb", "fce7b8"),
        (-0.008,-0.011, -0.14,  0.14, 0.088, 0.030, 0.032, 0.014, 0.014, "taper",  "241d20", "e8b7c8"),
        (0.010, -0.010, -0.13, -0.15, 0.086, 0.030, 0.028, 0.012, 0.008, "dome",   "f7ccd8", "d6a4c4"),
        (0.002,  0.011,  0.16, -0.04, 0.084, 0.028, 0.019, 0.006, 0.006, "taper",  "faf1eb", "c8987e"),
    ]
    if full_set:
        specs.extend([
            (-0.015,-0.003,  0.02,  0.23, 0.085, 0.028, 0.016, 0.0055, 0.003, "angled", "241d20", "6e4a3e"),
            (0.015, -0.002,  0.03, -0.22, 0.085, 0.028, 0.014, 0.0038, 0.0038,"taper",  "f7ccd8", "d94b68"),
        ])
    for dx, dz, pt, rl, hl, fl, bl, rx, rz, st, hh, dh in specs:
        bp = pose.child((dx, 0.012, dz), pitch=pt, roll=rl)
        makeup_brush(bp, hl, fl, bl, rx, rz, st, hh, dh)


def foundation_pump_bottle(pose: Pose, shade_hex: str) -> None:
    """Frosted glass liquid foundation bottle with rose-gold pump nozzle & clear overcap."""
    r = 0.019
    # alpha=0.86 signals velvet frosted glass holding skin-tone foundation inside
    lathe_y(
        pose, "CrystalGlass",
        [(0.0, 0.0), (r * 0.94, 0.0), (r, 0.004), (r, 0.088), (r * 0.86, 0.095), (r * 0.45, 0.100), (0.0, 0.100)],
        hex_rgba(shade_hex, 0.86), segments=28, power=0.55,
    )
    lathe_y(
        pose, "RoseGold",
        [(r * 0.48, 0.098), (r * 0.56, 0.099), (r * 0.56, 0.114), (r * 0.42, 0.115), (r * 0.42, 0.126), (0.0, 0.127)],
        ROSE_GOLD, segments=22,
    )
    # Dispenser spout beak pointing forward (+Z)
    tube_path(
        pose, "RoseGold",
        [(0.0, 0.122, 0.004), (0.0, 0.122, 0.014), (0.0, 0.120, 0.018)],
        [0.0026, 0.0021, 0.0015], ROSE_GOLD, sides=8,
    )


def dropper_serum_bottle(pose: Pose, serum_hex: str, bulb_hex: str = "fff8f4") -> None:
    """Tinted glass skincare serum bottle with gold collar & silicone squeeze dropper bulb."""
    r = 0.0175
    lathe_y(
        pose, "CrystalGlass",
        [(0.0, 0.0), (r * 0.92, 0.0), (r, 0.004), (r, 0.062), (r * 0.88, 0.072), (r * 0.42, 0.079), (0.0, 0.079)],
        hex_rgba(serum_hex, 0.28), segments=26,
    )
    lathe_y(
        pose, "RoseGold",
        [(r * 0.44, 0.077), (r * 0.54, 0.078), (r * 0.54, 0.091), (r * 0.36, 0.092)],
        CHAMPAGNE_GOLD, segments=22,
    )
    lathe_y(
        pose, "SpongeVelvet",
        [(r * 0.34, 0.091), (r * 0.38, 0.098), (r * 0.34, 0.112), (r * 0.20, 0.118), (0.0, 0.120)],
        hex_rgba(bulb_hex, 1.0), segments=18,
    )


def luxury_cream_jar(pose: Pose, jar_hex: str, radius: float = 0.029, height: float = 0.042) -> None:
    """Heavy frosted acrylic double-wall moisturizer jar with domed champagne-gold lid."""
    lathe_y(
        pose, "CrystalGlass",
        [(0.0, 0.0), (radius * 0.90, 0.0), (radius, 0.004), (radius, height * 0.72), (radius * 0.86, height * 0.75), (0.0, height * 0.75)],
        hex_rgba(jar_hex, 0.82), segments=28, power=0.65,
    )
    lathe_y(
        pose, "RoseGold",
        [(radius * 0.88, height * 0.73), (radius * 0.95, height * 0.75), (radius * 0.94, height * 0.96), (radius * 0.72, height), (0.0, height * 1.02)],
        CHAMPAGNE_GOLD, segments=28, power=0.65,
    )


def perfume_flacon(
    pose: Pose,
    liquid_hex: str,
    style: str = "octagon",
    scale: float = 1.0,
) -> None:
    """Crystal eau-de-parfum flacons with faceted glass stoppers, atomizers & satin bows."""
    if style == "octagon":
        rx, rz, h = 0.028 * scale, 0.017 * scale, 0.082 * scale
        lathe_y(
            pose, "CrystalGlass",
            [(0.0, 0.0), (0.92, 0.0), (1.0, 0.005), (1.0, h * 0.82), (0.78, h * 0.92), (0.28, h), (0.0, h)],
            hex_rgba(liquid_hex, 0.18), segments=8, rx_scale=rx, rz_scale=rz,
        )
        lathe_y(
            pose, "RoseGold",
            [(0.008 * scale, h * 0.98), (0.010 * scale, h), (0.010 * scale, h + 0.014 * scale), (0.006 * scale, h + 0.015 * scale)],
            CHAMPAGNE_GOLD, segments=18,
        )
        # Faceted diamond crystal stopper
        lathe_y(
            pose, "CrystalGlass",
            [
                (0.006 * scale, h + 0.015 * scale),
                (0.019 * scale, h + 0.026 * scale),
                (0.019 * scale, h + 0.036 * scale),
                (0.008 * scale, h + 0.044 * scale),
                (0.0, h + 0.045 * scale),
            ],
            hex_rgba("ffffff", 0.06), segments=8, rx_scale=1.0, rz_scale=0.65,
        )
        satin_bow(pose.child((0.0, h + 0.007 * scale, 0.009 * scale)), SAKURA_SHELL, 0.015 * scale)
    elif style == "vintage":
        r, h = 0.027 * scale, 0.068 * scale
        lathe_y(
            pose, "CrystalGlass",
            [(0.0, 0.0), (r * 0.82, 0.0), (r, h * 0.25), (r * 1.04, h * 0.55), (r * 0.84, h * 0.84), (r * 0.30, h), (0.0, h)],
            hex_rgba(liquid_hex, 0.20), segments=20,
        )
        lathe_y(
            pose, "RoseGold",
            [(r * 0.32, h * 0.98), (r * 0.38, h + 0.003), (r * 0.34, h + 0.018 * scale), (0.0, h + 0.021 * scale)],
            CHAMPAGNE_GOLD, segments=18,
        )
        # Vintage braided atomizer tube & pink velvet bulb
        hose = [
            (0.006 * scale, h + 0.013 * scale, 0.0),
            (0.022 * scale, h + 0.014 * scale, 0.006 * scale),
            (0.033 * scale, h * 0.68, 0.012 * scale),
            (0.036 * scale, h * 0.42, 0.016 * scale),
        ]
        tube_path(pose, "RoseGold", hose, [0.0018 * scale] * 4, CHAMPAGNE_GOLD, sides=7)
        lathe_y(
            pose.child((0.037 * scale, h * 0.18, 0.017 * scale)),
            "SpongeVelvet",
            [(0.0, 0.0), (0.011 * scale, 0.007 * scale), (0.014 * scale, 0.018 * scale), (0.009 * scale, 0.027 * scale), (0.0, 0.030 * scale)],
            hex_rgba("ef95ad", 1.0), segments=16,
        )
    else:
        r, h = 0.021 * scale, 0.095 * scale
        lathe_y(
            pose, "CrystalGlass",
            [(0.0, 0.0), (r * 0.95, 0.0), (r, 0.005), (r * 0.96, h * 0.86), (r * 0.40, h), (0.0, h)],
            hex_rgba(liquid_hex, 0.20), segments=24,
        )
        lathe_y(
            pose, "RoseGold",
            [(r * 0.42, h * 0.98), (r * 0.48, h + 0.002), (r * 0.48, h + 0.026 * scale), (0.0, h + 0.028 * scale)],
            ROSE_GOLD, segments=22,
        )


def acrylic_lipstick_stand(pose: Pose) -> None:
    """3-tier stepped crystal-clear acrylic lipstick & lip-gloss display organizer."""
    w = 0.196
    step_d = 0.036
    clear = hex_rgba("f4f8fc", 0.05)
    for tier in range(3):
        tz = (1 - tier) * step_d
        th = 0.020 + tier * 0.015
        rounded_box(pose.child((0.0, 0.0, tz)), "CrystalGlass", (w, th, step_d - 0.001), clear, bevel=0.0015)


def eyelash_curler(pose: Pose) -> None:
    """Sculpted rose-gold eyelash curler resting angled on the shelf."""
    p = pose.child((0.0, 0.005, 0.0), pitch=1.42, yaw=0.25)
    # Scissor handles & finger rings
    for s in (-1.0, 1.0):
        ring = [
            (s * 0.016 + 0.011 * cos(2.0 * pi * i / 18), -0.042 + 0.013 * sin(2.0 * pi * i / 18), 0.0)
            for i in range(18)
        ]
        tube_path(p, "RoseGold", ring, [0.0018] * 18, ROSE_GOLD, sides=7, closed=True)
        shank = [(s * 0.011, -0.030, 0.0), (s * 0.003, -0.006, 0.0), (s * 0.015, 0.020, 0.0), (s * 0.016, 0.042, 0.004)]
        tube_path(p, "RoseGold", shank, [0.0018, 0.0020, 0.0017, 0.0017], ROSE_GOLD, sides=7)
    # Curved lash cradle & pink silicone lash pad
    cradle_lo = [(0.017 * sin(t), 0.035, 0.006 * cos(t)) for t in [(-0.9 + 1.8 * i / 12) for i in range(13)]]
    cradle_hi = [(0.017 * sin(t), 0.044, 0.006 * cos(t)) for t in [(-0.9 + 1.8 * i / 12) for i in range(13)]]
    tube_path(p, "RoseGold", cradle_lo, [0.0022] * 13, ROSE_GOLD, sides=7)
    tube_path(p, "SpongeVelvet", [(q[0], q[1] + 0.002, q[2]) for q in cradle_lo], [0.0020] * 13, hex_rgba("f48ca4", 1.0), sides=7)
    tube_path(p, "RoseGold", cradle_hi, [0.0020] * 13, ROSE_GOLD, sides=7)


def mascara_and_wand(pose: Pose) -> None:
    """Open luxury rose-gold mascara barrel + realistic spiral bristle mascara wand."""
    # Lying metallic mascara barrel
    b = pose.child((-0.022, 0.0075, 0.0), roll=pi * 0.5, yaw=0.18)
    lathe_y(b, "RoseGold", [(0.0, 0.0), (0.0075, 0.002), (0.0080, 0.072), (0.0052, 0.078), (0.0, 0.078)], ROSE_GOLD, segments=20)
    # Wand handle & spiral spoolie brush next to it
    w = pose.child((0.016, 0.0068, 0.012), roll=pi * 0.5, yaw=-0.22)
    lathe_y(w, "Lacquer", [(0.0, 0.0), (0.0068, 0.002), (0.0068, 0.036), (0.0, 0.037)], PIANO_BLACK, segments=18)
    tube_path(w, "Lacquer", [(0.0, 0.036, 0.0), (0.0, 0.078, 0.0)], [0.0015, 0.0013], PIANO_BLACK, sides=7)
    lathe_y(
        w, "Bristle",
        [(0.0015, 0.076), (0.0046, 0.081), (0.0048, 0.093), (0.0032, 0.101), (0.0, 0.104)],
        PIANO_BLACK, segments=14,
    )


def beauty_blender_on_stand(pose: Pose, sponge_hex: str) -> None:
    """Plump teardrop makeup blending sponge perched in a coiled rose-gold pedestal."""
    for h_ring, r_ring in ((0.002, 0.015), (0.010, 0.013), (0.018, 0.016)):
        ring = [(r_ring * cos(2.0 * pi * i / 20), h_ring, r_ring * sin(2.0 * pi * i / 20)) for i in range(20)]
        tube_path(pose, "RoseGold", ring, [0.0014] * 20, ROSE_GOLD, sides=6, closed=True)
    lathe_y(
        pose.child((0.0, 0.009, 0.0)),
        "SpongeVelvet",
        [
            (0.0, 0.0),
            (0.014, 0.004),
            (0.020, 0.016),
            (0.018, 0.030),
            (0.011, 0.044),
            (0.004, 0.054),
            (0.0, 0.057),
        ],
        hex_rgba(sponge_hex, 1.0), segments=22,
    )


def apothecary_jar(pose: Pose, radius: float, height: float, cotton_rounds: bool = True) -> None:
    """Clear glass vanity apothecary jar filled with stacked cotton rounds and brass finial lid."""
    lathe_y(
        pose, "CrystalGlass",
        [(0.0, 0.0), (radius * 0.94, 0.0), (radius, 0.004), (radius, height), (radius * 0.92, height + 0.002), (0.0, height + 0.002)],
        hex_rgba("ffffff", 0.08), segments=26,
    )
    if cotton_rounds:
        # Visible white cotton pad stack inside through the clear glass wall
        lathe_y(
            pose.child((0.0, 0.006, 0.0)),
            "SpongeVelvet",
            [(0.0, 0.0), (radius * 0.78, 0.0), (radius * 0.78, height * 0.76), (0.0, height * 0.76)],
            hex_rgba("fffcf9", 1.0), segments=22,
        )
    # Brushed rose-gold lid + turned finial knob
    lathe_y(
        pose, "RoseGold",
        [
            (radius * 0.90, height),
            (radius * 1.04, height + 0.002),
            (radius * 1.03, height + 0.010),
            (radius * 0.35, height + 0.015),
            (0.006, height + 0.018),
            (0.011, height + 0.025),
            (0.008, height + 0.031),
            (0.0, height + 0.033),
        ],
        CHAMPAGNE_GOLD, segments=26,
    )


def standing_vanity_mirror(pose: Pose, scale: float = 1.0) -> None:
    """Pivoting oval rose-gold double-sided tabletop vanity mirror."""
    lathe_y(
        pose, "RoseGold",
        [
            (0.0, 0.0), (0.048 * scale, 0.0), (0.046 * scale, 0.005 * scale),
            (0.016 * scale, 0.016 * scale), (0.005 * scale, 0.022 * scale),
            (0.0045 * scale, 0.095 * scale), (0.008 * scale, 0.100 * scale), (0.0, 0.102 * scale),
        ],
        ROSE_GOLD, segments=26,
    )
    # U-shaped yoke arms holding the oval mirror
    rx, ry = 0.056 * scale, 0.074 * scale
    cy = 0.178 * scale
    yoke = [
        (-rx - 0.008 * scale, cy, 0.0),
        (-rx - 0.006 * scale, cy - ry * 0.72, 0.0),
        (-0.022 * scale, 0.102 * scale, 0.0),
        (0.0, 0.099 * scale, 0.0),
        (0.022 * scale, 0.102 * scale, 0.0),
        (rx + 0.006 * scale, cy - ry * 0.72, 0.0),
        (rx + 0.008 * scale, cy, 0.0),
    ]
    tube_path(pose, "RoseGold", yoke, [0.0028 * scale] * len(yoke), ROSE_GOLD, sides=8)
    for s in (-1.0, 1.0):
        lathe_y(
            pose.child((s * (rx + 0.004 * scale), cy, 0.0), roll=s * pi * 0.5),
            "RoseGold",
            [(0.004 * scale, 0.0), (0.0055 * scale, 0.008 * scale), (0.0, 0.010 * scale)],
            ROSE_GOLD, segments=12,
        )
    # Tilted oval mirror head facing forward (+Z) and slightly down toward viewer
    head = pose.child((0.0, cy, 0.0), pitch=pi * 0.5 - 0.14)
    flat_disc(head.child((0.0, -0.003 * scale, 0.0)), "RoseGold", rx, ry, 0.006 * scale, ROSE_GOLD, 36)
    flat_disc(head.child((0.0, 0.0025 * scale, 0.0)), "VanityMirror", rx * 0.90, ry * 0.91, 0.0015 * scale, MIRROR_TINT, 36)


def quilted_train_case(
    pose: Pose,
    width: float,
    height: float,
    depth: float,
    leather_hex: str = "f3bac8",
    open_lid: bool = False,
) -> None:
    """Diamond-quilted luxury calfskin makeup train case with brass clasps & carry handle."""
    col = hex_rgba(leather_hex, 1.0)
    body_h = height * (0.72 if open_lid else 0.78)
    rounded_box(pose, "QuiltedLeather", (width, body_h, depth), col, bevel=0.009, uv_scale=12.0)
    # Gold piping seam band & twin brass front latches
    rounded_box(pose.child((0.0, body_h - 0.002, 0.0)), "RoseGold", (width + 0.003, 0.004, depth + 0.003), CHAMPAGNE_GOLD, bevel=0.001)
    for sx in (-1.0, 1.0):
        lx = sx * width * 0.28
        rounded_box(pose.child((lx, body_h - 0.016, depth * 0.5 + 0.002)), "RoseGold", (0.018, 0.022, 0.005), CHAMPAGNE_GOLD, bevel=0.0012)

    if not open_lid:
        lid_h = height - body_h
        rounded_box(pose.child((0.0, body_h + 0.001, 0.0)), "QuiltedLeather", (width, lid_h, depth), col, bevel=0.008, uv_scale=12.0)
        # Top arched leather handle + brass D-ring mounts
        top_y = height + 0.001
        for sx in (-1.0, 1.0):
            rounded_box(pose.child((sx * 0.052, top_y, 0.0)), "RoseGold", (0.014, 0.006, 0.014), CHAMPAGNE_GOLD, bevel=0.0015)
        arch = [(-0.052 + 0.104 * i / 12, top_y + 0.004 + 0.024 * sin(pi * i / 12), 0.0) for i in range(13)]
        tube_path(pose, "QuiltedLeather", arch, [0.0055] * 13, col, sides=8)
    else:
        # Interior velvet tray holding neatly spaced lipsticks & mini quad palette inside!
        rounded_box(pose.child((0.0, body_h - 0.008, 0.0)), "SpongeVelvet", (width - 0.016, 0.010, depth - 0.016), hex_rgba("fdf2f5", 1.0), bevel=0.002)
        for i, sh in enumerate(("d84b67", "e58c7e", "b9304f")):
            bullet_lipstick(
                pose.child((-width * 0.31 + i * 0.028, body_h - 0.014, 0.018)),
                sh, "f9d2dc", uncapped=(i != 1),
            )
        rounded_box(pose.child((width * 0.20, body_h + 0.002, 0.008), yaw=-0.10), "Lacquer", (0.068, 0.010, 0.052), SAKURA_SHELL, bevel=0.002)
        # Tilted open quilted lid at rear
        hinge = pose.child((0.0, body_h + 0.002, -depth * 0.5 + 0.004), pitch=-102.0 * pi / 180.0)
        lid_c = hinge.child((0.0, 0.0, depth * 0.5))
        rounded_box(lid_c, "QuiltedLeather", (width, height * 0.26, depth), col, bevel=0.007, uv_scale=12.0)
        mp = lid_c.child((0.0, 0.0003, 0.0), pitch=pi)
        flat_disc(mp, "VanityMirror", width * 0.36, depth * 0.34, 0.0012, MIRROR_TINT, 24, power=0.25)


def velvet_cosmetic_pouch(pose: Pose, width: float, height: float, depth: float, hex_col: str) -> None:
    """Plump half-moon velvet cosmetic pouch with gold top zipper & charm pull."""
    lathe_y(
        pose, "QuiltedLeather",
        [
            (0.0, 0.0),
            (0.92, 0.0),
            (1.0, height * 0.28),
            (0.92, height * 0.68),
            (0.66, height * 0.94),
            (0.20, height),
            (0.0, height),
        ],
        hex_rgba(hex_col, 0.35), segments=28, rx_scale=width * 0.5, rz_scale=depth * 0.5, power=0.62,
    )
    zip_pts = [(-width * 0.40 + width * 0.80 * i / 12, height * (0.86 + 0.15 * sin(pi * i / 12)), 0.0) for i in range(13)]
    tube_path(pose, "RoseGold", zip_pts, [0.0022] * 13, CHAMPAGNE_GOLD, sides=7)
    # Cute hanging gold zipper pull tab
    rounded_box(pose.child((width * 0.36, height * 0.78, 0.010), roll=0.35), "RoseGold", (0.007, 0.016, 0.002), CHAMPAGNE_GOLD, bevel=0.0006)


# ------------------------------------------------ Assemble All 7 Wardrobe Sets

SAKURA_12_SHADES: list[tuple[str, float]] = [
    ("fff3e8", 0.08), ("f8cbd6", 0.38), ("f2a3b8", 0.10), ("d9829b", 0.42),
    ("f5c5a8", 0.10), ("e89e84", 0.40), ("c67368", 0.12), ("8c464a", 0.12),
    ("e5c8f0", 0.44), ("f3d999", 0.48), ("b86b82", 0.14), ("5c333c", 0.10),
]

STARLIGHT_4_SHADES: list[tuple[str, float]] = [
    ("fae5d3", 0.45), ("eeb2c4", 0.42), ("c490d1", 0.44), ("7a4b5a", 0.12),
]

DAILY_9_SHADES: list[tuple[str, float]] = [
    ("fff5ec", 0.08), ("f8c8d4", 0.40), ("eb8fa9", 0.12),
    ("f6cfa8", 0.44), ("df9583", 0.10), ("b95e6d", 0.40),
    ("e3c2ee", 0.42), ("c77e94", 0.12), ("6d3b47", 0.10),
]


def build_eyeshadow_shelf() -> None:
    """Tier 4 (y = 1.3815, Eye-Level Hero): Couture Eyeshadow & Cheek Artistry Set."""
    s = shelf_pose("EyeshadowSet", 5.00, 1.3815, 0.58, front=-1.0)
    ty = vanity_tray(s.child((0.0, 0.0, 0.01)), 0.42, 0.27, marble=False, oval=False)
    # Grand 12-pan Sakura & Starlight palette center-left
    open_eyeshadow_palette(
        s.child((-0.08, ty, -0.015), yaw=0.09),
        0.188, 0.118, 4, 3, SAKURA_12_SHADES, case_hex="f9cedb", open_deg=105.0,
    )
    # Luxury piano-black & gold 4-pan baked shimmer quad
    open_eyeshadow_palette(
        s.child((0.115, ty, -0.025), yaw=-0.15),
        0.102, 0.094, 2, 2, STARLIGHT_4_SHADES, case_hex="211c20", trim_gold=CHAMPAGNE_GOLD,
        open_deg=103.0, round_pans=True,
    )
    # Embossed 3D Rose-Petal Blush compact (mode = 0.68) & Starburst Pearl Highlighter (mode = 0.90) clear of tray rails
    round_powder_compact(
        s.child((-0.30, 0.0, 0.045), yaw=0.22),
        0.044, case_hex="f7c3d2", pan_hex="ec7b96", pan_mode=0.68, open_deg=104.0,
    )
    round_powder_compact(
        s.child((0.30, 0.0, 0.045), yaw=-0.20),
        0.044, case_hex="fcf3e8", pan_hex="f9e2be", pan_mode=0.90, open_deg=104.0,
    )
    # Closed blush compact on front right & angled cheek brush cleanly spaced on front left
    lathe_y(
        s.child((0.11, ty, 0.076)),
        "Lacquer",
        [(0.0, 0.0), (0.034, 0.0), (0.036, 0.004), (0.036, 0.014), (0.033, 0.016), (0.0, 0.0165)],
        SAKURA_SHELL, segments=28,
    )
    hollow_rim(s.child((0.11, ty, 0.076)), 0.0355, 0.0095, 0.0018, ROSE_GOLD, 28)
    makeup_brush(
        s.child((-0.145, ty + 0.007, 0.082), yaw=1.46, pitch=pi * 0.5 - 0.03),
        0.088, 0.028, 0.032, 0.017, 0.013, "angled", "faf1eb", "f18ca5",
    )


def build_lipstick_shelf() -> None:
    """Tier 3 (y = 1.0665, Hand-Level Hero): Complete Lip & Nail Couture Collection."""
    s = shelf_pose("LipstickSet", 5.00, 1.0665, 0.58, front=-1.0)
    # Crystal-clear stepped acrylic organizer holding designer lipsticks & lip glosses!
    org = s.child((-0.15, 0.0, -0.02), yaw=0.08)
    acrylic_lipstick_stand(org)
    back_glosses = [("d63b5c", True), ("f28b82", True), ("b23354", False), ("f5a8b8", True)]
    for i, (gh, sq) in enumerate(back_glosses):
        lip_gloss_vial(org.child((-0.068 + i * 0.045, 0.046, -0.036)), gh, square=sq)
    mid_lips = [("c92a49", "1e1a1d", False), ("e3687e", "f7c6d4", True), ("d9534f", "fcf3eb", False), ("a62c4b", "1e1a1d", True)]
    for i, (lh, ch, sq) in enumerate(mid_lips):
        bullet_lipstick(org.child((-0.068 + i * 0.045, 0.031, 0.0)), lh, ch, uncapped=(i in (1, 2)), square_case=sq)
    front_lips = [("d81e43", "1e1a1d", True), ("eb7b8e", "f8cdd9", False), ("e86352", "eeb59e", True), ("c74970", "fcf3eb", False)]
    for i, (lh, ch, sq) in enumerate(front_lips):
        bullet_lipstick(org.child((-0.068 + i * 0.045, 0.016, 0.036)), lh, ch, uncapped=True, square_case=sq)

    # Center rose-gold mirrored lip showcase tray with uncapped hero lipsticks + caps + open doe-foot gloss
    ty = vanity_tray(s.child((0.08, 0.0, 0.03)), 0.22, 0.17, marble=False, oval=True)
    bullet_lipstick(s.child((0.03, ty, 0.02)), "c81d3f", "1e1a1d", uncapped=True, square_case=True, metal=CHAMPAGNE_GOLD)
    lipstick_cap_standing(s.child((0.056, ty, 0.032)), "1e1a1d", square_case=True, metal=CHAMPAGNE_GOLD)
    bullet_lipstick(s.child((0.092, ty, 0.005)), "ea6e88", "f8cbd8", uncapped=True, square_case=False, metal=ROSE_GOLD)
    lipstick_cap_standing(s.child((0.118, ty, 0.022)), "f8cbd8", square_case=False, metal=ROSE_GOLD)
    lip_gloss_vial(s.child((0.145, ty, 0.035)), "df486b", square=True, open_wand=True)

    # Right side: Boutique 5-shade Glass Nail Polish Bar
    polishes = [
        (0.24, 0.06, "f7b5c7", False),
        (0.28, 0.03, "b92948", False),
        (0.32, 0.06, "fff6f0", True),
        (0.26, -0.02, "cdb4ea", False),
        (0.31, -0.02, "f2cf8d", True),
    ]
    for px, pz, ph, rnd in polishes:
        nail_polish_bottle(s.child((px, 0.0, pz), yaw=0.15 * px), ph, round_bottle=rnd)


def build_brush_atelier_shelf() -> None:
    """Tier 5 (y = 1.6965, Upper Eye-Level): Pro Makeup Brush Atelier, Mascara & Eye Tools Set."""
    s = shelf_pose("BrushAtelierSet", 5.00, 1.6965, 0.58, front=-1.0)
    # Left fluted ivory porcelain brush cup + right crystal rose-gold brush cup
    brush_cup_bouquet(s.child((-0.20, 0.0, 0.01)), 0.040, 0.096, crystal=False, full_set=True)
    brush_cup_bouquet(s.child((0.18, 0.0, 0.00)), 0.038, 0.092, crystal=True, full_set=False)
    # Center Carrara marble tool dish holding rose-gold eyelash curler, open mascara & wand, and beauty sponges
    ty = vanity_tray(s.child((-0.01, 0.0, 0.03)), 0.25, 0.16, marble=True, oval=False)
    eyelash_curler(s.child((-0.06, ty, 0.02)))
    mascara_and_wand(s.child((0.04, ty, 0.015)))
    # Trio of pastel beauty-blender sponges on coiled rose-gold pedestals
    beauty_blender_on_stand(s.child((-0.31, 0.0, 0.06)), "f7a8be")
    beauty_blender_on_stand(s.child((0.29, 0.0, 0.05)), "e1c6f2")
    beauty_blender_on_stand(s.child((0.33, 0.0, -0.02)), "fde2cf")


def build_skincare_shelf() -> None:
    """Tier 2 (y = 0.7515, Waist-Level): Complexion, Foundation & Skincare Luxury Set."""
    s = shelf_pose("SkincareSet", 5.00, 0.7515, 0.58, front=-1.0)
    ty = vanity_tray(s.child((-0.06, 0.0, 0.01)), 0.38, 0.23, marble=True, oval=True)
    # 3 Frosted-glass liquid foundation pump bottles in realistic skin undertones
    for i, shade in enumerate(("f7e1cf", "efd0b8", "e3bc9e")):
        foundation_pump_bottle(s.child((-0.17 + i * 0.054, ty, -0.035), yaw=0.12 - 0.12 * i), shade)
    # 3 Tinted glass hyaluronic & vitamin-C serum dropper bottles
    for i, (sh, bh) in enumerate((("f7b5c8", "fff8f4"), ("f4c26b", "fff8f4"), ("d8e8f8", "f9d2dc"))):
        dropper_serum_bottle(s.child((0.01 + i * 0.046, ty, -0.025)), sh, bh)
    # Open pearl cushion foundation compact with velvet ribbon puff in front
    round_powder_compact(
        s.child((-0.10, ty, 0.048), yaw=0.18),
        0.042, case_hex="fff4ee", pan_hex="eed2bc", pan_mode=0.2, is_cushion=True, open_deg=102.0,
    )
    # Luxury double-wall moisturizer & eye cream jars on the right
    luxury_cream_jar(s.child((0.21, 0.0, 0.04)), "f9cdd9", radius=0.033, height=0.046)
    luxury_cream_jar(s.child((0.29, 0.0, 0.05)), "fff5ec", radius=0.025, height=0.036)
    # Rosewater setting mist spray bottles at back right
    perfume_flacon(s.child((0.24, 0.0, -0.04)), "f8c8d8", style="column", scale=1.05)
    perfume_flacon(s.child((0.31, 0.0, -0.03)), "fce6c8", style="column", scale=0.88)


def build_perfume_shelf() -> None:
    """Tier 6 (y = 2.0275, Top Display): Haute Parfumerie, Apothecary Jars & Vanity Mirror."""
    s = shelf_pose("PerfumeSet", 5.00, 2.0275, 0.58, front=-1.0)
    ty = vanity_tray(s.child((-0.08, 0.0, 0.02)), 0.36, 0.21, marble=False, oval=False)
    perfume_flacon(s.child((-0.19, ty, 0.01), yaw=0.16), "f7b8cc", style="octagon", scale=1.15)
    perfume_flacon(s.child((-0.09, ty, 0.03), yaw=-0.08), "f6d196", style="vintage", scale=1.08)
    perfume_flacon(s.child((0.01, ty, 0.00), yaw=-0.18), "e0c3f2", style="octagon", scale=0.95)
    perfume_flacon(s.child((-0.14, ty, -0.05)), "fbd9c2", style="column", scale=1.10)
    # Crystal apothecary jars with cotton pads + pivoting oval rose-gold tabletop mirror
    apothecary_jar(s.child((-0.32, 0.0, 0.03)), 0.034, 0.088, cotton_rounds=True)
    apothecary_jar(s.child((0.15, 0.0, -0.02)), 0.028, 0.072, cotton_rounds=True)
    standing_vanity_mirror(s.child((0.26, 0.0, 0.03), yaw=-0.34), scale=0.96)


def build_train_case_shelf() -> None:
    """Tier 1 (y = 0.4365, Bottom Tower Shelf): Quilted Leather Makeup Train Cases & Pouches."""
    s = shelf_pose("TrainCaseSet", 5.00, 0.4365, 0.58, front=-1.0)
    # Signature closed blush quilted train case + open companion vanity case showing lipsticks & palette inside
    quilted_train_case(s.child((-0.18, 0.0, 0.00), yaw=0.14), 0.22, 0.155, 0.165, leather_hex="f4bac9", open_lid=False)
    quilted_train_case(s.child((0.08, 0.0, 0.01), yaw=-0.10), 0.19, 0.125, 0.145, leather_hex="fcf1eb", open_lid=True)
    # Plump velvet zippered cosmetic pouches on the right
    velvet_cosmetic_pouch(s.child((0.28, 0.0, 0.04), yaw=-0.28), 0.135, 0.082, 0.062, "e793ab")
    velvet_cosmetic_pouch(s.child((0.26, 0.0, -0.05), yaw=-0.12), 0.120, 0.072, 0.056, "cbb5e8")


def build_daily_vanity_shelf() -> None:
    """Left Bank Open Shelf (x = 5.00, z = -2.30, y = 0.4365): Directly visible beside LIYA in Wardrobe mode!"""
    s = shelf_pose("DailyVanitySet", 5.00, 0.4365, -2.30, front=1.0)
    ty = vanity_tray(s.child((-0.02, 0.0, 0.03)), 0.44, 0.25, marble=False, oval=False)
    # Open 9-pan pastel palette facing LIYA & the camera!
    open_eyeshadow_palette(
        s.child((-0.09, ty, 0.01), yaw=0.14),
        0.155, 0.118, 3, 3, DAILY_9_SHADES, case_hex="f8cad7", open_deg=105.0,
    )
    # Porcelain brush cup brimming with two-tone brushes
    brush_cup_bouquet(s.child((-0.29, 0.0, 0.05)), 0.038, 0.092, crystal=False, full_set=True)
    # Open cushion compact + ribbon puff, hero uncapped lipsticks & faceted crystal parfum
    round_powder_compact(
        s.child((0.06, ty, 0.05), yaw=-0.18),
        0.041, case_hex="fcf2ec", pan_hex="ef8da5", pan_mode=0.68, open_deg=104.0,
    )
    bullet_lipstick(s.child((0.14, ty, 0.06)), "c92445", "1e1a1d", uncapped=True, square_case=True)
    bullet_lipstick(s.child((0.172, ty, 0.05)), "eb768d", "f8cbd8", uncapped=True, square_case=False)
    lip_gloss_vial(s.child((0.155, ty, 0.015)), "df4a6d", square=True)
    perfume_flacon(s.child((0.12, ty, -0.035), yaw=-0.20), "f6bdd0", style="octagon", scale=1.05)
    standing_vanity_mirror(s.child((0.29, 0.0, 0.04), yaw=-0.38), scale=0.92)


def export_makeup() -> None:
    for name, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects) > 1:
            bpy.ops.object.join()
        joined = objects[0]
        joined.name = name
        joined.data.name = name
        if "Tint" in joined.data.color_attributes:
            joined.data.color_attributes.active_color = joined.data.color_attributes["Tint"]

    bpy.ops.object.select_all(action="DESELECT")
    glb_path = BASE / "desktop" / "makeup.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        export_yup=True,
        export_animations=False,
        export_tangents=True,
        export_cameras=False,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
    )
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "Makeup.blend"), relative_remap=True)
    print("Makeup sets exported:", len(groups), "materials:", len(shades))


if __name__ == "__main__":
    build_train_case_shelf()
    build_skincare_shelf()
    build_lipstick_shelf()
    build_eyeshadow_shelf()
    build_brush_atelier_shelf()
    build_perfume_shelf()
    build_daily_vanity_shelf()
    export_makeup()
