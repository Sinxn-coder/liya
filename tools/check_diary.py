"""Exercise the real launcher and Godot against an isolated temporary diary."""
import asyncio
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from .launch_bedroom import run


async def main() -> int:
    base = Path(__file__).resolve().parents[1]
    os.environ["LIYA_DIARY_TEST"] = "isolated"
    with TemporaryDirectory(prefix="liya-diary-") as tmp:
        folder = Path(tmp)
        if "--movie" in sys.argv:
            fps = int(sys.argv[-1])
            return await run(folder, ["--write-movie", str(base/".local/diary.avi"),
                                      "--fixed-fps", str(fps), "--quit-after", str(12*fps),
                                      "--log-file", str(base/".local/diary-review.log"),
                                      "--script", "res://review_diary.gd"])
        from runtime.diary import Diary
        for stage in ("write", "read"):
            code = await run(folder, ["--headless", "--log-file", str(base/f".local/diary-{stage}.log"),
                                      "--script", "res://check_diary.gd", "--", stage])
            if code:
                return code
        page = Diary(folder).request("diary.read", {"page":"1"})["data"]
        if page["text"] != "evening!" or page["ink"][0][0] != 2:
            raise RuntimeError("Re-edit or ink did not persist")
        print("Saved page verified after both windows closed")
        return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
