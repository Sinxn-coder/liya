import asyncio
import json
import re
import sqlite3
from pathlib import Path

from .diary import Conflict, Diary, SensitiveText

from .provider import Gateway
from .conversation import Conversation
from .store import Memory

FIELDS = {"health": set(), "chat.send": {"text"}, "chat.cancel": set(), "memory.add": {"content"}, "memory.search": {"query"},
          "memory.edit": {"id", "content"}, "memory.delete": {"id"}, "asset.verify": set(),
          "diary.read": {"page"}, "diary.write": {"page", "revision", "part", "count", "data"}}


class Events:
    def __init__(self) -> None:
        self.listeners: set[asyncio.Queue] = set()

    def publish(self, action: str, key: str) -> None:
        for queue in self.listeners:
            if queue.full():
                queue.get_nowait()
            queue.put_nowait({"jsonrpc": "2.0", "method": "memory.changed",
                              "params": {"action": action, "id": key}})


class Runtime:
    def __init__(self, memory: Memory | None, gateway: Gateway | None, *, diary_folder: Path | None = None):
        self.diary_folder = diary_folder
        self.memory = memory
        self.gateway = gateway
        self.events = Events()
        self.lock = asyncio.Lock()

    async def rpc(self, raw: str, chat: "Conversation | None" = None,
                  diary: Diary | None = None) -> dict:
        response = {"jsonrpc": "2.0", "id": None}

        def error(code: int, message: str) -> dict:
            return {**response, "error": {"code": code, "message": message}}

        try:
            req = json.loads(raw, object_pairs_hook=unique)
        except (ValueError, RecursionError):
            return error(-32700, "Parse error")
        if (not isinstance(req, dict) or req.get("jsonrpc") != "2.0"
                or type(req.get("id")) not in (str, int)
                or len(str(req.get("id"))) > 128
                or not isinstance(req.get("method"), str)):
            return error(-32600, "Invalid request")
        response["id"] = req["id"]
        method, params = req["method"], req.get("params", {})
        if method not in FIELDS or method.startswith("diary.") != (self.diary_folder is not None):
            return error(-32601, "Unknown method")
        if not isinstance(params, dict) or params.keys() != FIELDS[method]:
            return error(-32602, "Invalid fields")
        for value in params.values():
            if (not isinstance(value, str) or not value.strip() or len(value) > 2048
                    or "\0" in value or any(0xd800 <= ord(c) <= 0xdfff for c in value)):
                return error(-32602, "Invalid text")
        if any(re.search(r"(?i)(?:password|api[_-]?key|token)\s*[:=]|bearer\s+\S+|-----BEGIN .*PRIVATE KEY", s) for s in params.values()):
            return error(-32003, "Remove sensitive information")
        if method.startswith("diary."):
            if diary is None:
                return error(-32000, "Diary unavailable")
            try:
                result = await asyncio.to_thread(diary.request, method, params)
            except Conflict:
                return error(-32010, "Page changed in another window")
            except (ValueError, RecursionError):
                return error(-32602, "Invalid page")
            except SensitiveText:
                return error(-32003, "Remove sensitive information")
            except OSError:
                return error(-32000, "Diary unavailable")
            return {**response, "result": result}
        if self.memory is None or self.gateway is None:
            return error(-32000, "Runtime unavailable")
        if method == "asset.verify":
            if not chat or not chat.verify_assets():
                return error(-32002, "Client busy")
            return {**response, "result": True}
        if method.startswith("chat."):
            if not chat:
                return error(-32001, "Chat unavailable")
            if method == "chat.cancel":
                await chat.stop()
            elif not chat.start(params["text"]):
                return error(-32002, "Already responding")
            return {**response, "result": True}
        try:
            async with self.lock:
                if method == "health":
                    self.memory.db.execute("SELECT id FROM notes LIMIT 1")
                    result = {"version": 1, "agy_found": self.gateway.available()}
                elif method == "memory.search":
                    result = self.memory.find(params["query"])
                else:
                    action = method.split(".")[1]
                    result = self.memory.change(action, params)
                    self.events.publish(action, result)
            return {**response, "result": result}
        except KeyError:
            return error(-32004, "Unknown record")
        except sqlite3.IntegrityError:
            return error(-32009, "Duplicate")
        except sqlite3.Error:
            return error(-32000, "Storage unavailable")


def unique(pairs: list[tuple]) -> dict:
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError
    return obj


