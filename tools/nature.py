"""Fetch reviewed CC0 scene data using the Poly Haven public metadata."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import subprocess

BASE = "https://dl.polyhaven.org/file/ph-assets/"
OUT = Path("desktop/nature")


def get(item: tuple[str,dict]) -> None:
    name, spec = item
    url = spec["url"]
    file = (OUT/name).resolve()
    if not file.is_relative_to(OUT.resolve()) or not url.startswith(BASE) or file.suffix not in (".bin",".jpg",".png",".gltf",".hdr"):
        raise ValueError(name)
    file.parent.mkdir(parents=True,exist_ok=True)
    def valid() -> bool:
        return file.exists() and hashlib.md5(file.read_bytes()).hexdigest()==spec["md5"]
    if not valid():
        subprocess.run(["curl.exe","--retry","3","--max-time","160","-fsSL",url,"-o",str(file)],check=True)
        if not valid():
            raise ValueError(name)
    print(name, file.stat().st_size)


if __name__=="__main__":
    files={"garden_nook_2k.hdr":{"url":BASE+"HDRIs/hdr/2k/garden_nook_2k.hdr","md5":"99142053fd20c3fdba96cbde5cdafe11"}}
    for model, digest in [("potted_plant_01","199e9e3d68f5447142db4066d60ae3f0")]:
        manifest=json.loads(Path(f"tools/{model}.json").read_text(encoding="utf-8-sig"))
        manifest[model+"_1k.gltf"]={"url":BASE+f"Models/gltf/1k/{model}/{model}_1k.gltf","md5":digest}
        for key, entry in manifest.items():
            files[model+"/"+key]=entry
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(get, files.items()))
