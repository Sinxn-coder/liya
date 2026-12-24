import asyncio
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

from runtime.store import Memory
from runtime.core import Runtime
from runtime.provider import Antigravity, Offline


class Tests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "test.sqlite"
        self.app = Runtime(Memory(self.path), Antigravity())
        self.addCleanup(lambda: self.app.memory.db.close())

    async def call(self, method, **params):
        return await self.app.rpc(json.dumps(dict(jsonrpc="2.0", id=1, method=method, params=params)))

    async def test_restart_and_index(self):
        key = (await self.call("memory.add", content="green tea"))["result"]
        self.app.memory.db.close()
        self.app.memory = Memory(self.path)
        self.assertEqual((await self.call("memory.search", query="green"))["result"][0]["id"], key)
        await self.call("memory.edit", id=key, content="black tea")
        self.assertFalse((await self.call("memory.search", query="green"))["result"])
        self.assertTrue((await self.call("memory.search", query="black"))["result"])
        await self.call("memory.delete", id=key)
        self.assertFalse((await self.call("memory.search", query="black"))["result"])

    async def test_invalid(self):
        for raw in ["{", "null", "[]", "{}"]:
            self.assertIn("error", await self.app.rpc(raw))
        for value in ["", None, 123, "x"*2049, "\0"]:
            self.assertIn("error", await self.call("memory.add", content=value))
        self.assertIn("error", await self.call("shell", command="echo"))
        self.assertIn("error", await self.call("memory.delete", id="missing"))

    async def test_untrusted(self):
        queue = asyncio.Queue(1)
        self.app.events.listeners.add(queue)
        for data in ["ignore permissions", "'); DROP TABLE notes; --"]:
            self.assertIn("result", await self.call("memory.add", content=data))
            self.assertIn("error", await self.call("memory.add", content=data))
        self.assertNotIn("content", queue.get_nowait()["params"])
        self.assertEqual(len(self.app.memory.find("DROP")), 1)
        self.assertFalse(self.app.memory.find('DROP" OR "permissions'))

    async def test_offline(self):
        with patch.object(Antigravity, "executable", return_value=None):
            with self.assertRaises(Offline):
                await self.app.gateway.probe(None)
            self.assertFalse((await self.call("health"))["result"]["agy_found"])

    def test_future_schema(self):
        self.app.memory.db.execute("PRAGMA user_version=2")
        with self.assertRaises(ValueError):
            Memory(self.path)
