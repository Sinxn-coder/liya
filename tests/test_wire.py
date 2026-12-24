import json
import secrets
import tempfile
import unittest
from pathlib import Path

from websockets.asyncio.client import connect
from websockets.exceptions import InvalidStatus

from runtime.__main__ import server, Runtime, Memory, Antigravity


class Wire(unittest.IsolatedAsyncioTestCase):
    async def test_loopback(self):
        token = secrets.token_urlsafe(32)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        memory = Memory(Path(tmp.name)/"memory.sqlite")
        self.addCleanup(memory.db.close)
        async with server(Runtime(memory, Antigravity()), token) as listener:
            url = f"ws://127.0.0.1:{listener.sockets[0].getsockname()[1]}/v1"
            headers = {"Authorization": "Bearer " + token}
            for options in [{}, {"origin": "https://example.org", "additional_headers": headers}]:
                with self.assertRaises(InvalidStatus) as caught:
                    async with connect(url, proxy=None, **options):
                        self.fail()
                self.assertEqual(caught.exception.response.status_code, 401)
            async with connect(url, proxy=None, additional_headers=headers) as ws:
                await ws.send(json.dumps(dict(jsonrpc="2.0", method="memory.add", id=1,
                                              params={"content": "tea"})))
                messages = [json.loads(await ws.recv()) for _ in range(2)]
                reply = next(m for m in messages if "result" in m)
                event = next(m for m in messages if "method" in m)
                self.assertEqual(reply["result"], event["params"]["id"])
