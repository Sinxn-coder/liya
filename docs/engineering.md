# Discovery and implementation record • 2026-12-16

## Phase 0

See [current scene implementation](overhaul/README.md) for the latest results.
The discovery notes below describe earlier builds.

Empty workspace initialized with git init. Get-CimInstance and Get-PSDrive reported
Windows 11 Home Single Language, i5-12450HX, Intel UHD and RTX 3050 Laptop 6 GB,
15.7 GiB visible RAM with 3.4 GiB free and 183.6 GiB free on C.
Get-Command, py -0p and version checks found Python 3.15.2 with FTS5, Git 2.56.1
and Node 26.13.1. Godot absent from PATH. Avoid resident model loads given free RAM.
Rendering budgets require actual Godot measurements.

### ADR 1 • Provider
[Google FAQ](https://antigravity.google/docs/faq/) permits wrapping the unmodified
harness. [CLI guide](https://antigravity.google/docs/cli/acp/) describes interactive
login and cached credentials. [MausBot](https://docs.openmausbot.com/docs/providers/antigravity)
uses the official runtime. Keep authentication there. No private APIs or token access.
Local Programs contains Antigravity and Antigravity IDE. Neither search of their
installation trees nor PATH yielded agy.exe. python -m tools.probe exited with
agy.exe missing. Desktop login does not establish CLI connectivity.

After approved official CLI installation verify the executable path and signature,
run agy acp --help and follow Google's agy acp --login flow for personal accounts.
Review CLI permissions, hooks and extensions first. Run python -m tools.probe.
It sends one fixed nonpersonal prompt, may consume quota and prints model metadata
and streamed content. Check actual text against LIYA_OK. Probe completion only
checks nonempty output and end_turn. Ctrl+C during generation requests cancellation.
Verify server termination and quota independently. No live authentication, model list,
session, streaming, cancellation, tool events or permission round trip verified.
The probe declines requested permissions. CLI-internal permissions, hooks and Windows
sandbox support are unverified, so conversational input is deliberately disconnected.
No automatic fallback, retries, session restore, selection or quota reporting yet.

## Phase 1
### ADR 2 • Local boundary
Godot will present the world. Python owns state. runtime/__main__.py serves the
versioned loopback protocol. tools/console.py exercises the same server in process.
The single event loop serializes short synchronous SQLite operations. Move storage
to a dedicated worker before larger workloads. Bounded notifications are invalidations,
not durable history. No background polling or provider calls on startup.

### Schema and security
%LOCALAPPDATA%/LIYA/memory.sqlite uses transactional user_version 0 to 1 creation.
notes stores explicit user entries with UUID, unique content, UTC timestamps, local
classification and default metadata. Confidence denotes user attribution only.
Triggers maintain an FTS5 copy. Future schemas fail closed. Database and index are
plaintext under user profile permissions. Deletion does not guarantee forensic erasure.
No automatic chat retention, sensor capture, shell RPC or upstream note forwarding.
Local bearer access grants all note operations, including deletion. Protect environment
and process access. No defense against compromised same-user processes. Require
user confirmation in future desktop UI before destructive actions.

### Validation and tracker
Ran python -m unittest discover -s tests -v with the SHA-256 checked BSD
[websockets 17.4](https://pypi.org/project/websockets/17.4/) wheel via PYTHONPATH.
Six passing tests cover schema rejection, restart and index consistency, malformed
input, untrusted data, missing CLI, loopback authentication, origin rejection and
notifications. Two console processes saved and retrieved morning garden under .local.
No software installed. Fresh pip setup untested.

Next finish Phase 1 live ACP validation, isolation, cancellation tests, supervision,
structured logs and recovery. Phase 2 needs Godot, licensed adult character,
human-scale environment, camera and navigation. Phases 3–7 remain open in full
as specified in spec.md, including voice, automation, simulation and packaging.
No 3D scene or performance benchmark yet.

## 2026-12-17 superseding decisions
See [milestone report](milestone.md) for verified installations, evidence and limitations.
ADR 3 keeps the CLI in a temporary workspace per turn. Godot receives text events
only. A 4096-character RAM dialogue window provides continuity between turns.
ADR 4 retains schema v1 and serializes the small SQLite database to a Windows
user DPAPI snapshot on each mutation. Legacy plaintext is left intact. The previous
discovery and console notes describe the first milestone only.

### ADR 5 • Bedroom diary

Launch.cmd runs tools.launch_bedroom to supervise Godot and the diary-only instance of the existing [authenticated local protocol](../shared/protocol.md). No provider or chat memory opens. Running the bedroom scene by itself keeps a temporary diary in memory. Godot renders 25 two-page spreads with an installed Windows handwriting font and stores pen paths as half-pixel coordinates. Turning pages animates the two rendered sides of the sheet.

Python saves a version 1 JSON snapshot for each written page under %LOCALAPPDATA%/LIYA/diary/page-NN.dpapi. Windows user-scoped DPAPI protects the snapshot before it reaches a temporary file. A short writer lock, matching revision and atomic replacement guard against interrupted saves and stale windows. This uses the signed-in Windows account and provides no separate diary password. The SQLite schema is unchanged. The game waits for queued saves on window close and warns about failed writes.

Run `python -m tools.check_diary` in the project environment for the two-run Godot test or append `--movie 24` to record a sample. Both use a disposable temporary folder. No user diary is recorded.

### ADR 6 · Bedroom requests

Godot resolves one local request at a time. `desktop/room_goals.gd` accepts a limited English grammar. When invited to choose, LIYA scores activities by local hour, distance and the last two locations visited this session. Only delegated choices may switch to a different activity if a route fails. The planner runs offline without provider calls or new RPC methods.

`desktop/room_navigation.gd` first sweeps a capsule through the current collision world. For obstructed trips it samples a 12 cm grid, runs Godot A* without diagonal corner cutting and discards intermediate points only after checking the shortcut. LIYA checks the remaining route every 160 ms, limits replans and stops if a destination is inaccessible. A closed sliding door creates an intermediate goal at the handle. LIYA plans again after opening it. She can stand at several points beside the bed. Entering the bed needs a specific stance.

The optional Windows helper uses the installed US English System.Speech recognizer. **Speak** starts a single recognition. Cancel, loss of focus, hiding the UI, shutdown and a 9.5 second deadline end listening. Only a vocabulary index returns to Godot. LIYA saves no microphone audio or request history to disk. To rebuild the helper in Windows PowerShell, run the following from the project root.

```powershell
$fx = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319'
& "$fx\csc.exe" /nologo /target:winexe /out:.local\RoomSpeech.exe "/reference:$fx\WPF\System.Speech.dll" tools\RoomSpeech.cs
```

The following test covers keyboard input, the closed door in both directions, a new obstacle, unreachable destinations, interruptions and autonomous choice. Add `-- --speech-check` to feed a synthesized phrase through Windows speech recognition without opening the microphone.

```powershell
& .local\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path desktop --script res://check_room_goals.gd
```
