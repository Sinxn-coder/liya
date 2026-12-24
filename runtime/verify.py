"""Fixed, read-only asset verification. Neither paths nor digests come from prompts."""
import asyncio
from hashlib import sha256
from pathlib import Path
from uuid import uuid4

from .provider import Emit

FILES = {
    "liya.glb": "b575f34ecdda7e390b72e0c419380389cbecb0d64b17fbaa108a2dbeb54f2120",
    "salon.glb": "2d55b140c71901d441a688016b73bef5b51fce62f1d6042a662a47c0a2451ea4",
    "poses.json": "ef301bcd748511d13f335a1115c49ee40db3e5c0b66473129b7bd51851d9b438",
}


def matches(folder: Path, name: str) -> bool:
    path = (folder/name).resolve()
    if path.parent != folder or path.stat().st_size > 32_000_000:
        return False
    return sha256(path.read_bytes()).hexdigest() == FILES[name]


async def verify(send: Emit, folder: Path) -> None:
    key = uuid4().hex

    async def notify(state: str, detail: str) -> None:
        await send({"jsonrpc":"2.0","method":"asset.event",
                    "params":{"id":key,"state":state,"detail":detail}})

    try:
        async with asyncio.timeout(20):
            for name in FILES:
                await notify("checking",name)
                if not await asyncio.to_thread(matches,folder,name):
                    await notify("mismatch",name)
                    return
            await notify("verified","3 assets")
    except asyncio.CancelledError:
        await notify("cancelled","")
        raise
    except (TimeoutError,OSError):
        await notify("failed","Asset verification unavailable")
