import asyncio
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import AsyncMock, patch

from runtime.conversation import Conversation
from runtime.core import Runtime
from runtime.provider import Antigravity, Offline
from runtime.store import Memory


class Transport:
    def __init__(self, messages: list[dict]) -> None:
        self.stdin = self
        self.stdout = asyncio.StreamReader()
        self.sent: list[dict] = []
        self.returncode = 0
        for msg in messages:
            self.stdout.feed_data(json.dumps({"jsonrpc": "2.0", **msg}).encode()+b"\n")
        self.stdout.feed_eof()

    def write(self, data: bytes) -> None:
        self.sent.append(json.loads(data))

    def close(self) -> None:
        pass

    async def drain(self) -> None:
        pass


class Safeguards(unittest.IsolatedAsyncioTestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name)/"test.sqlite"
        self.provider = Antigravity()
        self.memory = Memory(self.path)
        self.addCleanup(self.memory.db.close)
        self.app = Runtime(self.memory, self.provider)

    def test_unknown_database(self) -> None:
        self.memory.db.execute("PRAGMA user_version=0")
        with self.assertRaises(ValueError):
            Memory(self.path)
        self.assertEqual(self.memory.db.execute("PRAGMA user_version").fetchone()[0],0)

    async def test_duplicate_and_sensitive(self) -> None:
        self.assertIn("error",await self.app.rpc('{"jsonrpc":"2.0","id":1,"id":2,"method":"health"}'))
        for value in ("password=example", "Bearer example", "API_KEY:example"):
            reply = await self.app.rpc(json.dumps({"id":1,"jsonrpc":"2.0","method":"memory.add",
                                                   "params":{"content":value}}))
            self.assertEqual(reply["error"]["code"],-32003)
        self.assertEqual(self.memory.find("example"),[])

    async def test_busy_cancel_restart(self) -> None:
        waiting = asyncio.Event()

        async def blocked(*args: object) -> None:
            await waiting.wait()

        sink = AsyncMock()
        chat = Conversation(self.provider, sink)
        with patch.object(self.provider, "chat", side_effect=blocked):
            self.assertTrue(chat.start("hello"))
            await asyncio.sleep(0.01)
            self.assertFalse(chat.start("again"))
            await chat.stop()
            self.assertTrue(chat.active.cancelled())
            self.assertFalse(chat.history)
            self.assertTrue(chat.start("retry"))
            await chat.stop()

    async def simulate(self, process: Transport, sink: AsyncMock) -> None:
        with patch.object(self.provider, "executable", return_value="test.exe"), patch(
                "asyncio.create_subprocess_exec", return_value=process):
            await self.provider.probe(sink)

    async def test_cooldown(self) -> None:
        proc = Transport([{"id":1,"error":{"code":429,"message":"quota"}}])
        with self.assertRaisesRegex(Offline,"Rate limited"):
            await self.simulate(proc, AsyncMock())
        with self.assertRaisesRegex(Offline,"Rate limited"):
            await self.provider.probe(AsyncMock())

    async def test_permission_denied_and_wrong_session_ignored(self) -> None:
        proc = Transport([{"id":1,"result":{"protocolVersion":1}},
                          {"id":2,"result":{"sessionId":"correct"}},
                          {"id":7,"method":"session/request_permission","params":{}},
                          {"method":"session/update","params":{"sessionId":"other",
                            "update":{"sessionUpdate":"agent_message_chunk",
                                      "content":{"type":"text","text":"wrong"}}}},
                          {"id":3,"result":{"stopReason":"end_turn"}}])
        sink = AsyncMock()
        with self.assertRaisesRegex(Offline,"Incomplete"):
            await self.simulate(proc, sink)
        self.assertEqual(proc.sent[-1]["result"]["outcome"]["outcome"],"cancelled")
        self.assertNotIn("wrong",str(sink.await_args_list))

    async def test_protocol_and_eof(self) -> None:
        for messages in [[],[{"id":1,"result":{"protocolVersion":55}}]]:
            with self.assertRaises(Offline):
                await self.simulate(Transport(messages),AsyncMock())
