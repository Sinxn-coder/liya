"""Retarget the straight portions before each performer turns around."""
from hashlib import sha256
import json
from pathlib import Path

from .capture import read, retarget, xyz
from .motion import mul, rotate

SOURCES = {
    "backward": ("141_31", 102, 162, 90, "a9ca1f5df8dfdb8eafc8e5ab0642aae3ecee25c649504a1f6424eb134312667e"),
    "right step": ("141_33", 308, 380, 180, "e008a287501a30a377e3f99fa748bc45494b9e420e3a9881d3e6e73f97de7071"),
}


def mirror(row: list[float], bones: list[str]) -> list[float]:
    # Reflect both the rest and the animated frame across the sagittal plane.
    out = [-row[0], *row[1:3]]
    for name in bones:
        other = name.replace("_L_", "_R_") if "_L_" in name else name.replace("_R_", "_L_")
        i = 3 + 4*bones.index(other)
        x, y, z, w = row[i:i+4]
        out.extend((x, -y, -z, w))
    return out


def add_travel(data: dict, nodes: dict) -> None:
    base = json.loads(Path("desktop/poses.json").read_text())
    bones = data["bones"]
    if bones != base["bones"]:
        raise ValueError("Travel clips need the Free3 track layout")
    for label, (name, start, end, angle, digest) in SOURCES.items():
        path = Path(".local/cmu") / (name + ".amc")
        if sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Check CMU capture {path}")
        # Use one heading over the whole clip so the captured pelvic turn survives.
        rotation = xyz((0, angle, 0))
        frames = [({k: mul(rotation, v) for k, v in q.items()},
                   {k: rotate(rotation, v) for k, v in p.items()})
                  for q, p in read(name)[start:end+1]]
        clip = retarget(name, nodes, bones, base["clips"]["rest"]["samples"], aligned=frames)
        backward = label == "backward"
        # Adapt the fast original takes to a cautious indoor pace.
        clip["stride"] = .77 if backward else .405
        clip["directional"] = True
        for row in clip["samples"]:
            row[0] *= .67 if backward else .45
            row[1] *= .65
            row[2] *= .36
        data["clips"][label] = clip
        print(label, name, len(clip["samples"]), "keys")
    right = data["clips"]["right step"]
    data["clips"]["left step"] = {**right, "samples": [mirror(row, bones) for row in right["samples"]]}
