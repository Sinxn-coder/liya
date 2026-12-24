"""Keep only numeric measurements from Unreal CSV, excluding machine metadata."""
import csv
import sys
from pathlib import Path
from statistics import mean

csv.field_size_limit(20_000_000)
root = Path(__file__).resolve().parent
out = root.parent / "docs" / ("world" if "--furnished" in sys.argv else "overhaul")
with Path(sys.argv[1]).open(encoding="utf-8-sig", newline="") as stream:
    rows = csv.reader(stream)
    index = next(rows).index("FrameTime")
    frames = []
    for row in rows:
        if len(row) <= index or row[index] == "FrameTime":
            break
        frames.append(float(row[index]))
    if len(frames) < 1000:
        raise ValueError("Expected at least 1000 frames")
with (out / "unreal-ms.csv").open("w", newline="") as stream:
    writer = csv.writer(stream)
    writer.writerow(["frame","milliseconds"])
    writer.writerows(enumerate(frames,1))
with Path(sys.argv[2]).open() as stream:
    rows = csv.reader(stream)
    next(rows)
    samples = [list(map(float,row)) for row in rows]
end = sum(frames)/1000
data = sorted(frames[-800:])
start = end-sum(data)/1000
print("First ms",frames[0],"window",start,end,"p50/95/99",*[data[i] for i in (400,760,792)],"fps",1000/mean(data))
active = [r for r in samples if start+1 < r[0] < end-1]
print("CPU",(active[-1][1]-active[0][1])/(active[-1][0]-active[0][0])*100/12)
print("working MiB, gpu %, gpu MiB",*[mean(r[i] for r in active)/unit for i,unit in [(2,1048576),(3,1),(4,1)]])
