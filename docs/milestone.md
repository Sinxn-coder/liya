# LIYA desktop engineering report • 17 December 2026

[Launch instructions](../README.md) · [Requirements](milestone-request.md) · [Original scope](spec.md)

## Delivered and verified

The development build opens into a Godot residence. The launcher starts the
authenticated Python server, passes a fresh ephemeral secret and port to Godot,
waits for desktop exit and retries one abnormal exit. A normal close stops the
server. Closing the launcher forcibly can interrupt cleanup. No startup service
was installed. Use Launch.cmd from this checkout.

![Living room](screens/living.png)
![Gesture](screens/wave.png)
![Walking](screens/walk.png)
![Garden and real response](screens/live.png)

These are original viewport captures from actual runs. The live run used a
nonpersonal test greeting. The last run streamed 32 then 123 cumulative characters.
The earlier live run delivered 112 characters. No microphone, webcam or desktop
capture is needed for the application.

## Installed environment and reproduction

- Verified Python 3.15.2 at `%LOCALAPPDATA%\Python\pythoncore-3.15-64\python.exe`.
  The initial .venv uses that interpreter. The active .local/venv uses the signed
  Python distribution installed in .local/python312 (3.12.10). Python Install Manager
  reported an automatic update to 26.5. The existing interpreter remains installed.
- PyPI metadata showed [Kokoro 0.9.4](https://pypi.org/project/kokoro/0.9.4/)
  requires Python 3.10 through 3.12. faster-whisper 1.2.1 supports 3.9+, CTranslate2
  4.9.3 and torch 2.15.0 publish cp312 Windows wheels. OpenCV 5.1.0.95 uses abi3,
  MediaPipe 1.4.0 has a Windows Python 3 wheel and pywinauto 0.6.9 has a universal
  wheel. These are packaging checks only. Voice and perception dependencies have
  not been installed or tested together. Only websockets 17.4 is needed at runtime.
- [Godot 4.8](https://github.com/godotengine/godot/releases/tag/4.8-stable)
  build 6b1d9928d is portable in .local/godot with _sc_ and editor_data.
  The standard win64 zip SHA-256 matched
  a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001.
  The first template transfer reset and failed verification. tools/templates.py
  retrieved the official mirror in ranges, checked SHA-256 against the release
  digest and extracted editor_data/export_templates/4.8.stable. version.txt and
  Windows x86_64 debug and release binaries were checked. Downloads including
  partial archives and range caches remain in ignored .local. No packaged build
  or installer was tested.
- The [Google installer](https://antigravity.google/docs/getting-started/) timed
  out before installing its new copy. Found the same official 1.5.32 build at
  `%USERPROFILE%\.gemini\bin\agy.exe`. Its Authenticode signature was valid
  and its SHA-512 matched Google's windows_amd64 installer manifest. No second
  installation is necessary. No system security policy changes were made.

### Key commands used

~~~powershell
python -c "import sys;print(sys.version,sys.executable)"
python -m venv .venv
py install 3.12 --target .local\python312
.local\python312\python -m venv .local\venv
.local\venv\Scripts\python -m pip install --require-hashes --only-binary=:all: -r requirements.txt
.local\venv\Scripts\python -m pip check
.local\venv\Scripts\python -m tools.templates
.local\venv\Scripts\python -m tools.convert
.local\godot\Godot_v4.8-stable_win64_console.exe --version
.local\godot\Godot_v4.8-stable_win64_console.exe --headless --path desktop --import
& "$HOME\.gemini\bin\agy.exe" --version
& "$HOME\.gemini\bin\agy.exe" acp --help
.local\venv\Scripts\python -m tools.probe
.local\venv\Scripts\python -m tools.verify_acp
.local\venv\Scripts\python -m tools.launch --benchmark
.local\venv\Scripts\python -m tools.launch --benchmark --live-test
.local\venv\Scripts\python -m unittest discover -s tests -v
.local\godot\Godot_v4.8-stable_win64_console.exe --headless --path desktop --fixed-fps 60 -- --routes
nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv,noheader,nounits
~~~

On a fresh checkout create .local, extract the verified standard Windows engine
archive there under godot and create an empty _sc_ marker next to the executable.
Review [asset terms and hash](../assets/manifest.md) before placing the linked VRM
in .local/A.vrm for conversion. Import before launching. Provider tests consume
quota. Sign-in was already valid. For personal accounts requiring login use the
[documented ACP flow](https://antigravity.google/docs/cli/acp/) with agy acp --login.

## Runtime and security

- runtime/provider.py, runtime/conversation.py, tools/probe.py and tools/verify_acp.py
  implement the local gateway and explicit integration checks. [Live evidence](screens/acp.txt)
  shows ACP initialization, four Hydrogen choices, low model selection, session
  reload across processes, provider acknowledgement of cancellation and a subsequent
  temporary fixture read. The tool result matched the generated file. Normal chat
  starts a fresh session per turn and sends up to 4096 recent dialogue characters.
  There is no model picker or automatic resume after desktop restart. The test read
  required no permission prompt. Permission denial and rate-limit backoff were
  exercised with isolated protocol tests only. No live quota exhaustion was attempted.
- runtime/core.py, runtime/__main__.py, tools/launch.py and shared/protocol.md
  implement JSON-RPC validation, per-client cancellation, bounded event queues,
  heartbeat via WebSockets, reconnect and sanitized error reporting. The server
  accepts loopback only. Tokens are transient process environment values cleared
  by Godot after startup. Never treat local same-user processes as isolated by this.
  Model output is plain text. There is no general shell endpoint. ACP client
  permissions are denied and unexpected chat tool events abort the turn. The
  CLI may independently run built-in operations without asking. Its sandbox
  flag and temporary working directory do not prove full Windows containment.
  Avoid sensitive prompts. CLI-side records follow provider settings. No secret
  material is copied out of the official login flow.
- runtime/store.py, runtime/vault.py and tools/console.py handle explicit notes.
  SQLite and FTS5 operate in memory. A single writer uses atomic Windows DPAPI
  snapshots in %LOCALAPPDATA%\LIYA\notes.dpapi. Existing memory.sqlite is copied
  read-only on first use and remains plaintext on disk. icacls showed inherited
  sandbox group read access in addition to the user, system and administrators.
  No ACL changes were made. DPAPI protects against other identities, not malicious
  software running as this user. A lost Windows key can make snapshots unreadable.
  The implementation fails closed on damaged data. Secret pattern checks cover
  common labels only. Local note content is never appended to AI prompts.
  Full snapshot writes block the event loop and suit only a small store. Add
  worker isolation, backup, recovery and explicit legacy cleanup before large use.
- tests/test_core.py, test_wire.py, test_runtime.py and test_vault.py passed
  13 tests in 0.219 s under the user's Windows profile. DPAPI failed with Windows
  error 2 inside the restricted sandbox. The signed-in profile passed the same
  test. Tests cover rollback, corruption, writer exclusion, duplicate keys,
  sensitive patterns, bad sessions, permission denial, cancellation, rate limiting,
  protocol mismatch, EOF, migration rejection, persistence, origin and token checks.
  pip check reported no broken requirements.

## World, animation and hardware

desktop/project.godot, main.tscn, main.gd, house.gd, liya.gd, print.gdshader
and timber.gdshader create the scene, interface, camera and rig controller.
The main footprint is 17 by 15 metres. The living room has wood grain, custom
upholstery, tatami, lanterns, original landscape art and a sliding garden door.
The kitchen, dining area, desk, bedroom, reading corner, entrance, stair and
balcony are foundations. The garden uses instanced foliage. The layout and
lighting need more work, especially the exterior, corridor, bathroom, furniture
contacts, windows and stair transitions. The garden boundary remains visible.
No claim of final art quality or full-house completion is made.

The reviewed VRoid sample was converted via tools/convert.py. VRM supplied 54
humanoid mappings and 17 materials. Godot reported 103 bones and 56 face targets
including blink at index 13. Head joint height is approximately 1.51 m after scaling.
The live controller uses procedural joint rotations, distance-driven strides,
breathing, head and eye aim, blink, smile, waving and a seated blend. This is an
interim design with no verified character age or custom identity. No imported
animation retargeting library, viseme playback, spring bones or foot IK yet.
[Seven route legs](screens/routes.txt) passed after fixing the sofa aisle and
arrival threshold. At 60 physics steps/s maximum movement per step was 2.14 cm.
This verifies root motion continuity, not foot contact or all collision cases.
First-person stairs and balcony, all door timings and long-duration interaction
remain unverified. The sandbox headless run warned about Windows root certificate
access. The real desktop connected successfully.

[Graphics samples](screens/graphics.txt) and [earlier live samples](screens/performance.txt)
contain local time, cumulative Godot CPU seconds, working set bytes, whole GPU
utilization percent and whole GPU memory MiB. The final graphics-only run took
18.61 s between samples with 8.91 CPU seconds, about 0.48 logical cores or 4%
of 12 logical processors. Peak sampled Godot working set was 381.3 MiB. RTX 3050
utilization peaked at 40% and reported GPU memory at 354 MiB. Other processes
can affect those device-wide numbers. No Python or CLI memory is included in
Godot's working set. Five FPS samples were 55/60/60/60/60 and the final live
run gave 60/60/60/60/60. These are short capped runs, not frame-time percentiles.
Compatibility renderer, 4x MSAA, limited shadow distance, a 30 FPS mode without
sun shadows and 8 FPS unfocused cap are implemented. Verify minimization,
battery drain and fallback performance over longer runs. Profile texture VRAM
compression and LOD before enabling either globally.

## Next milestone

Harden provider tool isolation and session recovery, then validate first-person
collision routes, sit alignment and planted feet. Finish the architectural shell
and character art review before integrating voice and lip sync. The remainder of
the original master specification stays open, including persistent daily life,
perception, user-approved automation, customization and Windows distribution.
