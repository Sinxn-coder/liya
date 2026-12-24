# LIYA | Residence and motion review

Start with [the Blender furnished tour](residence.mp4) and [the two-angle desk recording](studio.mp4). The tour uses eight inspection cameras. The desk footage shows the walk in, sitting, rolling toward the keyboard, changing sides at 13 seconds, releasing the keyboard and returning to follow mode. Press **6** for the desk and **X** to select the opposite side in follow mode. O toggles manual orbit. F6 requests the real asset check. Only an actual task event changes the in-world monitor status. Seated posture alone is no indication of an active task.

Open [the synchronized comparison](comparison.mp4). The 19 second sequences share the decision seed and camera. Each side is an engine recording at 24 fps. The baseline already includes the new house and goal chooser. Watch the turn near 5.5–7.2 s, lowering onto the sofa near 7.4 s and rising near 14 s. The pink tint comes from the original imported material. [Full resolution revised take](final.mp4) and [baseline](before.mp4).

## Controls

Launch.cmd starts the normal authenticated app. Autonomy begins after 18 seconds without a destination command. L toggles future choices. H requests the shelf cup. R operates the sliding screen. G greets. C switches to free exploration. Use WASD and the mouse. The number keys still provide manual destinations. Hold Shift with a destination for the experimental jog. Q cycles graphics quality. F6 queues a real integrity check at the desk. Esc can cancel the queued check.

## Review evidence

- [Independent choices](life.mp4) and [150 second headless simulation](closed.txt). The longer test starts with a closed screen and a saved preference for the garden. Eleven arrivals include two sampled locations and a cup pickup. [Door test](screen.mp4) shows the precondition. Tests use a repeatable seed and accelerated needs. Normal play randomizes the seed. No AI request runs on the movement timer.
- [Cup](grip.mp4) and [opposite view](yunomi.mp4). The actor bends over the shelf. The object follows the measured wrist after a distance check and returns to the starting surface. [Wrist measurements](grip.txt) do not prove individual finger contact. The sleeve occludes the hand. The cup stays upright and the character stays at the shelf.
- [Jog revision](run.mp4) and [first jog](jog.mp4). The initial walking lock grabbed the swing foot at 4.3 s. The revised jog uses the authored clip with a shorter stride and no walking lock. Running still needs dedicated contact timing, better flight height and matched transitions. [Stair test](landing.mp4) uses a test start on the lower landing and shows ascent, a planted pivot and descent. Earlier test recordings predate the expanded furnishings. [Regression log](routes.txt) includes a full return, interruption and two screen operations.
- [Authenticated Antigravity test](conversation.mp4) used a temporary DPAPI test vault while the previous application retained its exclusive lock. One short spring greeting streamed successfully. Earlier takes show the white palette. The final material and text-driven mouth changes came later. No audio is present. [Salon](salon.png) and [screen](door.png) are stills exported from recordings.
- [Temporal measurements](motion.txt) use OpenCV dense optical flow between every adjacent video frame with approximate camera translation compensation. The independent pose traces contain ten tracked points sampled at 60 Hz. The acceleration metric is the largest magnitude of the second finite difference across those points, in metres per second squared. The two streams differ in sample rate. Use sample index divided by 60 for trace timing. Camera occlusions affect flow. The measurements cannot establish perceptual realism.

| Clip | Baseline peak | Revised peak |
|---|---:|---:|
| Right turn | 127.30 | 44.06 |
| Sit | 287.86 | 36.87 |
| Rise | 301.46 | 62.45 |
| Walk | 99.79 | 98.55 |

The [final trace](final-motion.txt) is from the clip with the original pink tint. [Landing and jog analysis](landing-motion.txt) records remaining toe spikes. The [desk trace](studio-motion.txt) includes the intentional camera cut. Its wrist targets were reached at the two logged samples. The fingertips are still mostly obscured by sleeves. Typing lacks a captured key-by-key performance.

The walk p99 increased from 64.99 to 66.41. Further work should prioritize heel strike, release and bending around corners. Preserve the comparison as a regression case. Run the offline reviewer with the local Python environment and OpenCV plus NumPy.

```
python -m tools.video_motion docs/world/before docs/world/final docs/world/stride docs/world/steps
python -m unittest discover -s tests -q
```

## Production files

| Files | Purpose |
|---|---|
| tools/residence.py, desktop/residence.glb, desktop/house.gd, desktop/grounds.gdshader | Blender shell, joinery, roof, shelves, kitchen millwork, lights, ceramic vessel, folded leaf sprays and garden stones. In-engine surface maps and pond shader. |
| tools/bridge.py | Pass -- --free3 to Blender after the script argument to rebuild the private rig and retargeted walk. |
| desktop/life.gd, desktop/life_check.gd, desktop/activity.gd | Selection, persistence, diagnostic round trip and object interaction. |
| desktop/liya.gd, desktop/motion.gd, desktop/main.gd | Pose blending, support legs, contact, steering, controls and review modes. |
| tools/launch.py, tools/video_motion.py | Isolated diagnostic sessions and offline motion analysis. |

Private local [character project](../../.local/world/Liya.blend), [architecture](../../.local/world/Residence.blend), [salon furniture](../../.local/salon.blend) and [verified pre-change archive](../../.local/before-world.zip). The architecture uses Blender UVs with material maps assigned at runtime. Rebuild with Blender 4.5.18 in background mode using tools/residence.py and reimport in Godot. The [workspace project](../../.local/world/Workspace.blend) includes the desk, moving seat, sliding screen, quilted platform bed, tableware, staircase, entry and terrace. Use tools/interior.py with -- --workspace for this variant. tools/workspace.py and tools/rooms.py use its modelling functions. tools/world_fbx.py exports the house and the corrected furniture in FBX. comparison/Content/Python/study.py accepts -LiyaResidence to build /Game/Residence/Furnished/SalonMap. The UE study includes the selected rig, looping walk, Blender furniture and building. Interaction logic and authenticated desktop integration remain in Godot. The study omits transparent glazing, separate cup and foliage instances. Keep the generated Unreal content private. [UE build log](unreal-build.json).

The [asset register](../../assets/manifest.md) documents the user-selected AnimeFreak FREE 3 VRM, CMU walking, turn and greeting captures, KinemIQ/Quaternius clips and Poly Haven surfaces, plants and sky. New residence geometry is original. Keep the private character and review recordings local pending redistribution review. See [engine study](../overhaul/engines.md) and [Unreal samples](../overhaul/unreal-ms.csv).

## Integration and measurements

The Python suite passed 19 tests, including vault, provider and transport coverage. The headless routes finished with zero failures. [Godot profile](render.txt) and [raw samples](render.csv) cover the three 1280×720 tiers and a minimized interval, before the final furniture pass. Balanced, Cinematic and Low Power had p95 frame times of 17.14, 16.98 and 33.88 ms. The render loop suspended on minimize. CPU seconds and working set include the supervised processes. GPU readings are device-wide. The verification task covers its three registered files. It does not validate every new asset.

The [furnished Godot test](furnished.txt) repeated the desk check after replacing the runtime meshes. [Process samples](furnished.csv) include the minimized interval. The [Unreal run](ue-perf.txt) used a different camera and a looping walk. Its 1,800-frame capture is in [unreal-ms.csv](unreal-ms.csv). The two runs have different workloads. Unreal's background and backend behavior are still unverified.

| 1280 × 720 on RTX 3050 Laptop | Frame rate | p95 frame time |
|---|---:|---:|
| Godot Balanced | 60 | 17.13 ms |
| Godot Cinematic | 60 | 17.16 ms |
| Godot Low Power | 30 | 33.90 ms |
| Unreal 5.9 furnished, last 800 frames | 46.69 | 30.17 ms |

## Remaining work

This is a representative salon milestone. The visible procedural box and cylinder builder has been removed. The bedroom, kitchen, exterior and garden still need more varied materials and detailing. The bathroom is unfinished, the stairwell is open and several areas remain sparse. The garden has stylized branching and rock forms. The house uses invisible collision boxes, a ramp, a print plane and imported mesh instances. Some camera paths clip scenery. The renderer lacks the requested complete weather, audio, indirect lighting and streaming pipeline. The avatar remains a candidate. The coat hides fingers, occasional foot drift and floating persist, and hair uses a simplified response. No verified phoneme sync, backward or lateral capture library, general carrying, drinking, book handling, cooking or sleep system.

Local utility scoring combines needs, distance, recent actions and a one-step door prerequisite. A reply can suggest a topic through a fixed vocabulary. There is no autonomous model planner. Needs and pending dwell time persist in user://life-v1.json without dialogue. [Restore test](state.txt). Exact world transforms and in-hand state are not resumed. Navigation covers a bounded ground floor and garden strip. Stairs use a dedicated traversal controller. Player avoidance and retries are limited. Manual garden shortcuts can still slide the door automatically. The broader computer task system remains restricted.

Next validate a multi-angle gait and hand-contact suite using a dedicated run capture, measured shoe contact windows, carry poses and wrist orientation. Then expand the same Blender and interaction pipeline into the remaining rooms.
