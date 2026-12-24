"""Single-writer Windows user-scoped DPAPI snapshots for small personal note stores."""
import ctypes as ct
import msvcrt
import os
from pathlib import Path
import sqlite3
import tempfile
from typing import BinaryIO

from .store import Memory


class Blob(ct.Structure):
    _fields_ = [("length", ct.c_uint32), ("data", ct.c_void_p)]


def protect(data: bytes, *, decrypt: bool = False) -> bytes:
    buf = ct.create_string_buffer(data)
    src = Blob(len(data), ct.addressof(buf))
    target = Blob()
    api = ct.windll.crypt32
    transform = api.CryptUnprotectData if decrypt else api.CryptProtectData
    if not transform(ct.byref(src), None, None, None, None, 1, ct.byref(target)):
        raise ct.WinError()
    try:
        return ct.string_at(target.data, target.length)
    finally:
        ct.memset(target.data, 0, target.length)
        ct.windll.kernel32.LocalFree(ct.c_void_p(target.data))


class Vault(Memory):
    lock: BinaryIO

    def __init__(self, folder: Path) -> None:
        folder.mkdir(parents=True, exist_ok=True)
        self.path = folder/"notes.dpapi"
        self.lock = (folder/"notes.lock").open("a+b")
        try:
            self.lock.seek(0)
            msvcrt.locking(self.lock.fileno(), msvcrt.LK_NBLCK, 1)
            super().__init__(Path(":memory:"))
            self.db.execute("PRAGMA temp_store=MEMORY")
            if self.path.exists():
                self.db.deserialize(protect(self.path.read_bytes(), decrypt=True))
            elif (folder/"memory.sqlite").exists():
                old = sqlite3.connect((folder/"memory.sqlite").resolve().as_uri()+"?mode=ro", uri=True)
                try:
                    old.backup(self.db)
                finally:
                    old.close()
            if self.db.execute("PRAGMA user_version").fetchone()[0] != 1:
                raise ValueError("Unknown note format")
            if self.db.execute("PRAGMA quick_check").fetchone()[0] != "ok":
                raise ValueError("Corrupt note store")
            self.db.execute("SELECT notes.id,search.content FROM notes JOIN search LIMIT 0")
            if not self.path.exists():
                self.save()
        except BaseException:
            if hasattr(self, "db"):
                self.db.close()
            self.lock.close()
            raise

    def save(self) -> None:
        data = protect(self.db.serialize())
        with tempfile.NamedTemporaryFile(dir=self.path.parent, delete=False) as file:
            tmp = Path(file.name)
            file.write(data)
            file.flush()
            os.fsync(file.fileno())
        try:
            os.replace(tmp, self.path)
        finally:
            tmp.unlink(missing_ok=True)

    def change(self, action: str, params: dict) -> str:
        before = self.db.serialize()
        key = super().change(action, params)
        try:
            self.save()
        except (OSError, sqlite3.Error) as exc:
            self.db.deserialize(before)
            raise sqlite3.OperationalError("Snapshot failed") from exc
        return key

    def close(self) -> None:
        self.db.close()
        self.lock.close()
