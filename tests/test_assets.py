import asyncio
import json
import math
import tempfile
import unittest
from pathlib import Path
from unittest.mock import AsyncMock, patch

from runtime.verify import verify, matches, FILES


class Verification(unittest.IsolatedAsyncioTestCase):
    def test_motion_tracks(self) -> None:
        motion = json.loads((Path(__file__).resolve().parents[1]/"desktop/poses.json").read_text())
        names = motion["bones"]
        self.assertEqual(len(set(names)),52)
        for first,side in ((21,"L"),(37,"R")):
            self.assertEqual(names[first:first+15],[
                f"J_Bip_{side}_{finger}{joint}" for finger in ("Index","Middle","Ring","Little","Thumb")
                for joint in (1,2,3)])
        for name,clip in motion["clips"].items():
            for row in clip["samples"]:
                for i in range(3,len(row),4):
                    self.assertAlmostEqual(math.hypot(*row[i:i+4]),1,places=5,msg=name)
        for name in ("left","right"):
            curve = motion["clips"][name]["turn"]
            self.assertEqual((curve[0],curve[-1]),(0,1))
        walk = motion["clips"]["walk"]["samples"]
        for i in range(3,len(walk[0]),4):
            dot = sum(walk[0][j]*walk[-1][j] for j in range(i,i+4))
            self.assertAlmostEqual(abs(dot),1,places=5)

    async def test_local_files(self) -> None:
        directory = Path(__file__).resolve().parents[1]/"desktop"
        if not all((directory/n).exists() for n in FILES):
            self.skipTest("Requires the reviewed local assets")
        send = AsyncMock()
        await verify(send,directory)
        self.assertEqual(send.await_args.args[0]["params"]["state"],"verified")
        data = json.loads((directory/"poses.json").read_text())
        for clip in data["clips"].values():
            for sample in clip["samples"]:
                self.assertEqual(len(sample),3+4*len(data["bones"]))

    async def test_untrusted(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            send = AsyncMock()
            folder = Path(temp).resolve()
            (folder/"liya.glb").write_bytes(b"wrong")
            self.assertFalse(matches(folder,"../liya.glb"))
            await verify(send,folder)
            self.assertEqual(send.await_args.args[0]["params"]["state"],"mismatch")

    async def test_cancel(self) -> None:
        send = AsyncMock()
        with patch("runtime.verify.asyncio.to_thread",side_effect=asyncio.CancelledError):
            with self.assertRaises(asyncio.CancelledError):
                await verify(send,Path.cwd())
        self.assertEqual(send.await_args.args[0]["params"]["state"],"cancelled")
