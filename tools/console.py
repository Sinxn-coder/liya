"""Development client with a private runtime. Only explicit notes persist."""
import asyncio
import json
import os
from pathlib import Path
import secrets

from websockets.asyncio.client import connect

from runtime.__main__ import server
from runtime.core import Runtime
from runtime.provider import Antigravity
from runtime.vault import Vault


async def main() -> None:
    token = secrets.token_urlsafe(32)
    memory = Vault(Path(os.environ["LOCALAPPDATA"]) / "LIYA")
    try:
        async with server(Runtime(memory, Antigravity()), token) as listener:
            port = listener.sockets[0].getsockname()[1]
            headers = {"Authorization": "Bearer " + token}
            async with connect(f"ws://127.0.0.1:{port}/v1", proxy=None, additional_headers=headers) as ws:
                print("Local notes only. Avoid secrets. Enter health, add TEXT, search TEXT,"
                      " edit ID TEXT, delete ID or quit.")
                seq = 0
                while True:
                    try:
                        line = await asyncio.to_thread(input, "> ")
                    except EOFError:
                        break
                    command, _, value = line.strip().partition(" ")
                    if command == "quit":
                        break
                    key, _, content = value.partition(" ")
                    params = {"health": {}, "add": {"content": value}, "search": {"query": value},
                              "edit": {"id": key, "content": content}, "delete": {"id": value}}
                    if command not in params:
                        print("Unknown command")
                        continue
                    seq += 1
                    method = "health" if command == "health" else "memory." + command
                    await ws.send(json.dumps(dict(jsonrpc="2.0", method=method,
                                                  params=params[command], id=seq)))
                    while True:
                        reply = json.loads(await asyncio.wait_for(ws.recv(), 5))
                        if reply.get("id") == seq:
                            print(json.dumps(reply, ensure_ascii=False))
                            break
    finally:
        memory.close()


if __name__ == "__main__":
    asyncio.run(main())

