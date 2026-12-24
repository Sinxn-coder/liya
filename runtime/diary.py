"""One bounded upload per authenticated diary connection, one protected file per page."""
from __future__ import annotations

import base64
import json
import msvcrt
import os
from pathlib import Path
import re
import tempfile
from uuid import uuid4

from .vault import protect


class SensitiveText(Exception):
    """The entry looks like a pasted secret."""


class Conflict(Exception):
    """A newer version is already on disk."""


def validate(data: dict) -> None:
    if not isinstance(data, dict) or set(data) != {"text", "ink", "color", "date"}:
        raise ValueError
    text, ink, color, date = data["text"], data["ink"], data["color"], data["date"]
    if not isinstance(text, str) or len(text) > 1500 or "\0" in text:
        raise ValueError
    text.encode("utf-8")
    if re.search(r"(?i)(?:password|api[_-]?key|token)\s*[:=]|bearer\s+\S+|-----BEGIN .*PRIVATE KEY", text):
        raise SensitiveText
    if type(color) is not int or color not in range(4) or not isinstance(date, str):
        raise ValueError
    if date and not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", date):
        raise ValueError
    if not isinstance(ink, list) or len(ink) > 1024:
        raise ValueError
    points = 0
    for line in ink:
        if (not isinstance(line, list) or not 3 <= len(line) <= 32769 or len(line) % 2 != 1
                or type(line[0]) is not int or line[0] not in range(4)):
            raise ValueError
        points += len(line)//2
        if points > 16384 or any(type(p) is not int or not 0 <= p <= 1080 for p in line[1:]):
            raise ValueError


class Diary:
    def __init__(self, folder: Path) -> None:
        self.folder = folder
        self.parts: list[str] = []
        self.key: tuple[str, str, int] | None = None

    def read(self, path: Path) -> dict:
        try:
            raw = path.read_bytes()
        except FileNotFoundError:
            return {"revision": "0", "data": None}
        try:
            record = json.loads(protect(raw, decrypt=True))
            if (not isinstance(record, dict) or record["schema"] != 1 or record["page"] != path.stem
                    or not re.fullmatch("[0-9a-f]{32}", record["revision"])):
                raise ValueError
            validate(record["data"])
            return {"revision": record["revision"], "data": record["data"]}
        except (KeyError, ValueError, TypeError, RecursionError, SensitiveText) as exc:
            raise OSError("Unreadable diary page") from exc

    def save(self, path: Path, revision: str, data: dict) -> str:
        self.folder.mkdir(parents=True, exist_ok=True)
        with (self.folder/"writer.lock").open("a+b") as lock:
            lock.seek(0)
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            if self.read(path)["revision"] != revision:
                raise Conflict
            current = uuid4().hex
            record = {"schema": 1, "page": path.stem, "revision": current, "data": data}
            payload = protect(json.dumps(record, ensure_ascii=False).encode("utf-8"))
            tmp = tempfile.NamedTemporaryFile(dir=self.folder, delete=False)
            try:
                with tmp:
                    tmp.write(payload)
                    tmp.flush()
                    os.fsync(tmp.fileno())
                os.replace(tmp.name, path)
            finally:
                Path(tmp.name).unlink(missing_ok=True)
        return current

    def request(self, method: str, params: dict[str, str]) -> dict:
        page = params["page"]
        if not re.fullmatch(r"(?:[1-9]|[1-4][0-9]|50)", page):
            raise ValueError
        path = self.folder/f"page-{int(page):02d}.dpapi"
        if method == "diary.read":
            return self.read(path)
        revision = params["revision"]
        index, count = int(params["part"]), int(params["count"])
        if not 0 <= index < count <= 128 or not re.fullmatch("0|[a-f0-9]{32}", revision):
            raise ValueError
        key = (page, revision, count)
        if index == 0:
            self.parts.clear()
            self.key = key
        if self.key != key or len(self.parts) != index:
            raise ValueError
        self.parts.append(params["data"])
        if len(self.parts) < count:
            return {"next": index+1}
        encoded = "".join(self.parts)
        self.parts.clear()
        self.key = None
        data = json.loads(base64.b64decode(encoded, validate=True))
        validate(data)
        return {"revision": self.save(path, revision, data)}
