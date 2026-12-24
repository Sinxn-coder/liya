---
name: liya-loopback-protocol
description: >-
  Use this skill when modifying or extending the local JSON-RPC 2.0 WebSocket
  protocol in shared/protocol.md, the Python runtime in runtime/, or clients
  and tests in tools/ and tests/.
---

# LIYA Local Loopback Protocol & Runtime Workflow

Follow this procedure when adding or changing RPC methods, notifications, storage schemas, or WebSocket transport behavior.

## Protocol Contract (`shared/protocol.md`)

- **Endpoint:** `ws://127.0.0.1:<port>/v1` (loopback only, ephemeral port printed to stdout).
- **Auth:** `Authorization: Bearer <LIYA_TOKEN>` header (32 random bytes, URL-safe base64 supplied by launcher). Reject any request with an `Origin` header.
- **Framing:** JSON-RPC 2.0 text frames under **16 KiB**; integer or string IDs; **no batch requests**.
- **Params:** Named, nonblank strings of at most **2048 characters**.
- **Current v1 Methods:**
  - `health` (no params) -> version and `agy_found` (PATH discovery only)
  - `memory.add` (`content`) -> UUID hex
  - `memory.edit` (`id`, `content`) -> `id`
  - `memory.delete` (`id`) -> `id`
  - `memory.search` (`query`) -> up to 20 FTS5 phrase matches
- **Notifications & Errors:**
  - `memory.changed` (`action`, `id`) — bounded queue (32 entries); clients must refresh search on reconnect.
  - Standard error codes: `-32009` duplicate, `-32004` missing note, `-32000` storage failure.

## Implementation Rules

- **Use typed Python** (`AGENTS.md`): annotate all functions, methods, and dataclasses/contracts.
- **Preserve offline behavior** (`AGENTS.md`): never require provider connectivity on startup or for local memory/world operations.
- **Security & Git hygiene** (`AGENTS.md`): keep credentials, `LIYA_TOKEN`, and personal SQLite databases (`.local/LIYA/memory.sqlite`) out of Git.
- Update `shared/protocol.md` and `docs/engineering.md` whenever changing wire methods, error codes, or SQLite `user_version` schemas.

## Verification

Run the unit test suite in PowerShell from the repository root using the SHA-256 verified wheel (no network or pip install required):

```powershell
$wheel = (Resolve-Path .local/ws.whl).Path
if ((Get-FileHash $wheel).Hash -ne ((Get-Content requirements.txt) -split 'sha256:')[1]) { throw "Invalid archive" }
$env:PYTHONPATH = $wheel
python -m unittest discover -s tests -v
```

Report results only after observing all tests pass.
