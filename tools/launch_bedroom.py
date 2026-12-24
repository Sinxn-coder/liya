"""Supervise a diary-only local endpoint for the lifetime of the bedroom window."""
import asyncio
import os
from pathlib import Path
import secrets
import sys

from runtime.__main__ import Runtime, server


async def run(folder: Path, flags: list[str]) -> int:
    base = Path(__file__).resolve().parents[1]
    exe = base/".local/godot/Godot_v4.8-stable_win64.exe"
    token = secrets.token_urlsafe(32)
    async with server(Runtime(None, None, diary_folder=folder), token) as listener:
        port = listener.sockets[0].getsockname()[1]
        env = dict(os.environ, LIYA_DIARY_PORT=str(port), LIYA_TOKEN=token)
        proc = await asyncio.create_subprocess_exec(str(exe), "--path", str(base/"desktop"), *flags, env=env)
        return await proc.wait()


if __name__ == "__main__":
    directory = Path(os.environ["LOCALAPPDATA"])/"LIYA"/"diary"
    raise SystemExit(asyncio.run(run(directory, ["--", *sys.argv[1:]])))
