"""Record the local character lab. Existing MP4s survive failed captures."""
import argparse
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
GODOT = ROOT / ".local/godot/Godot_v4.8-stable_win64_console.exe"
TAKES = ("actions","detail","contacts","travel","poses","steps","face","review","wait","support","directions","studio")


def capture(take: str, fps: int) -> None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg or not GODOT.is_file():
        raise RuntimeError("Install the project Godot build and put ffmpeg on PATH.")
    if take not in TAKES:
        raise ValueError(take)
    path = ROOT / ".local" / ("lab-"+take)
    avi = path.with_suffix(".avi")
    log = path.with_suffix(".log")
    result = ROOT / "docs/world" / ("lab-"+take+".mp4")
    temporary = path.with_suffix(".pending.mp4")
    with log.open("wb") as stream:
        subprocess.run([str(GODOT),"--path",str(ROOT/"desktop"),
                        "--write-movie",str(avi),"--fixed-fps",str(fps),
                        "--quit-after",str(40*fps),"res://character_lab.tscn",
                        "--","--take="+take],cwd=ROOT,check=True,timeout=360,
                       stdout=stream,stderr=subprocess.STDOUT)
    text = log.read_text(encoding="utf-8",errors="replace")
    if "LAB frames" not in text or any(s in text for s in ("ERROR:","contact missed","incomplete for")):
        raise RuntimeError(f"Recording failed. Inspect {log}")
    if take in ("actions","contacts") and "LAB release mm" not in text:
        raise RuntimeError(f"Missing release event in {log}")
    # Keep the avatar at native resolution with the reference's aspect ratio.
    framing = ["-vf","crop=844:720"] if take=="studio" else []
    subprocess.run([ffmpeg,"-loglevel","error","-y","-i",str(avi),*framing,
                    "-c:a","aac","-c:v","libx264","-preset","veryfast",
                    "-threads","4","-crf","18","-pix_fmt","yuv420p",
                    "-movflags","+faststart",str(temporary)],check=True,timeout=180)
    temporary.replace(result)
    print(result, next(s for s in text.splitlines() if "LAB frames" in s))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("takes",nargs="+",choices=TAKES+("all",))
    parser.add_argument("--fps",type=int,choices=(20,24,30,60))
    args = parser.parse_args()
    for name in TAKES if "all" in args.takes else args.takes:
        capture(name,args.fps or (30 if name in ("studio","actions","support","directions","wait") else 20))


if __name__ == "__main__":
    main()
