"""Inspect 60 Hz joint samples captured with --film --kinematics."""
import csv
import math
from pathlib import Path

def main() -> None:
    with Path(".local/kinematics.csv").open() as stream:
        rows = list(csv.reader(stream))
    for i,label in enumerate(("hip","head","Lfoot","Rfoot","Lhand","Rhand","Ltoe","Rtoe","Lindex","Rindex")):
        start = 4+3*i
        points = [tuple(map(float,r[start:start+3])) for r in rows]
        speeds = [math.dist(a,b)*60 for a,b in zip(points,points[1:])]
        peaks = []
        for j in sorted(range(len(speeds)),key=speeds.__getitem__,reverse=True):
            if all(abs(j-k)>18 for k in peaks):
                peaks.append(j)
                if len(peaks)==4:
                    break
        print(label," ".join(f"{speeds[j]:.2f}@{float(rows[j][0]):.2f}/{rows[j][1]}" for j in peaks))

if __name__=="__main__":
    main()
