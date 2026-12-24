"""Offline temporal review. Requires numpy and opencv-python-headless."""
from pathlib import Path
import csv
import sys
import cv2
import numpy as np


def analyze(stem: Path) -> None:
    video = cv2.VideoCapture(str(stem.with_suffix(".mp4")))
    fps = video.get(cv2.CAP_PROP_FPS)
    if not fps:
        raise ValueError(stem)
    samples = []
    prev = None
    while True:
        ok, frame = video.read()
        if not ok:
            break
        gray = cv2.resize(cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY), (320,180))
        if prev is not None:
            flow = cv2.calcOpticalFlowFarneback(prev,gray,None,.5,3,15,3,5,1.1,0)
            # Discount camera translation estimated from image margins.
            shift = np.median(flow[:,[ *range(48), *range(272,320)]],axis=(0,1))
            roi = flow[36:169,103:220]-shift
            samples.append((np.percentile(np.linalg.norm(roi,axis=2),95),
                            np.mean(np.abs(gray.astype(float)-prev))))
        prev = gray
    video.release()
    flow = np.array(samples)
    print(stem.name,len(flow)+1,"frames",fps,"fps. Center flow p95 px per frame, camera translation compensated")
    print("largest changes",[(round((i+2)/fps,2),round(float(diff),2)) for i,diff in sorted(enumerate(abs(np.diff(flow[:,0]))),key=lambda p:-p[1])[:5]])
    if not stem.with_suffix(".csv").exists():
        return
    with stem.with_suffix(".csv").open() as stream:
        rows = list(csv.reader(stream))
    p = np.array([r[4:] for r in rows],float).reshape(-1,10,3)
    acceleration = np.linalg.norm(np.diff(p,n=2,axis=0),axis=2)*3600
    for state in dict.fromkeys(r[1] for r in rows):
        indices = [i for i,r in enumerate(rows[1:-1]) if r[1]==state]
        if len(indices)<5:
            continue
        a = acceleration[indices]
        j,k = np.unravel_index(a.argmax(),a.shape)
        print(state,"peak accel m/s²",round(float(a[j,k]),2),"at",round((indices[j]+1)/60,2),
              ["hips","head","L ankle","R ankle","L hand","R hand","L toe","R toe","L index","R index"][k],
              "p99",round(float(np.percentile(a,99)),2))


if __name__ == "__main__":
    for name in sys.argv[1:]:
        analyze(Path(name))
