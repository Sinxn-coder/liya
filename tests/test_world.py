"""Validate imported scene contracts without requiring Blender or the private avatar."""
from collections import Counter
import json
from math import cos, sin
from pathlib import Path
import struct
import unittest


def load_scene(name: str) -> dict:
    with (Path(__file__).resolve().parents[1]/"desktop"/name).open("rb") as f:
        magic, version, length, size, kind = struct.unpack("<4s4I", f.read(20))
        if magic != b"glTF" or version != 2 or kind != 0x4E4F534A or length != Path(f.name).stat().st_size:
            raise ValueError(name)
        return json.loads(f.read(size))


class World(unittest.TestCase):
    def test_curtain_drive_and_wall_controls(self) -> None:
        scene = load_scene("comfort.glb")
        parts = {node["name"]: node for node in scene["nodes"] if "mesh" in node}
        self.assertEqual(set(parts), {"IndoorUnit", "Deflector", "Readout", "WallPlate", "AirKey",
                                      "LampKey", "Brackets", "Drive", "Tensioner"})
        for name, pos in {"Drive": (-2.124, 2.474, 1.658), "Tensioner": (-2.124, 1.006, 1.658),
                          "Deflector": (1.058, 2.265, -2.4), "LampKey": (.035, 1.103, -2.578),
                          "AirKey": (.035, 1.017, -2.578)}.items():
            for actual, expected in zip(parts[name]["translation"], pos, strict=True):
                self.assertAlmostEqual(actual, expected, places=5)
        shell = scene["meshes"][parts["IndoorUnit"]["mesh"]]["primitives"]
        boxes = [scene["accessors"][p["attributes"]["POSITION"]] for p in shell]
        self.assertGreater(min(box["min"][1] for box in boxes), 2.20)
        self.assertLess(max(box["max"][1] for box in boxes), 2.67)

    def test_interaction_meshes(self) -> None:
        studio = load_scene("workspace.glb")
        objects = {n["name"]:n for n in studio["nodes"] if "mesh" in n}
        self.assertTrue({"Swivel","Rooms","Studio","Shoji"} <= objects.keys())
        for name in ("Swivel","Studio"):
            for part in studio["meshes"][objects[name]["mesh"]]["primitives"]:
                pos = studio["accessors"][part["attributes"]["POSITION"]]
                self.assertGreater(pos["min"][2], 7, name)
                self.assertLess(pos["max"][1], 2, name)

    def test_computer(self) -> None:
        scene = load_scene("computer.glb")
        objects = {n["name"]: n for n in scene["nodes"] if "mesh" in n}
        self.assertTrue({"Monitor", "Stand", "Pixels", "Mat", "Keyboard", "Chassis",
                         "Mouse", "Primary", "Secondary", "Wheel", "SideGlass"} <= objects.keys())
        keys = [objects[f"Key{i:02d}"]["translation"] for i in range(68)]
        self.assertEqual(len({(x, z) for x, _, z in keys}), 68)
        self.assertEqual(len({round(z, 4) for _, _, z in keys}), 5)
        for x, y, z in keys:
            self.assertTrue(-.25 < x < .075 and .782 < y < .799 and -.21 < z < -.09)
        for i in range(3):
            self.assertAlmostEqual(objects[f"Fan{i}"]["translation"][1], .871 + .13*i, places=5)
        pixels, = scene["meshes"][objects["Pixels"]["mesh"]]["primitives"]
        self.assertEqual(scene["materials"][pixels["material"]]["name"], "Display")
        position = scene["accessors"][pixels["attributes"]["POSITION"]]
        self.assertGreaterEqual(position["count"], 194)
        self.assertAlmostEqual(position["max"][2]-position["min"][2], .0961, delta=.0005)
        self.assertAlmostEqual(position["max"][1]-position["min"][1], .36, places=5)
        self.assertEqual(scene["accessors"][pixels["attributes"]["TEXCOORD_0"]]["count"], position["count"])

    def test_bedroom_shell(self) -> None:
        scene = load_scene("bedroom.glb")
        objects = {n["name"]: n for n in scene["nodes"] if "mesh" in n}
        self.assertEqual(set(objects), {"Deck","EndWalls","Sides","FlatRoof","Skirting",
                                        "Casing","Sill","Jamb","Leaf","Handles","Latch","PocketLeaf","Window",
                                        "MovingSash","Curtains","Panorama","Millwork","Frames","Prints","Garland",
                                        "CeilingLights"})
        self.assertEqual(len(objects), len(scene["nodes"]))
        entry = Path(__file__).resolve().parents[1] / "desktop" / "main.tscn"
        self.assertIn('res://bedroom.gd', entry.read_text(encoding="utf-8"))
        for actual, expected in zip(objects["Leaf"]["translation"], (1.52,0.,-2.594)):
            self.assertAlmostEqual(actual, expected, places=5)
        roof = scene["meshes"][objects["FlatRoof"]["mesh"]]["primitives"]
        self.assertEqual(len(roof), 1)
        self.assertEqual(scene["materials"][roof[0]["material"]]["name"], "Roof")
        bounds = scene["accessors"][roof[0]["attributes"]["POSITION"]]
        self.assertAlmostEqual(bounds["min"][1], 2.76, places=5)
        self.assertAlmostEqual(bounds["max"][1], 2.944, places=5)

    def test_ceiling_lights(self) -> None:
        scene = load_scene("bedroom.glb")
        node = next(n for n in scene["nodes"] if n["name"] == "CeilingLights")
        parts = scene["meshes"][node["mesh"]]["primitives"]
        self.assertEqual({scene["materials"][p["material"]]["name"] for p in parts},
                         {"Enamel", "Brass", "Bronze", "PetalBlush", "RoofGlow", "StarGlow"})
        boxes = [scene["accessors"][p["attributes"]["POSITION"]] for p in parts]
        self.assertAlmostEqual(max(b["max"][1] for b in boxes), 2.76, places=4)
        self.assertGreater(min(b["min"][1] for b in boxes), 2.30)
        self.assertGreater(min(b["min"][0] for b in boxes), -1.35)
        self.assertLess(max(b["max"][0] for b in boxes), 1.35)
        self.assertGreater(min(b["min"][2] for b in boxes), -1.55)
        self.assertLess(max(b["max"][2] for b in boxes), 1.65)

    def test_pocket_door(self) -> None:
        scene = load_scene("bedroom.glb")
        leaf = next(n for n in scene["nodes"] if n["name"] == "PocketLeaf")
        for actual, expected in zip(leaf["translation"], (2.39, .984, -1.315), strict=True):
            self.assertAlmostEqual(actual, expected, places=5)
        parts = scene["meshes"][leaf["mesh"]]["primitives"]
        self.assertEqual({scene["materials"][p["material"]]["name"] for p in parts},
                         {"Oak", "Walnut", "Washi", "Bronze", "Dark", "Brass"})
        # The centred collider must cover both recessed pulls and fit the pocket.
        bounds = [scene["accessors"][p["attributes"]["POSITION"]] for p in parts]
        # The leaf overlaps the 800 mm opening by 12 mm per side.
        for axis, half in enumerate((.021, .972, .412)):
            self.assertAlmostEqual(min(b["min"][axis] for b in bounds), -half, places=5)
            self.assertAlmostEqual(max(b["max"][axis] for b in bounds), half, places=5)

    def test_dressing_room_fixtures(self) -> None:
        scene = load_scene("dressing.glb")
        parts = {node["name"]: scene["meshes"][node["mesh"]]["primitives"]
                 for node in scene["nodes"] if "mesh" in node}
        self.assertEqual(set(parts), {"Shell", "Lighting", "Wardrobes", "Rails", "Mirror", "ShortsShelf",
                                      "MirrorFrame", "PetalRug", "Ottoman", "CabinetLeft", "CabinetRight"})
        def bounds(group: str, material: str) -> dict:
            part, = [p for p in parts[group] if scene["materials"][p["material"]]["name"] == material]
            return scene["accessors"][part["attributes"]["POSITION"]]
        mirror = bounds("Mirror", "Glass")
        for side, expected in (("min", (5.49, .135, -1.48)), ("max", (5.49, 2.225, -.44))):
            for value, target in zip(mirror[side], expected, strict=True):
                self.assertAlmostEqual(value, target, places=5)
        self.assertGreater(mirror["count"], 48)
        self.assertAlmostEqual(bounds("Shell", "Floor")["min"][0], 2.48, places=5)
        self.assertAlmostEqual(bounds("Shell", "Floor")["max"][1], 0., places=5)
        self.assertAlmostEqual(bounds("Shell", "Roof")["min"][1], 2.76, places=5)
        self.assertGreater(bounds("Rails", "Brass")["min"][1], 1.80)
        self.assertLess(bounds("PetalRug", "Rug")["max"][1], .02)
        self.assertGreater(bounds("Ottoman", "Velvet")["min"][2], -.41)
        # The six folded pairs sit beside three rows for the cute pants.
        pads = bounds("ShortsShelf", "Velvet")
        self.assertAlmostEqual(pads["min"][0], 4.063-.262-.123, places=5)
        self.assertAlmostEqual(pads["max"][0], 4.325+.123, places=5)
        self.assertAlmostEqual(pads["min"][1], .4485, places=5)
        self.assertAlmostEqual(pads["max"][1], .7055, places=5)
        self.assertLess(bounds("ShortsShelf", "Blush")["max"][1], .84)
        self.assertLess(bounds("ShortsShelf", "Brass")["max"][2], -2.00)

    def test_cabinet_doors(self) -> None:
        scene = load_scene("dressing.glb")
        nodes = {n["name"]: n for n in scene["nodes"]}
        for name,side in (("CabinetLeft",-1),("CabinetRight",1)):
            node = nodes[name]
            x,y,z = node["translation"]
            self.assertAlmostEqual(x,3.06+.479*side,places=5)
            parts = scene["meshes"][node["mesh"]]["primitives"]
            panel, = [p for p in parts if scene["materials"][p["material"]]["name"]=="Pearl"]
            box = scene["accessors"][panel["attributes"]["POSITION"]]
            inner = x+box["max" if side<0 else "min"][0]
            self.assertAlmostEqual(inner,3.06+.0015*side,places=5)
            self.assertLess(y+box["min"][1],.735)
            self.assertGreater(y+box["max"][1],2.011)
            self.assertGreater(z+box["min"][2],-2.006)
            self.assertEqual(scene["materials"][panel["material"]].get("alphaMode","OPAQUE"),"OPAQUE")

    def test_dressing_room_garments(self) -> None:
        scene = load_scene("garments.glb")
        parts = {node["name"]: scene["meshes"][node["mesh"]]["primitives"]
                 for node in scene["nodes"] if "mesh" in node}
        garments = ("Original", "Hoodie", "CatTee", "SailorTop", "Sundress", "LilacDress",
                    "WeddingDress", "SwimDress", "Swimsuit", "StrawberryDress", "StarryDress", "KnitDress",
                    *(f"Satin{i}" for i in range(1,8)))
        hangers = {"Hanger_" + key for key in garments if not key.startswith("Satin")}
        self.assertEqual(set(parts), {"Hangers", "SatinRack", *hangers, *garments})
        stems = [n["translation"] for n in scene["nodes"] if n["name"] in hangers]
        self.assertEqual(len({tuple(p) for p in stems}), 12)
        for x, y, z in stems:
            self.assertAlmostEqual(y, 1.751, places=4)
            self.assertTrue(2.55 < x < 5.50 and abs(z+.86) > 1.4)
        materials = {m["name"] for m in scene["materials"]}
        expected = {"OriginalKnit", "HangerBeech", "HangerChrome", "HoodieFleece", "HoodiePrint", "HoodieRib", "HoodieCord", "HoodieChrome",
                    "TeePrint", "TeeJersey", "TeeRib", "SailorJersey", "SailorNavy", "SailorTape", "SailorSatin",
                    "SundressFloral", "SundressSatin", "LilacGingham", "LilacLace", "LilacPearl", "LilacSatin",
                    "WeddingSatin", "WeddingLace", "WeddingTulle", "WeddingPearl",
                    "SwimMain", "SwimTrim", "SwimCoral",
                    "SwimsuitRib", "SwimsuitTrim", "SwimsuitLining", "SwimsuitGold",
                    "StrawberryPrint", "StrawberryLace", "StrawberryRed",
                    "StarryVelvet", "StarryGold",
                    "KnitCable", "KnitRib", "KnitBelt", "KnitBuckle",
                    "RoseJersey", "RoseBand", "RoseBinding", "Oak", "Blush", "Pearl", "Brass"}
        self.assertEqual(materials, expected)
        for name in garments:
            boxes = [scene["accessors"][p["attributes"]["POSITION"]] for p in parts[name]]
            self.assertGreater(min(b["min"][0] for b in boxes), 2.55, name)
            self.assertLess(max(b["max"][0] for b in boxes), 5.50, name)
            self.assertGreater(min(b["min"][1] for b in boxes), .44, name)
            self.assertLess(max(b["max"][1] for b in boxes), 1.90, name)
        for part in parts["SailorTop"]:
            if scene["materials"][part["material"]]["name"] in {"SailorNavy", "SailorTape"}:
                # The hanging blouse has striped cuffs only, below the shoulders.
                self.assertLess(scene["accessors"][part["attributes"]["POSITION"]]["max"][1], 1.64)

    def test_kitten_tee_pickup(self) -> None:
        """Match the hoodie's wooden hanger and verify both shoulder grips."""
        scene = load_scene("garments.glb")
        data = (Path(__file__).resolve().parents[1] / "desktop/garments.glb").read_bytes()
        start = 28 + struct.unpack_from("<I", data, 12)[0]

        def positions(name: str, fabric: str) -> list[tuple[float, float, float]]:
            mesh = next(n["mesh"] for n in scene["nodes"] if n["name"] == name)
            part, = (p for p in scene["meshes"][mesh]["primitives"]
                     if scene["materials"][p["material"]]["name"] == fabric)
            acc = scene["accessors"][part["attributes"]["POSITION"]]
            view = scene["bufferViews"][acc["bufferView"]]
            offset = start + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
            return [struct.unpack_from("<fff", data, offset + i * view.get("byteStride", 12))
                    for i in range(acc["count"])]

        wood = positions("Hanger_CatTee", "HangerBeech")
        others = positions("Hanger_Hoodie", "HangerBeech")
        # The neighbouring hoodie uses the same cut, 276 mm to the left.
        self.assertGreater(len(wood), 1000)
        for axis in (min,max):
            for k in range(3):
                at = axis(p[k] for p in wood)
                reference = axis(p[k] for p in others)
                self.assertAlmostEqual(at, reference, delta=.0001)
        shirt = positions("CatTee", "TeePrint")
        for side in (-1.,1.):
            along = side*.148-.0184
            x = 4.016+.024*cos(.14)+along*sin(.14)
            z = -2.30-.024*sin(.14)+along*cos(.14)
            distance = min(((px-x)**2 + (y-1.678)**2 + (pz-z)**2)**.5
                           for px, y, pz in shirt)
            self.assertLess(distance, .018)

    def test_satin_rack(self) -> None:
        """Shared hanging panels clear the uprights, shelves and neighbouring hangers."""
        scene = load_scene("garments.glb")
        nodes = {n["name"]: n for n in scene["nodes"]}
        rack = scene["meshes"][nodes["SatinRack"]["mesh"]]["primitives"]
        for part in rack:
            b = scene["accessors"][part["attributes"]["POSITION"]]
            self.assertTrue(2.594 < b["min"][0] < b["max"][0] < 3.526)
            self.assertTrue(-2.565 < b["min"][2] < b["max"][2] < -2.039)
        index = nodes["Satin1"]["mesh"]
        parts = scene["meshes"][index]["primitives"]
        self.assertEqual({scene["materials"][p["material"]]["name"] for p in parts},
                         {"RoseJersey", "RoseBand", "RoseBinding"})
        bounds = [scene["accessors"][part["attributes"]["POSITION"]] for part in parts]
        for i in range(7):
            node = nodes[f"Satin{i+1}"]
            self.assertEqual(node["mesh"], index)
            dx,dy,dz = node.get("translation",(0.,0.,0.))
            count,slot,rod = (3,i,1.916) if i<3 else (4,i-3,1.286)
            pitch = .888/count
            left = 3.06 + (slot-count/2)*pitch
            self.assertAlmostEqual(max(b["max"][1] for b in bounds)+dy,rod-.067,delta=.002)
            self.assertAlmostEqual(min(b["min"][1] for b in bounds)+dy,rod-.49,delta=.002)
            for box in bounds:
                self.assertGreater(box["min"][0]+dx,left+.005)
                self.assertLess(box["max"][0]+dx,left+pitch-.005)
                self.assertGreater(box["min"][2]+dz,-2.24)
                self.assertLess(box["max"][2]+dz,-2.15)
                self.assertGreater(box["min"][1]+dy,1.382 if i<3 else .752)
                self.assertLess(box["max"][1]+dy,1.994 if i<3 else 1.348)

    def test_wardrobe_makeup_sets(self) -> None:
        """All seven makeup sets rest flush on their wardrobe shelves with full PBR attributes."""
        scene = load_scene("makeup.glb")
        parts = {node["name"]: scene["meshes"][node["mesh"]]["primitives"]
                 for node in scene["nodes"] if "mesh" in node}
        expected_sets = {
            "TrainCaseSet": (.4365, .715, True),
            "SkincareSet": (.7515, 1.030, True),
            "LipstickSet": (1.0665, 1.345, True),
            "EyeshadowSet": (1.3815, 1.660, True),
            "BrushAtelierSet": (1.6965, 1.990, True),
            "PerfumeSet": (2.0275, 2.425, True),
            "DailyVanitySet": (.4365, .780, False),
        }
        self.assertEqual(set(parts), set(expected_sets))
        materials = {m["name"] for m in scene["materials"]}
        self.assertEqual(materials, {
            "RoseGold", "Lacquer", "PowderPan", "LipBullet", "Bristle",
            "CrystalGlass", "VanityMirror", "QuiltedLeather", "Marble", "SpongeVelvet",
        })
        for name, (deck_y, ceil_y, right_tower) in expected_sets.items():
            boxes = []
            for prim in parts[name]:
                attrs = prim["attributes"]
                self.assertTrue({"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0", "COLOR_0"} <= set(attrs), name)
                boxes.append(scene["accessors"][attrs["POSITION"]])
            self.assertAlmostEqual(min(b["min"][1] for b in boxes), deck_y, places=4, msg=name)
            self.assertLess(max(b["max"][1] for b in boxes), ceil_y, msg=name)
            self.assertGreater(min(b["min"][0] for b in boxes), 4.54, msg=name)
            self.assertLess(max(b["max"][0] for b in boxes), 5.46, msg=name)
            if right_tower:
                self.assertGreater(min(b["min"][2] for b in boxes), .32, msg=name)
                self.assertLess(max(b["max"][2] for b in boxes), .84, msg=name)
            else:
                self.assertGreater(min(b["min"][2] for b in boxes), -2.56, msg=name)
                self.assertLess(max(b["max"][2] for b in boxes), -2.04, msg=name)

    def test_swimsuit_seams(self) -> None:
        """After joining UV duplicates, only the neckline and two legs are open."""
        scene = load_scene("outfits.glb")
        data = (Path(__file__).resolve().parents[1] / "desktop/outfits.glb").read_bytes()
        start = 28 + struct.unpack_from("<I", data, 12)[0]
        mesh = next(node["mesh"] for node in scene["nodes"] if node["name"] == "Swimsuit")
        shell, = (p for p in scene["meshes"][mesh]["primitives"]
                  if scene["materials"][p["material"]]["name"] == "SwimsuitRib")

        def layout(index: int, size: int) -> tuple[int, int, int]:
            acc = scene["accessors"][index]
            view = scene["bufferViews"][acc["bufferView"]]
            base = start + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
            return base, view.get("byteStride", size), acc["count"]

        offset, stride, count = layout(shell["attributes"]["POSITION"], 12)
        vertices = [tuple(round(x, 6) for x in struct.unpack_from("<fff", data, offset + i*stride))
                    for i in range(count)]
        ids = {p: i for i, p in enumerate(vertices)}
        fmt = {5123: "<H", 5125: "<I"}[scene["accessors"][shell["indices"]]["componentType"]]
        offset, stride, count = layout(shell["indices"], struct.calcsize(fmt))
        indices = [ids[vertices[struct.unpack_from(fmt, data, offset + i*stride)[0]]] for i in range(count)]
        edges: Counter[tuple[int, int]] = Counter()
        for i in range(0, count, 3):
            a, b, c = indices[i:i+3]
            self.assertEqual(len({a, b, c}), 3)
            edges.update(((a, b), (b, c), (c, a)))
        self.assertEqual(max(edges.values()), 1, "Overlapping or inverted panel")
        boundary = [(a, b) for a, b in edges if (b, a) not in edges]
        links = dict(boundary)
        self.assertEqual(len(boundary), len(links))
        self.assertEqual(set(links), set(links.values()))
        openings: list[str] = []
        while links:
            first = j = next(iter(links))
            loop: list[tuple[float, ...]] = []
            while j in links:
                loop.append(vertices[j])
                j = links.pop(j)
            self.assertEqual(first, j)
            if min(p[1] for p in loop) > 1.1:
                openings.append("neck")
            else:
                # The rail suit curves up from a narrow bridge to the hip.
                outer = max(p[1] for p in loop)
                self.assertTrue(.86 < outer < .89)
                self.assertGreater(outer-min(p[1] for p in loop), .10)
                self.assertLess(max(abs(p[0]) for p in loop if p[1] < .78), .066)
                self.assertTrue(all(p[0]*loop[0][0] > 0 for p in loop))
                # Both arcs rise together, with a little more ease at the back.
                for x in (.07, .10, .12):
                    front = min((p for p in loop if p[2] < -.035), key=lambda p: abs(abs(p[0])-x))
                    back = min((p for p in loop if p[2] > .035), key=lambda p: abs(abs(p[0])-x))
                    self.assertAlmostEqual(front[1], back[1], delta=.022)
                openings.append("left" if loop[0][0] < 0 else "right")
        self.assertCountEqual(openings, ["neck", "left", "right"])

    def test_fitted_wardrobe(self) -> None:
        scene = load_scene("outfits.glb")
        rail = load_scene("garments.glb")
        by_name = {n["name"]: scene["meshes"][n["mesh"]]["primitives"]
                   for n in scene["nodes"] if "mesh" in n}
        hanging = {n["name"] for n in rail["nodes"] if "mesh" in n and not n["name"].startswith(("Satin","Hanger"))}
        self.assertEqual(set(by_name), (hanging - {"Original"}) | {"RoseSet"})
        generated = (hanging - {"Original"}) | {"Satin1"}
        fabrics = {p["material"] for n in rail["nodes"] if "mesh" in n and n["name"] in generated
                   for p in rail["meshes"][n["mesh"]]["primitives"]}
        self.assertEqual({m["name"] for m in scene["materials"]},
                         {rail["materials"][i]["name"] for i in fabrics} |
                         {"ArmInsert", "HoodShell", "HoodLining", "HoodPink", "HoodDown"})
        self.assertNotIn("skins", scene)
        self.assertNotIn("images", scene)
        data = (Path(__file__).resolve().parents[1] / "desktop/outfits.glb").read_bytes()
        start = 28 + struct.unpack_from("<I", data, 12)[0]
        straps = {"Sundress": "SundressFloral", "StarryDress": "StarryVelvet",
                  "SwimDress": "SwimMain", "Swimsuit": "SwimsuitTrim", "RoseSet": "RoseJersey"}
        panels = {"HoodiePrint", "TeePrint", "SailorJersey", "KnitCable", "SundressFloral", "SwimsuitRib",
                  "LilacGingham", "WeddingLace", "SwimMain", "StrawberryPrint", "StarryVelvet", "RoseJersey"}
        for name, parts in by_name.items():
            sides: set[bool] = set()
            front: list[float] = []
            widths: list[float] = []
            for part in parts:
                attributes = part["attributes"]
                coords = scene["accessors"][attributes["POSITION"]]
                for channel in ("COLOR_0", "NORMAL", "TEXCOORD_0"):
                    self.assertEqual(coords["count"], scene["accessors"][attributes[channel]]["count"], name)
                fabric = scene["materials"][part["material"]]["name"]
                if fabric in {"HoodShell", "HoodLining", "HoodPink", "HoodDown", "HoodiePrint"}:
                    self.assertEqual(name, "Hoodie")
                if fabric == "HoodShell":
                    self.assertGreater(coords["max"][1], 1.65)
                    self.assertLess(coords["min"][1], 1.27)
                if fabric == "HoodDown":
                    self.assertLess(coords["max"][1], 1.35)
                if fabric == "ArmInsert":
                    continue
                view = scene["bufferViews"][coords["bufferView"]]
                offset = start + view.get("byteOffset", 0) + coords.get("byteOffset", 0)
                self.assertEqual(coords["componentType"], 5126)
                for i in range(coords["count"]):
                    x, y, z = struct.unpack_from("<fff", data, offset + i * view.get("byteStride", 12))
                    if name == "SailorTop" and abs(x) < .026 and z < -.036:
                        self.assertLess(y, 1.236, "Blouse neckline filled in")
                    if fabric in panels:
                        if 1.14 < y < 1.17 and abs(x) < .05:
                            front.append(z)
                        if 1.045 < y < 1.069 or (name == "RoseSet" and 1.113 <= y < 1.118):
                            widths.append(abs(x))
                    if name == "RoseSet":
                        self.assertFalse(.910 < y < 1.109, "Bikini waistband or bralette outside its fitted height")
                        self.assertGreater(y, .757, "Brief extends into a shorts leg")
                    if name in straps and y > 1.25:
                        # Only the two narrow matching straps may rise above the neckline.
                        self.assertEqual(fabric, straps[name])
                        self.assertTrue(.073 < abs(x) < .106, name)
                        sides.add(x > 0)
            if name in straps:
                self.assertEqual(sides, {True, False}, name)
            # Pink sweater bind-space measurements, allowing for pleats and the swim flounce.
            self.assertAlmostEqual(max(widths), .124, delta=.004, msg=name)
            self.assertAlmostEqual(min(front), -.136, delta=.014 if name == "SwimDress" else .004, msg=name)

    def test_window_and_prints(self) -> None:
        scene = load_scene("bedroom.glb")
        parts = {n["name"]: scene["meshes"][n["mesh"]]["primitives"] for n in scene["nodes"]}
        def bounds(group: str, attribute: str = "POSITION") -> list[dict]:
            return [scene["accessors"][p["attributes"][attribute]] for p in parts[group]]
        view, = bounds("Panorama")
        self.assertEqual(view["count"],4)
        for axis,lo,hi in ((0,-2.473,-2.473),(1,.88,2.32),(2,-.96,1.2)):
            self.assertAlmostEqual(view["min"][axis],lo,places=5)
            self.assertAlmostEqual(view["max"][axis],hi,places=5)
        for sash in bounds("MovingSash"):
            self.assertGreater(sash["min"][2]-1.006,-.96)
            self.assertLess(sash["max"][2],1.2)
        cloth, rings = bounds("Curtains")
        self.assertTrue(.006<cloth["min"][1]<.035)
        self.assertLess(cloth["max"][2],1.69)
        self.assertLess(rings["min"][1],cloth["max"][1])
        self.assertGreater(rings["max"][1],2.514)
        self.assertEqual([scene["materials"][p["material"]]["name"] for p in parts["Curtains"]],
                         ["Voile","Brass"])
        curtain = next(m for m in scene["meshes"] if m["name"]=="Curtains")
        self.assertEqual(curtain["extras"]["targetNames"],["Halfway","Drawn"])
        for section in parts["Curtains"]:
            self.assertEqual(len(section["targets"]),2)
            base = scene["accessors"][section["attributes"]["POSITION"]]
            for i,target in enumerate(section["targets"]):
                offset = scene["accessors"][target["POSITION"]]
                self.assertEqual(offset["count"],base["count"])
                self.assertGreater(base["min"][1]+offset["min"][1],0.)
                self.assertAlmostEqual(-offset["min"][2],offset["max"][2],delta=.03)
                self.assertAlmostEqual(offset["max"][2],(i+1)*.45,delta=.05)
        prints, = bounds("Prints","TEXCOORD_0")
        self.assertEqual(prints["count"],16)
        # Blender does not write optional min/max metadata for UVs. Read the GLB buffer.
        self.assertEqual((prints["componentType"],prints["type"]),(5126,"VEC2"))
        view_data = scene["bufferViews"][prints["bufferView"]]
        path = Path(__file__).resolve().parents[1]/"desktop"/"bedroom.glb"
        with path.open("rb") as f:
            f.seek(12)
            json_size, = struct.unpack("<I",f.read(4))
            start = 28+json_size+view_data.get("byteOffset",0)+prints.get("byteOffset",0)
            corners: set[tuple[float,float]] = set()
            for i in range(prints["count"]):
                f.seek(start+view_data.get("byteStride",8)*i)
                u,v = struct.unpack("<ff",f.read(8))
                corners.add((round(u,3),round(v,3)))
        edges = (.005,.495,.505,.995)
        self.assertEqual(corners,{(u,v) for u in edges for v in edges})
        for name in ("spring_view","wall_prints"):
            art = Path(__file__).resolve().parents[1]/"desktop"/"surfaces"/f"{name}.png"
            with art.open("rb") as file:
                self.assertEqual(file.read(8),b"\x89PNG\r\n\x1a\n")

    def test_bed_and_linen(self) -> None:
        scene = load_scene("bed.glb")
        parts = {n["name"]: scene["meshes"][n["mesh"]]["primitives"] for n in scene["nodes"]}
        self.assertEqual(set(parts), {"Platform","Headboard","Upholstery","Mattress","Pillow","Duvet"})
        self.assertEqual({scene["materials"][p["material"]]["name"] for p in parts["Duvet"]},
                         {"Sage","Lining","Welt"})
        for name, surfaces in parts.items():
            for surface in surfaces:
                attrs = surface["attributes"]
                self.assertTrue({"TEXCOORD_0","NORMAL","TANGENT"} <= attrs.keys())
                if name in ("Pillow","Duvet","Upholstery"):
                    self.assertIn("COLOR_0",attrs)
                bounds = scene["accessors"][attrs["POSITION"]]
                self.assertGreaterEqual(bounds["min"][1],0.)
                self.assertGreater(bounds["min"][2],-1.2)
                # Preserve a walking path on the left and keep the centre line clear.
                self.assertGreater(bounds["min"][0]-.915,-2.3+.41)
                self.assertLess(bounds["max"][0]-.915,0.)
                if name=="Duvet":
                    self.assertGreater(bounds["min"][1],.015)
                if name=="Pillow":
                    self.assertGreaterEqual(bounds["min"][1],.529)
        self.assertAlmostEqual(min(scene["accessors"][p["attributes"]["POSITION"]]["min"][1]
                                   for p in parts["Pillow"]),.53,places=3)

    def test_top_drawer_stationery(self) -> None:
        scene = load_scene("stationery.glb")
        box = load_scene("gaming_corner.glb")
        pencil = next(n for n in box["nodes"] if n["name"]=="Pencil")
        parts = box["meshes"][pencil["mesh"]]["primitives"]
        liner = next(p for p in parts if box["materials"][p["material"]]["name"]=="Plum")
        felt = box["accessors"][liner["attributes"]["POSITION"]]
        bounds: dict[str, tuple[float, float]] = {}
        for obj in scene["nodes"]:
            pieces = scene["meshes"][obj["mesh"]]["primitives"]
            pos = [scene["accessors"][p["attributes"]["POSITION"]] for p in pieces]
            lo = [v+min(a["min"][i] for a in pos) for i,v in enumerate(obj["translation"])]
            hi = [v+max(a["max"][i] for a in pos) for i,v in enumerate(obj["translation"])]
            self.assertAlmostEqual(lo[1],felt["max"][1],places=5)
            self.assertLess(hi[1],.6675)
            for axis in (0,2):
                self.assertGreater(lo[axis],felt["min"][axis])
                self.assertLess(hi[axis],felt["max"][axis])
            bounds[obj["name"]] = (lo[0],hi[0])
        self.assertEqual(set(bounds),{"Diary","Pen"})
        self.assertLess(bounds["Pen"][1],bounds["Diary"][0])

    def test_gaming_corner(self) -> None:
        scene = load_scene("gaming_corner.glb")
        nodes = {node["name"]:node for node in scene["nodes"]}
        moving = {f"{part}{i}" for part in ("Tyres","Fork") for i in range(5)}
        self.assertEqual(set(nodes),{"WritingTop","Carcass","Pencil","Middle","File","Casters",
                                     "Swivel","Back","Arms","Lift"} | moving)
        def sections(name: str) -> list[dict]:
            return scene["meshes"][nodes[name]["mesh"]]["primitives"]
        def bounds(name: str) -> list[dict]:
            return [scene["accessors"][p["attributes"]["POSITION"]] for p in sections(name)]
        self.assertEqual(nodes["Casters"]["translation"],nodes["Swivel"]["translation"])
        self.assertAlmostEqual(max(p["max"][1] for p in bounds("WritingTop")),.75425,delta=.003)
        for i in range(5):
            name = f"Tyres{i}"
            x,y,z = nodes[name]["translation"]
            a,_,b = nodes[f"Fork{i}"]["translation"]
            self.assertAlmostEqual((x-a)**2+(z-b)**2,.019**2,places=7)
            self.assertAlmostEqual(y,.033,places=6)
            self.assertAlmostEqual(y+min(p["min"][1] for p in bounds(name)),0.,places=6)
        self.assertGreater(max(p["max"][1] for p in bounds("Back")),1.31)
        def upholstery(part: str, material: str) -> dict:
            section = next(p for p in sections(part) if scene["materials"][p["material"]]["name"]==material)
            return scene["accessors"][section["attributes"]["POSITION"]]
        seat = upholstery("Swivel","Satin")
        lumbar = upholstery("Back","Bow")
        self.assertAlmostEqual(seat["max"][0]-seat["min"][0],.59,places=4)
        self.assertGreater(seat["max"][2]-seat["min"][2],.55)
        self.assertGreater(seat["max"][2]-lumbar["max"][2],.40)
        for section in sections("Swivel")+sections("Arms")+sections("Back"):
            attrs = section["attributes"]
            self.assertTrue({"TEXCOORD_0","COLOR_0","NORMAL","TANGENT"}<=attrs.keys())
            self.assertNotIn("TEXCOORD_1",attrs)
        # Distance to the tabletop and drawer pedestal exceeds the chair's full swivel radius.
        center = nodes["Swivel"]["translation"]
        self.assertGreater(min(p["min"][2] for p in bounds("WritingTop"))-center[2],.45)
        for slide in ("Pencil","Middle","File"):
            self.assertGreater(min(p["min"][0] for p in bounds(slide))-center[0],.49)
        for name,node in nodes.items():
            x,_,z = node.get("translation",[0.,0.,0.])
            for p in bounds(name):
                self.assertLess(x+p["max"][0]+1.36,2.26)
                self.assertLess(z+p["max"][2]+2.19,2.55)
                self.assertGreater(z+p["min"][2]+2.19,.804)

    def test_compact_sofa(self) -> None:
        scene = load_scene("sofa.glb")
        parts = {n["name"]: scene["meshes"][n["mesh"]]["primitives"] for n in scene["nodes"]}
        self.assertEqual(set(parts), {"Joinery","Apron","Wrap","Seat","Backs"})
        self.assertEqual({scene["materials"][p["material"]]["name"] for p in parts["Backs"]},
                         {"Chenille","Button","Piping"})
        for part, surfaces in parts.items():
            for surface in surfaces:
                attrs = surface["attributes"]
                self.assertTrue({"TEXCOORD_0","NORMAL","TANGENT"} <= attrs.keys())
                if part!="Joinery":
                    self.assertIn("COLOR_0",attrs)
                bounds = scene["accessors"][attrs["POSITION"]]
                self.assertGreaterEqual(bounds["min"][1],0.)
                self.assertGreater(bounds["min"][0],-.70)
                self.assertLess(bounds["max"][0],.70)
                self.assertGreater(bounds["min"][2],-.45)
                self.assertLess(bounds["max"][2],.45)
        feet = [scene["accessors"][p["attributes"]["POSITION"]]["min"][1] for p in parts["Joinery"]]
        self.assertAlmostEqual(min(feet),0.)
        top = max(scene["accessors"][p["attributes"]["POSITION"]]["max"][1] for p in parts["Seat"])
        self.assertTrue(.43 < top < .48)

    def test_hand_presets(self) -> None:
        folder = Path(__file__).resolve().parents[1] / "desktop"
        poses = json.loads((folder/"finger_poses.json").read_text())
        self.assertEqual(set(poses), {"relax","fan","open","fist","pinch","point","peace","cup","pull"})
        for name, pose in poses.items():
            self.assertEqual(len(pose), 6, name)
            for digit in pose[:5]:
                self.assertEqual(len(digit), 4, name)
                for value, low, high in zip(digit, (-10,0,0,-25), (86,105,75,55)):
                    self.assertTrue(low <= value <= high, name)

    def test_keyboard_contacts(self) -> None:
        keys = [n for n in load_scene("workspace.glb")["nodes"] if n["name"].startswith("Key_")]
        expected = {f"Key_{row}_{i}" for row, count in enumerate((14, 14, 13, 12, 8))
                    for i in range(count)}
        self.assertEqual({n["name"] for n in keys}, expected)
        self.assertEqual(len({tuple(n["translation"]) for n in keys}), 61)
        for key in keys:
            x, y, z = key["translation"]
            self.assertAlmostEqual(y, .83, places=5)
            self.assertTrue(1.86 < x < 2.14 and 9.57 < z < 9.66)

    def test_mouse_on_mat(self) -> None:
        scene = load_scene("workspace.glb")
        mouse = next(n for n in scene["nodes"] if n["name"] == "Mouse")
        x, y, z = mouse["translation"]
        bounds = [scene["accessors"][p["attributes"]["POSITION"]]
                  for p in scene["meshes"][mouse["mesh"]]["primitives"]]
        self.assertAlmostEqual(y + min(b["min"][1] for b in bounds), .806, places=4)
        self.assertLess(x + max(b["max"][0] for b in bounds), 1.763)
        self.assertGreater(z + min(b["min"][2] for b in bounds), 9.506)
        self.assertLess(z + max(b["max"][2] for b in bounds), 10.116)

    def test_surface_contract(self) -> None:
        scene = load_scene("bedroom.glb")
        names = {m["name"] for m in scene["materials"]}
        self.assertTrue({"Lime","Oak","Walnut","Roof","Brass","Bronze","Floor"} <= names)
        for mesh in scene["meshes"]:
            for part in mesh["primitives"]:
                self.assertIn("TEXCOORD_0", part["attributes"])
