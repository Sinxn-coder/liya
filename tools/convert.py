"""Convert reviewed local VRoid 0.x only. Preserve mesh morph names for Godot."""
import hashlib
import json
import math
from pathlib import Path
import struct


def tailor_cuffs(doc: dict, binary: bytes) -> bytes:
    """Shorten B's oversize sleeves in bind space and anchor each cuff to the forearm."""
    blob = bytearray(binary)
    body = next(n for n in doc["nodes"] if n.get("name")=="Body")
    palette = [doc["nodes"][n]["name"] for n in doc["skins"][body["skin"]]["joints"]]
    def offset(i: int) -> int:
        a = doc["accessors"][i]
        return 8 + doc["bufferViews"][a["bufferView"]]["byteOffset"] + a.get("byteOffset",0)
    for part in doc["meshes"][body["mesh"]]["primitives"]:
        if "Tops" not in doc["materials"][part["material"]]["name"]:
            continue
        attrs = part["attributes"]
        indices = part["indices"]
        assert doc["accessors"][indices]["componentType"]==5125
        vertices = set(struct.unpack_from("<%dI"%doc["accessors"][indices]["count"],binary,offset(indices)))
        for i in vertices:
            start = offset(attrs["POSITION"])+i*12
            x,y,z = struct.unpack_from("<3f",binary,start)
            if abs(x)<=.36:
                continue
            k = min(1.,(abs(x)-.36)/.258)
            radius = 1-.27*k*k
            tip = math.copysign(abs(x)-.107*k,x)
            struct.pack_into("<3f",blob,start,tip,1.201+(y-1.201)*radius,-.014+(z+.014)*radius)
            if abs(x)>.46:
                joint = palette.index("J_Bip_"+("R" if x>0 else "L")+"_LowerArm")
                struct.pack_into("<4H",blob,offset(attrs["JOINTS_0"])+i*8,joint,0,0,0)
                struct.pack_into("<4f",blob,offset(attrs["WEIGHTS_0"])+i*16,1,0,0,0)
    return bytes(blob)


def convert(path: Path) -> None:
    data = path.read_bytes()
    output = {
        "725caa3b0d1112488b1049f2e2de4b12147032cdcb1aebadc5843d68d7943a76":".local/free3.glb",
        "b86b0b8a66d48911431d6f920a5211a974226f83aa672eca3f3dfade58ac346e":"desktop/liya.glb",
        "4a271bd3b5a3d19e054fd113ee154635b72e7141f4a8ccbcdba3c7f9cea6ee8d":".local/iris.glb",
    }.get(hashlib.sha256(data).hexdigest())
    if not output:
        raise ValueError("Unknown avatar digest")
    magic, version, size, length, tag = struct.unpack_from("<4sIII4s", data)
    if (magic, version, size, tag) != (b"glTF", 2, len(data), b"JSON"):
        raise ValueError("Incomplete VRM")
    doc = json.loads(data[20:20+length])
    if any("uri" in item for item in doc["images"] + doc["buffers"]):
        raise ValueError("External reference")
    vrm = doc.pop("extensions")["VRM"]
    print(vrm["meta"]["title"], len(vrm["humanoid"]["humanBones"]), len(doc["materials"]))
    doc.pop("extensionsUsed", None)
    for material in doc["materials"]:
        material.pop("extensions", None)
        if material["alphaMode"] == "BLEND":
            material.update(alphaMode="MASK", alphaCutoff=0.25)
    for mesh in doc["meshes"]:
        names = mesh["primitives"][0].get("extras", {}).get("targetNames", [])
        if names:
            mesh["extras"] = {"targetNames": [name.split("Fcl_")[-1] for name in names]}
    raw = json.dumps(doc, separators=(",", ":")).encode()
    raw += b" " * (-len(raw) % 4)
    binary = data[20+length:]
    if output.endswith("iris.glb"):
        binary = tailor_cuffs(doc,binary)
    Path(output).write_bytes(struct.pack("<4sIII4s", magic, version,
        size+len(raw)-length, len(raw), tag) + raw + binary)


if __name__ == "__main__":
    convert(Path(".local/A.vrm"))
    if Path(".local/B.vrm").is_file():
        convert(Path(".local/B.vrm"))
    if Path(".local/free3.vrm").is_file():
        convert(Path(".local/free3.vrm"))
