"""Blender background check of Godot --film --clasp --check-clasp captures."""
from pathlib import Path
import struct
import numpy as np
from mathutils.bvhtree import BVHTree


def verify() -> None:
    counts, faces = [], []
    with (Path(__file__).resolve().parents[1]/".local/clasp.bin").open("rb") as stream:
        for _ in range(3):
            vertices, indices = struct.unpack("<II", stream.read(8))
            assert vertices and indices
            counts.append(vertices)
            faces.append(np.fromfile(stream, "<i4", indices).reshape(-1,3).tolist())
        frames = np.fromfile(stream, "<f4").reshape(-1,sum(counts),3)
    rest, frames = frames[0], frames[1:]
    assert len(frames)>0
    hits = []
    cuts = np.cumsum(counts)[:-1]
    # Ignore shared edges and adjacent skin at UV seams when testing self contact.
    centers = [p[np.asarray(tri)].mean(axis=1) for p,tri in zip(np.split(rest,cuts),faces)]
    for i,frame in enumerate(frames):
        parts = np.split(frame,cuts)
        trees = [BVHTree.FromPolygons(points.tolist(),tris,all_triangles=True)
                 for points,tris in zip(parts,faces)]
        for side in range(2):
            for other in range(side,3):
                pairs = trees[side].overlap(trees[other])
                if side==other and pairs:
                    a,b = np.asarray(pairs).T
                    pairs = np.asarray(pairs)[np.linalg.norm(centers[side][a]-centers[side][b],axis=1)>.012]
                if len(pairs) and not any(hit[1:3]==(side,other) for hit in hits):
                    print("First contact",i,side,other,[(centers[side][a]*1000).round().tolist()+(centers[other][b]*1000).round().tolist() for a,b in pairs[::max(1,len(pairs)//4)]])
                if len(pairs):
                    hits.append((i,side,other,len(pairs)))
    from collections import Counter
    print(Counter((a,b) for _,a,b,_ in hits))
    print("Frames",len(frames),"intersecting frames",len(hits),hits[:12],hits[-4:])
    assert not hits


verify()
