# Local protocol v1
Connect to ws://127.0.0.1:<port>/v1 with Authorization bearer header, no Origin.
The launcher supplies LIYA_TOKEN (32 random bytes encoded as URL-safe base64)
and reads the ephemeral port from stdout. No persistent key or browser client.
Send one JSON-RPC 2.0 text request per frame under 16 KiB. Use integer or string IDs.
No batches. Params are named, nonblank strings of at most 2048 characters.

| Method | Params | Result |
|---|---|---|
| health | none | version and agy_found (known Windows CLI locations only, no login check) |
| chat.send | text | true on acceptance, one active request per connection |
| chat.cancel | none | true after stopping any current turn |
| memory.add | content | UUID hex |
| memory.edit | id, content | id |
| memory.delete | id | id |
| memory.search | query | up to 20 FTS phrase matches |

memory.changed notifications contain action and id. Match replies by ID.
Slow consumers can lose old events after 32 entries. Refresh search on reconnect.
Errors include -32009 duplicate, -32004 missing note, -32003 sensitive pattern,
-32002 busy, -32001 unavailable chat and -32000 storage failure. Duplicate keys
are rejected. IDs are limited to 128 characters. Use secrets.token_urlsafe(32).
chat.event notifications are private to the initiating connection. Params include
state and text (incremental fragment, empty for status updates). Disconnect cancels
the turn and forgets the rolling context. A send acknowledgement does not confirm
provider success. Only incoming frames are limited to 16 KiB. Search replies can
exceed this bound.

Authenticated asset.verify accepts {} and returns true when scheduled.
Chat and verification share one active task per connection. Busy returns -32002.
asset.event carries params {id, state, detail}. The server assigns a UUID hex
string and emits checking with each filename, then verified, mismatch, failed
or cancelled. chat.cancel also stops verification. A read already running on
a worker may finish. Clients cannot supply paths, hashes or commands.

## Bedroom diary

The bedroom launcher starts a dedicated instance of the authenticated v1 endpoint on LIYA_DIARY_PORT. It accepts only the methods below. The companion endpoint rejects both. Each socket can assemble one pending upload. There are no diary notifications or provider calls.

| Method | String parameters | Result |
|---|---|---|
| diary.read | page | revision and data, with "0" and null for a blank page |
| diary.write | page, revision, part, count, data | next part number for intermediate chunks or a new revision after the final atomic save |

Page is a canonical decimal string from 1 through 50. Revision is the last returned UUID hex or "0". Encode UTF-8 JSON in base64 and split into at most 128 ordered chunks of up to 2048 characters each. Part numbering starts at zero. Starting a new upload replaces an unfinished one. Disconnect discards unfinished parts. Only a complete, validated upload with a matching revision can change a stored page.

Data contains text (up to 1500 characters), date (empty or YYYY-MM-DD), color (0–3), and ink, an array of at most 1024 strokes totaling at most 16384 points. A stroke is a color index followed by integer x,y pairs in half-pixels. A stale revision returns -32010. Invalid data returns -32602, sensitive text -32003, and storage errors -32000.
