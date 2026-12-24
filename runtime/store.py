import sqlite3
from pathlib import Path
from uuid import uuid4


class Memory:
    def __init__(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.db = sqlite3.connect(path, timeout=1)
        self.db.row_factory = sqlite3.Row
        try:
            version = self.db.execute("PRAGMA user_version").fetchone()[0]
            if version > 1:
                raise ValueError("Unsupported database version")
            if self.db.execute("PRAGMA quick_check").fetchone()[0] != "ok":
                raise sqlite3.DatabaseError("Database check failed")
            if version == 0 and self.db.execute("SELECT 1 FROM sqlite_master LIMIT 1").fetchone():
                raise ValueError("Refusing to initialize a nonempty database")
            self.db.execute("PRAGMA secure_delete=ON")
            if not version:
                self.db.executescript("""
                    BEGIN IMMEDIATE;
                    CREATE TABLE notes(
                        id TEXT PRIMARY KEY, content TEXT NOT NULL UNIQUE,
                        created TEXT DEFAULT CURRENT_TIMESTAMP,
                        updated TEXT DEFAULT CURRENT_TIMESTAMP,
                        source TEXT DEFAULT 'user', category TEXT DEFAULT 'semantic',
                        privacy TEXT DEFAULT 'local', importance REAL DEFAULT 0.5,
                        confidence REAL DEFAULT 1
                    );
                    CREATE VIRTUAL TABLE search USING fts5(content);
                    CREATE TRIGGER added AFTER INSERT ON notes BEGIN
                        INSERT INTO search(rowid,content) VALUES(new.rowid,new.content);
                    END;
                    CREATE TRIGGER removed AFTER DELETE ON notes BEGIN
                        DELETE FROM search WHERE rowid=old.rowid;
                    END;
                    CREATE TRIGGER edited AFTER UPDATE ON notes BEGIN
                        UPDATE search SET content=new.content WHERE rowid=new.rowid;
                    END;
                    PRAGMA user_version=1;
                    COMMIT;
                """)
            self.db.execute("SELECT notes.id, search.content FROM notes JOIN search ON notes.rowid=search.rowid LIMIT 0")
        except Exception:
            self.db.close()
            raise

    def change(self, action: str, params: dict) -> str:
        with self.db as db:
            if action == "add":
                key = uuid4().hex
                db.execute("INSERT INTO notes(id,content) VALUES(?,?)", (key, params["content"]))
                return key
            key = params["id"]
            if action == "edit":
                cursor = db.execute("UPDATE notes SET content=?,updated=CURRENT_TIMESTAMP WHERE id=?",
                                    (params["content"], key))
            elif action == "delete":
                cursor = db.execute("DELETE FROM notes WHERE id=?", (key,))
            else:
                raise ValueError
            if not cursor.rowcount:
                raise KeyError
            return key

    def find(self, query: str) -> list[dict]:
        phrase = '"' + query.replace('"', '""') + '"'
        return [dict(row) for row in self.db.execute("""
            SELECT notes.* FROM search JOIN notes ON notes.rowid=search.rowid
            WHERE search MATCH ? ORDER BY rank LIMIT 20
        """, (phrase,))]
