"""Resumable project-local Godot template installer."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
from pathlib import Path
import subprocess
import zipfile

URL = "https://godot-releases.nbg1.your-objectstorage.com/4.8-stable/Godot_v4.8-stable_export_templates.tpz"
SHA = "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78"
SIZE = 1351038273
STEP = 16*1024*1024


def fetch(start: int) -> Path:
    part = Path(f".local/templates-{start}.part")
    end = min(start+STEP, SIZE)
    if not part.exists() or part.stat().st_size != end-start:
        subprocess.run(["curl.exe","-fsSL","--retry","3","--max-time","180","--max-filesize",str(STEP),
                        "-r",f"{start}-{end-1}",URL,"-o",str(part)], check=True)
    if part.stat().st_size != end-start:
        raise ValueError(start)
    return part


if __name__ == "__main__":
    archive = Path(".local/templates-full.tpz")
    with ThreadPoolExecutor(6) as pool, archive.open("wb") as dest:
        for chunk in pool.map(fetch, range(0,SIZE,STEP)):
            dest.write(chunk.read_bytes())
    with archive.open("rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != SHA:
            raise ValueError("Template digest")
    target = Path(".local/godot/editor_data/export_templates/4.8.stable")
    with zipfile.ZipFile(archive) as z:
        for item in z.infolist():
            if item.is_dir():
                continue
            item.filename = Path(item.filename).name
            z.extract(item, target)
    print((target/"version.txt").read_text())
