import asyncio
import json
import os
import secrets
from http import HTTPStatus
from pathlib import Path

from websockets.asyncio.server import ServerConnection, serve
from websockets.exceptions import ConnectionClosed
from websockets.http11 import Request, Response

from .core import Runtime
from .diary import Diary
from .provider import Antigravity
from .store import Memory
from .vault import Vault
from .conversation import Conversation


def server(runtime: Runtime, token: str) -> serve:
    if not token.isascii() or not token.replace("-", "").replace("_", "").isalnum() or len(token) != 43:
        raise ValueError("Use a fresh 256-bit secret")

    def check(ws: ServerConnection, request: Request) -> Response | None:
        values = request.headers.get_all("Authorization")
        if (request.path != "/v1" or "Origin" in request.headers or len(values) != 1
                or not values[0].isascii()
                or not secrets.compare_digest(values[0], "Bearer " + token)):
            return ws.respond(HTTPStatus.UNAUTHORIZED, "Unauthorized")
        if len(runtime.events.listeners) >= 8:
            return ws.respond(HTTPStatus.SERVICE_UNAVAILABLE, "Busy")
        return None

    async def handle(ws: ServerConnection) -> None:
        async def send(message: dict) -> None:
            await ws.send(json.dumps(message))

        chat = Conversation(runtime.gateway, send) if runtime.gateway is not None else None
        diary = Diary(runtime.diary_folder) if runtime.diary_folder is not None else None
        queue = asyncio.Queue(maxsize=32)
        runtime.events.listeners.add(queue)

        async def write() -> None:
            while True:
                await ws.send(json.dumps(await queue.get()))

        writer = asyncio.create_task(write())
        try:
            async for message in ws:
                if not isinstance(message, str):
                    await ws.close(1003)
                    break
                await send(await runtime.rpc(message, chat, diary))
        except ConnectionClosed:
            pass
        finally:
            runtime.events.listeners.discard(queue)
            if chat is not None:
                await chat.stop()
            writer.cancel()
            await asyncio.gather(writer, return_exceptions=True)

    return serve(handle, "127.0.0.1", 0, process_request=check, compression=None,
                 max_size=16384, max_queue=8, open_timeout=5, close_timeout=2)


async def main() -> None:
    token = os.environ.pop("LIYA_TOKEN")
    memory = Vault(Path(os.environ["LOCALAPPDATA"]) / "LIYA")
    try:
        async with server(Runtime(memory, Antigravity()), token) as listener:
            print(listener.sockets[0].getsockname()[1], flush=True)
            await asyncio.Future()
    finally:
        memory.close()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass

