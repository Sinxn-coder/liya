# LIYA scene review · December 17, 2026

[Current anime gameplay](iris.mp4) · [Greeting close-up](hello.mp4) · [Turning](iris-turns.mp4) · [Stairs](iris-stairs.mp4) · [Sources and rights](../../assets/manifest.md)

Run Launch.cmd. F1 shows controls. F8 switches between the anime rig and a locally generated adult Ara character without resetting the current task. Use C for first person, WASD and mouse to explore, O and right drag to orbit, brackets for lens, minus and equals for sensitivity. Q cycles quality. V changes materials. G greets. E slides the screen manually, R asks Liya to do it. Keys 1–7 select tea, garden, kitchen, sofa, reading, desk and balcony. L enables occasional visits after 55 seconds idle. F6 sends Liya to the desk and starts local verification once seated. Esc cancels or releases the mouse.

## What to review

The continuous 1280×720 fixed-step capture runs the game at 24 frames per simulated second with scripted cues and a moving camera. It is independent of the real-time measurements. Watch the greeting at 0.35 s, turn and sofa approach at 3.3 s, stand at 11.8 s, screen approach at 18.8 s, reversal at 29 s and garden trip from 34.6 s. The earlier take predates the lateral foot solver and garden update.

[Mulberry and jade](iris0.png) · [Chestnut](iris1.png) · [Violet](iris2.png)

The default adaptation of pixiv AvatarSample_B uses a different silhouette, custom palette shader, linen detail, opaque tights, two-tone eyes and a five-petal enamel and jade ornament with a moving drop. The close greeting shows the final cuffs shortened and reweighted to expose the fingers. The wide route, stair and turn recordings were made before that last tailoring pass. The 125-bone rig has 56 facial shapes and 28 secondary bones. LIYA checks the local model digest before import. F6 verifies the three original fixed project assets separately. Use --classic for the original model.

### Earlier comparison

[Earlier walk](movement.mp4) · [Earlier turns](turns.mp4) · [Earlier stairs](stairs.mp4) · [Ivory](look0.png) · [Apricot](look1.png) · [Lilac](look2.png)

These are three treatments of pixiv's AvatarSample_A. This interim rig preserves 56 face shapes. B's styling and accessories and C's silhouette diverge from the requested direction. See the manifest for source links and conditional redistribution rights. [Belladonna](https://booth.pm/en/items/8485813) has redistribution restrictions. [Festival F11](https://www.fab.com/listings/5d2651f2-a618-41cf-8b4b-7d2686c3db01) would require a separate rights and style review. Neither was incorporated. An original adult character with a production face rig remains open.

### Adult character studies

The custom [Ara study](candidate.mp4) uses a 27-year-old design in a casual outfit. The [executive preset](ara.mp4) was the initial comparison. These two clips show the generator's own animation set in place. In the F8 [gameplay recording](alternate.mp4), the original skeleton drives the 69-bone candidate through 52 axis corrections in desktop/alternate.gd. It has 34 facial and speech shapes. Blink, gaze, smile and listening use them now. Mouth opening is state-driven. Hair and garment springs are specific to the original rig. The alternate has different limb lengths, so source contact measurements do not certify its grip or seat alignment.

The [engine study](engines.md) covers the separate MetaHuman experiment. The comparison project and local assets stay outside the everyday launch path.

## Implementation

Blender 4.5 LTS builds the furnishings via tools/interior.py. Authoring files stay local. The salon combines cushions, curtains, shelving, ceramics, books, screens and lamps with Poly Haven materials, a potted plant and garden lighting. Keep the original GLB and the motion source outside distribution until rights are checked. Rebuilding approved assets changes their hashes. Review geometry and clips before updating runtime/verify.py.

tools/motion.py and tools/capture.py combine CC0 source tracks and CMU human motion into 12 clips over 52 bones. The captured walk uses a pose-matched loop. Turns use two directional clips, their recorded pelvis heading, a look ahead and a foot-plant layer. The greeting uses the measured right arm and wrist direction. Finger joints use relaxed animation tracks with an added grip on the screen. desktop/motion.gd blends rotations over 240–320 ms, advances walk phase by distance and applies two-bone corrections. The screen uses measured travel to alternate the lead and trailing feet over six cycles. The original rig has 32 secondary bones. desktop/activity.gd separates approach, alignment, performance and completion. The screen checks its final position. Once moving it finishes the slide before accepting a new destination.

The authenticated Python connection remains independent of rendering. A real Antigravity turn streamed 92 characters and completed. All 17 Python tests passed. F6 successfully checked all three fixed hashes through that connection. See [protocol](../../shared/protocol.md). Verification demonstrates task feedback only. No general-purpose computer control or voice pipeline was added.

### Movement checks

Run the desktop with --headless --fixed-fps 60 --quit-after 3100 -- --film --kinematics and analyze the local CSV with python -m tools.kinematics. The 51-second comparison measured ten joints every physics tick. A timer had released the foot mid-support. Using the captured support phase, easing the trailing leg out of contact and beginning each walk at mid-support reduced peak left/right ankle speeds from 11.05/11.46 to 4.34/3.92 m/s. Peak greeting wrist speed fell from 8.19 to 5.73 m/s. The replacement rig after the turn-height fix reached peak ankle speeds of 4.21 and 3.77 m/s and peak wrist speed of 5.56 m/s. These values flag discontinuities and cannot establish perceptual realism. See [route log](routes.txt).

## Laptop measurements

### Current anime character

[Final resource samples](iris.csv) cover the 125-bone character with tailored cuffs at 1280×720. The first process callback arrived after 3.25 s. The desk verification completed. Frame counters exclude the first two seconds of each 18-second stage. CPU and memory windows in launcher seconds were 8–20, 25–38, 43–56 and 60–72. GPU readings cover the entire device.

|Mode|Frames|Median ms|p95 ms|p99 ms|CPU %|Working MiB|GPU %|GPU MiB|
|---|---:|---:|---:|---:|---:|---:|---:|---:|
|Balanced|960|16.661|17.079|17.501|4.37|389|37.7|355|
|Cinematic|960|16.661|17.001|17.425|3.23|389|38.6|370|
|Low power|480|33.342|33.975|34.569|1.59|447|38.5|337|
|Minimized|—|—|—|—|0.17|423|34.8|299|

### Earlier motion capture build

The [52-bone run](rig.csv) reached its first process callback in 6.13 seconds. Balanced p50/p95/p99 were 16.663/17.252/17.691 ms across 960 samples. Cinematic was 16.666/17.135/17.581 across 960. Low power was 33.342/33.953/34.430 across 480. CPU usage was 4.98%, 4.60%, 2.18% and 0.35% minimized. Working sets were 384, 372, 372 and 349 MiB. Samples cover seconds 11–23, 28–41, 46–59 and 64–76. This test preceded the final blend adjustment and used the default avatar.

### Earlier baseline

Windows 11, i5-12450HX, 12 logical processors, 15.7 GiB usable, RTX 3050 Laptop 6 GB, Godot 4.8 Compatibility, 1280×720. Run .local/venv/Scripts/python -m tools.launch --profile --task-test. Three 18 s stages discard the first two simulation seconds each. Intervals measure time between process callbacks including pacing. First callback at 7.07 s. Epic installation ran concurrently. This run preceded the lateral foot adjustment.

|Mode|Cap|Frames|Median ms|p95 ms|p99 ms|CPU %|Working MiB|GPU %|GPU MiB|
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
|Balanced|60|960|16.663|17.234|18.601|4.93|436|38.5|398|
|Cinematic|60|960|16.669|17.212|17.846|4.53|435|39.0|412|
|Low power|30|478|33.337|33.857|34.950|1.72|444|37.9|380|
|Minimized|8|—|—|—|—|1.64|420|30.7|349|

CPU uses cumulative Godot and launcher process seconds divided by elapsed seconds and 12. Working sets are summed. Sample windows in seconds from launcher start were 20–35, 38–52, 56–70 and 75–87. GPU readings are whole-device averages and include unrelated workloads. The cap obscures peak throughput. No battery or sustained thermal conclusion follows. An earlier 192-frame capture averaged 9.45 ms GPU on Compatibility and 10.22 ms on Forward+ with extra effects, before the garden update.

## Acceptance gaps

The [engine evaluation](engines.md) explains the provisional decision.
In a separate three-minute Balanced run with --soak, 10,787 frame intervals
were recorded. The [15 twelve-second windows](soak.txt) had p95 values of
16.900–17.288 ms. See [resource samples](soak.csv). Each destination request
replaced the previous one on a timer, so the kitchen leg was interrupted
before arrival. Unreal startup overlapped the end of this test. A dedicated
--routes regression also queued a tea visit during a slide and verified
that the screen closed before the visit completed.

Headless routes reached seven successive targets within 0.153 m, closed and reopened the screen, climbed to 3.226 m and returned. The extended headless route reported cumulative peak horizontal planted ankle residual of 24.3 mm and hand target error of 3.2 mm. The separate filmed route reached 9.6 mm ankle error by the garden cue. Metrics sample selected joints during contact. They cannot certify toe clearance, finger grip or absence of clipping.

Stairs use a ramp collider with per-tread ankle targets. Toe clearance, full-body seating, finger articulation, cloth collision, facial dialogue timing, interruption coverage and long unsupervised behavior still need work. A first-person traversal passed after lowering the landing. The house beyond the salon remains less detailed. L is a random visit timer. Furniture use and tasks need richer state and recovery. The full-house quality gate stays open.
