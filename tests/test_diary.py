"""Exercise protected diary snapshots without opening a personal profile."""
import base64
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from runtime.core import Runtime
from runtime.diary import Diary


class DiaryPages(unittest.IsolatedAsyncioTestCase):
    def setUp(self) -> None:
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.session = Diary(self.root)
        self.runtime = Runtime(None, None, diary_folder=self.root)

    async def call(self, method: str, **params: str) -> dict:
        packet = json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":params})
        return await self.runtime.rpc(packet, diary=self.session)

    async def write(self, page: int, text: str, rev: str = "0", points: int = 1) -> dict:
        data = {"text":text,"date":"2026-12-19","ink":[[2]+[128,320]*points],"color":3}
        raw = base64.b64encode(json.dumps(data).encode("utf8")).decode("ascii")
        chunks = [raw[i:i+2048] for i in range(0,len(raw),2048)]
        for i,chunk in enumerate(chunks):
            reply = await self.call("diary.write", page=str(page), revision=rev,
                                    part=str(i), count=str(len(chunks)), data=chunk)
            if i+1<len(chunks):
                self.assertEqual(reply["result"],{"next":i+1})
        return reply

    async def test_fifty_independent_pages(self) -> None:
        for n in range(1,51):
            self.assertIn("revision",(await self.write(n,f"My diary entry {n}"))["result"])
        self.session = Diary(self.root)
        for n in range(50,0,-1):
            result = (await self.call("diary.read",page=str(n)))["result"]
            self.assertEqual(result["data"]["text"],f"My diary entry {n}")
            self.assertEqual(result["data"]["ink"],[[2,128,320]])
            self.assertNotIn(b"My diary entry",(self.root/f"page-{n:02d}.dpapi").read_bytes())
        for value in ("0","-1","51","1.5","01","../notes"):
            self.assertEqual((await self.call("diary.read",page=value))["error"]["code"],-32602)
        self.assertEqual((await self.call("memory.search",query="diary"))["error"]["code"],-32601)
        self.assertEqual((await self.call("chat.send",text="diary"))["error"]["code"],-32601)

    async def test_chunks_and_conflict(self) -> None:
        revision = (await self.write(50,"春の日",points=1900))["result"]["revision"]
        self.assertEqual((await self.write(50,"stale edit"))["error"]["code"],-32010)
        data = (await self.call("diary.read",page="50"))["result"]["data"]
        self.assertEqual(data["text"],"春の日")
        self.assertEqual(len(data["ink"][0]),3801)
        self.assertIn("result",await self.write(50,"updated",revision))
        self.assertIn("error",await self.call("diary.write",page="2",revision="0",part="1",count="2",data="abc"))
        self.assertIsNone((await self.call("diary.read",page="2"))["result"]["data"])

    async def test_invalid_and_failed_save(self) -> None:
        self.assertEqual((await self.write(1,"password: test"))["error"]["code"],-32003)
        self.assertEqual((await self.write(1,"x"*1501))["error"]["code"],-32602)
        rev = (await self.write(1,"original"))["result"]["revision"]
        with patch("runtime.diary.os.replace",side_effect=OSError):
            self.assertEqual((await self.write(1,"new",rev))["error"]["code"],-32000)
        self.assertEqual((await self.call("diary.read",page="1"))["result"]["data"]["text"],"original")
        path = self.root/"page-01.dpapi"
        path.write_bytes(b"damaged")
        self.assertIn("error",await self.write(1,"new",rev))
        self.assertEqual(path.read_bytes(),b"damaged")
