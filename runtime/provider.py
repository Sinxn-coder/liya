"""One isolated ACP transport per turn. Authentication stays in the CLI."""
import asyncio
import json
import os
import time
import tempfile
from collections.abc import Awaitable, Callable
from pathlib import Path
from typing import Protocol

Emit = Callable[[dict], Awaitable[None]]


class Gateway(Protocol):
    def available(self) -> bool: ...
    async def probe(self, emit: Emit) -> dict: ...
    async def chat(self, text: str, emit: Emit, model: str = "") -> dict: ...


class Offline(Exception):
    pass


class Antigravity:
    retry_at = 0.0

    def executable(self) -> str | None:
        for root in (Path.home()/".gemini", Path(os.environ.get("LOCALAPPDATA", ""))/"agy"):
            path = root/"bin"/"agy.exe"
            if path.is_absolute() and path.is_file():
                return str(path)
        return None

    def available(self) -> bool:
        return bool(self.executable())

    async def probe(self, emit: Emit) -> dict:
        return await self.chat("Without tools, reply only with LIYA_OK.", emit)

    async def chat(self, text: str, emit: Emit, model: str = "", *,
                   resume: str = "", fixture: bool = False) -> dict:
        if time.monotonic() < self.retry_at:
            raise Offline("Rate limited. Retry later.")
        exe = self.executable()
        if not exe:
            raise Offline("agy.exe missing")
        with tempfile.TemporaryDirectory() as folder:
            if fixture:
                (Path(folder)/"sample.txt").write_text("Maple 731", encoding="ascii")
                text = ("Use only the file reading tool to read sample.txt in this folder "
                        "and reply with its contents. No other actions.")
            proc = await asyncio.create_subprocess_exec(
                exe, "acp", "--sandbox", "--include-default-customizations=false",
                "--disable-telemetry", cwd=folder, limit=1048576,
                stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.DEVNULL)
            assert proc.stdin and proc.stdout
            reader, writer = proc.stdout, proc.stdin
            session = ""
            chunks = 0

            async def send(**fields: object) -> None:
                writer.write((json.dumps({"jsonrpc": "2.0", **fields}) + "\n").encode())
                await writer.drain()

            async def call(seq: int, method: str, **params: object) -> dict:
                nonlocal chunks
                await send(id=seq, method=method, params=params)
                if method == "session/prompt":
                    await emit({"submitted": True})
                while line := await reader.readline():
                    msg = json.loads(line)
                    if not isinstance(msg, dict) or msg.get("jsonrpc") != "2.0":
                        raise Offline("Malformed ACP event")
                    if "method" in msg and "id" in msg:
                        if msg["method"] == "session/request_permission":
                            await send(id=msg["id"], result={"outcome": {"outcome": "cancelled"}})
                            await emit({"permission": "denied"})
                        else:
                            await send(id=msg["id"], error={"code": -32601, "message": "Disabled"})
                    elif msg.get("method") == "session/update":
                        data = msg["params"]
                        update = data["update"]
                        kind = update["sessionUpdate"]
                        if data.get("sessionId") != session:
                            continue
                        if kind in ("tool_call", "tool_call_update"):
                            await emit({"tool": update.get("kind"), "status": update.get("status")})
                            if not fixture:
                                raise Offline("Unexpected tool activity")
                            continue
                        if session and data["sessionId"] == session and kind == "agent_message_chunk":
                            block = update["content"]
                            if block["type"] == "text" and isinstance(block.get("text"), str) and block["text"]:
                                chunks += 1
                                await emit({"text": block["text"]})
                    elif msg.get("id") == seq:
                        if "error" in msg:
                            code = msg["error"].get("code")
                            reason = str(msg["error"]).lower()
                            if code == -32000 or "authentication required" in reason:
                                raise Offline("Sign in with agy acp --login")
                            if any(s in reason for s in ("429", "quota", "rate limit", "resource_exhausted")):
                                self.retry_at = time.monotonic()+60
                                raise Offline("Rate limited. Retry later.")
                            raise Offline(f"ACP {method} failed ({code if type(code) is int else 'unknown'})")
                        return msg["result"]
                raise Offline("ACP closed")

            try:
                async with asyncio.timeout(90):
                    hello = await call(1, "initialize", protocolVersion=1, clientCapabilities={})
                    if hello["protocolVersion"] != 1:
                        raise Offline("ACP version mismatch")
                    await emit({"capabilities": hello.get("agentCapabilities", {})})
                    if resume and hello.get("agentCapabilities", {}).get("loadSession"):
                        info = await call(2, "session/load", cwd=folder, mcpServers=[], sessionId=resume)
                        session = resume
                    else:
                        if resume:
                            raise Offline("Session loading unavailable")
                        info = await call(2, "session/new", cwd=folder, mcpServers=[])
                        session = info["sessionId"]
                    if not isinstance(session, str) or not session:
                        raise Offline("Invalid session")
                    await emit({"models": info.get("models"), "config": info.get("configOptions")})
                    if model:
                        choices = (info.get("models") or {}).get("availableModels", [])
                        if model not in [choice["modelId"] for choice in choices]:
                            raise Offline("Model unavailable")
                        await call(4, "session/set_model", sessionId=session, modelId=model)
                    result = await call(3, "session/prompt", sessionId=session, prompt=[
                        {"type": "text", "text": text}])
                    if not chunks or result["stopReason"] != "end_turn":
                        raise Offline("Incomplete provider response")
                    return {"chunks": chunks, "session": session}
            except (asyncio.CancelledError, TimeoutError):
                if session and proc.returncode is None:
                    try:
                        await asyncio.wait_for(send(method="session/cancel",
                                                    params={"sessionId": session}), 1)
                        async with asyncio.timeout(2):
                            while line := await reader.readline():
                                response = json.loads(line)
                                if response.get("id") == 3:
                                    await emit({"cancel_ack": response.get("result", {}).get("stopReason")})
                                    break
                    except (OSError, TimeoutError):
                        pass
                raise
            finally:
                writer.close()
                if proc.returncode is None:
                    try:
                        await asyncio.wait_for(proc.wait(), 2)
                    except TimeoutError:
                        proc.kill()
                        await proc.wait()
