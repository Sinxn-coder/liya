import asyncio
import json
import logging
from pathlib import Path

from .verify import verify

from .provider import Emit, Gateway, Offline


class Conversation:
    """Per-client, volatile context. Never retry an uncertain turn automatically."""
    def __init__(self, gateway: Gateway, send: Emit) -> None:
        self.gateway = gateway
        self.send = send
        self.active: asyncio.Task | None = None
        self.history = ""

    def verify_assets(self) -> bool:
        if self.active and not self.active.done():
            return False
        self.active = asyncio.create_task(verify(self.send, Path(__file__).resolve().parents[1]/"desktop"))
        return True

    def start(self, prompt: str) -> bool:
        if self.active and not self.active.done():
            return False
        self.active = asyncio.create_task(self.turn(prompt))
        return True

    async def stop(self) -> None:
        if self.active and not self.active.done():
            self.active.cancel()
            await asyncio.gather(self.active, return_exceptions=True)

    async def turn(self, prompt: str) -> None:
        output = ""

        async def event(state: str, text: str = "") -> None:
            await asyncio.wait_for(self.send({"jsonrpc": "2.0", "method": "chat.event",
                                              "params": {"state": state, "text": text}}), 5)

        async def stream(data: dict) -> None:
            nonlocal output
            if "permission" in data:
                await event("Permission denied")
            if "text" in data:
                part = data["text"]
                if not isinstance(part, str) or len(output)+len(part)>16384:
                    raise Offline("Invalid or oversized response")
                output += part
                for i in range(0, len(part), 1000):
                    await event("Streaming", part[i:i+1000])

        try:
            await event("Connecting")
            context = ("You are Liya, a playful, caring fictional adult companion. "
                       "Conversation only. Do not use any tools, access files or take actions. "
                       "Respond naturally and concisely. Recent dialogue follows.\n")
            await self.gateway.chat(context+self.history+"User: "+prompt, stream)
            self.history = (self.history+"User: "+prompt+"\nLiya: "+output+"\n")[-4096:]
            await event("Antigravity · reply received")
        except asyncio.CancelledError:
            await event("Cancelled")
            raise
        except Exception as exc:
            logging.warning(json.dumps({"event":"provider_error","type":type(exc).__name__}))
            try:
                await event("AI unavailable", str(exc) if isinstance(exc, Offline) else "Connection interrupted")
            except Exception:
                return
