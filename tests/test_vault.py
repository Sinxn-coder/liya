import sqlite3
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from runtime.store import Memory
from runtime.vault import Vault


class Privacy(unittest.TestCase):
    def test_protected_restart_and_corruption(self) -> None:
        with tempfile.TemporaryDirectory() as root:
            folder = Path(root)
            old = Memory(folder/"memory.sqlite")
            old.change("add", {"content":"legacy note"})
            old.db.close()
            vault = Vault(folder)
            try:
                self.assertTrue(vault.find("legacy"))
                with self.assertRaises(OSError):
                    Vault(folder)
                vault.change("add", {"content":"sample private text"})
                self.assertNotIn(b"sample private text",vault.path.read_bytes())
                with patch.object(vault,"save",side_effect=OSError):
                    with self.assertRaises(sqlite3.OperationalError):
                        vault.change("add", {"content":"rollback"})
                self.assertFalse(vault.find("rollback"))
            finally:
                vault.close()
            reopened = Vault(folder)
            try:
                self.assertTrue(reopened.find("private"))
            finally:
                reopened.close()
            vault.path.write_bytes(b"damaged")
            with self.assertRaises(OSError):
                Vault(folder)
            self.assertEqual(vault.path.read_bytes(), b"damaged")
