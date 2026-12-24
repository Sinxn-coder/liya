"""Supervise the desktop and local server together."""
import asyncio
import json
import os
from pathlib import Path
import secrets
import tempfile
import sys

from runtime.__main__ import server, Runtime, Antigravity
from runtime.vault import Vault


async def launch() -> None:
    base = Path(__file__).resolve().parents[1]
    exe = base/".local/godot/Godot_v4.8-stable_win64.exe"
    token = secrets.token_urlsafe(32)
    diagnostic = "--record-chat" in sys.argv or "--profile" in sys.argv
    isolated = tempfile.TemporaryDirectory(prefix="liya-test-") if diagnostic else None
    memory = Vault(Path(isolated.name) if isolated else Path(os.environ["LOCALAPPDATA"])/"LIYA")
    try:
        async with server(Runtime(memory, Antigravity()), token) as listener:
            port = listener.sockets[0].getsockname()[1]
            env = dict(os.environ, LIYA_TOKEN=token, LIYA_PORT=str(port))
            capture = "--record-chat" in sys.argv and "--live-test" in sys.argv
            flags = ["--write-movie", str(base/".local/conversation.avi"),
                     "--fixed-fps", "24", "--resolution", "1280x720"] if capture else []
            for attempt in range(2):
                proc = await asyncio.create_subprocess_exec(str(exe), "--path", str(base/"desktop"),
                    *flags, "--", *sys.argv[1:], env=env)
                print(json.dumps({"event":"desktop_start", "pid":proc.pid, "attempt":attempt}), flush=True)
                try:
                    code = await proc.wait()
                finally:
                    if proc.returncode is None:
                        proc.terminate()
                        await proc.wait()
                if not code:
                    return
                if attempt or "--benchmark" in sys.argv:
                    raise SystemExit(code)
                await asyncio.sleep(2)
    finally:
        memory.close()
        if isolated:
            isolated.cleanup()


if __name__ == "__main__":
    try:
        asyncio.run(launch())
    except KeyboardInterrupt:
        pass

