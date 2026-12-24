# LIYA character lab

Open [Character Lab.cmd](../../Character%20Lab.cmd) in the project folder. It runs the reviewed Free3 model on a separate stage. The lab opens on **Studio greeting**. The camera shows the front, profile and back. Drag or zoom to take over. Press **R** to replay from the front. Choose a different entry under **Motion** or use **Loop wave and ball pickup**. This scene runs offline without a provider or the residence.

## Continuous recordings

| Watch | Inspect |
| --- | --- |
| [Compare with the reference](lab-comparison.mp4) | User recording on the left and the local Godot render on the right |
| [Studio greeting](lab-studio.mp4) | Original white shorts, pink sweater, sock contact, changing expressions, collar gesture and weight shift |
| [Supported sitting](lab-support.mp4) | Plant the palms, tuck each leg, unfold and recline |
| [Directional travel](lab-directions.mp4) | Backward walk, left and right steps, stops and floor contacts |
| [Waiting](lab-wait.mp4) | Fold the arms, cradle the elbow, release and wave |
| [Wave and pickup](lab-actions.mp4) | Outward palm, squat, two-hand grasp, rise, return, release and second viewing angle |
| [Head, knit and hands](lab-detail.mp4) | Left and right head turns, pitch, tilt, wave, fists, individual joints and ball contact |
| [Chair and grips](lab-contacts.mp4) | Sit, stand, floor pickup, standing grip, opening and closing, interlaced stretch |
| [Travel](lab-travel.mp4) | Pace changes, run, stop, turn and departure |
| [Poses](lab-poses.mp4) | Squat, kneel, crossed legs, floor sit, recline, balance, overhead and behind reach |
| [Stairs](lab-steps.mp4) | Ascent and descent over 18 treads, then a split sloping surface |
| [Speech and face](lab-face.mp4) | Local voice with timed mouth shapes followed by expression changes |
| [Orbit](lab-review.mp4) | Front, profile and back views of the greeting, dance, crouch and gait variations |

The studio take follows the supplied 24.4-second recording. The VRM has no embedded animation clip. The 14.8-second motion cycle was authored in Blender from visual reference and repeats under an independent camera path. The home scene uses the same outfit and a shorter collar gesture during idle time. The full camera sequence and socks are specific to the lab. The older detail, contacts, travel, poses, steps, face and review recordings show earlier wardrobe and motion passes.

These MP4s, the local model, voice sample, Blender source and backups stay outside Git. Preserve the local files when moving the project. Recordings use fixed simulation time. For live performance use the benchmark below.

## Controls

Drag the background to orbit and use the wheel to zoom. Keys **1–4** select the body, face, hands and selected joint. **Space** pauses the motion. **R** restarts the clip and clears manual offsets. **Tab** hides or shows the inspector. Scroll the inspector to reach all controls.

Select **Look around** for a sweep. The three head controls use degrees. Their combined range decreases near the extremes. The chest can follow an extended sideways look while standing. It stays out of the reach solver during contact. **Knit color** offers Sakura, Peach and Lilac. **Arm impulse and recovery** is available in relaxed stance, walk and wait. Skeleton lines show the selected parent link in amber. Local FK offsets are diagnostic tools and can override the authored limits. The IK sliders adjust the active limb relative to the sample. The panel exposes the individual digit joints and the source face channels.

## Source and rebuild

[Free3-Motion.blend](../../.local/world/Free3-Motion.blend) is the working Blender 4.5 LTS file. Local backups are in [before-articulation](../../.local/world/before-articulation/), [before-support](../../.local/world/before-support/) and [before-studio](../../.local/world/before-studio/). Make a separate copy of artistic edits before rebuilding. Rebuilding regenerates the authored file and the runtime exports from source.

1. Start with the reviewed Free3 GLB and local motion sources listed in the [asset manifest](../../assets/manifest.md). The pipeline checks the GLB digest. Run the following commands from the project root.
2. Open the blend in Blender and select a LIYA action in the Action Editor. The wrist properties control finger curl, spread, thumb opposition, wrist, palm arch and forearm. The **Animator | IK and poles** collection has four effectors and four pole targets. The four IK properties default to zero for FK. Deformation helpers are in a separate hidden collection.
3. To match a limb on a different animation frame, select an IK hand or foot in Pose Mode. Open [snap_limb.py](../../tools/snap_limb.py) in the Blender Text Editor and run it on a copy of the action. It matches the bend plane, keys the switch and cancels a match with more than 1 mm residual. The background check exercises the match in both directions without saving.
4. Godot reads the local skin and baked pose library. The clips are built from source data. Manual changes made after the build need a new export to appear in Godot.

```powershell
.local/venv/Scripts/python -m tools.motion --extended
.local/blender/blender-4.5.18-windows-x64/blender.exe -b --factory-startup --python-exit-code 1 --python tools/free3_motion.py --python tools/check_hands.py
.local/blender/blender-4.5.18-windows-x64/blender.exe -b --factory-startup --disable-autoexec .local/world/Free3-Motion.blend --python-exit-code 1 --python tools/check_limb_switch.py
.local/godot/Godot_v4.8-stable_win64_console.exe --path desktop --headless --script res://check_articulation.gd
.local/godot/Godot_v4.8-stable_win64_console.exe --path desktop --headless --script res://check_support.gd
.local/godot/Godot_v4.8-stable_win64_console.exe --path desktop --headless --script res://check_stance.gd
.local/godot/Godot_v4.8-stable_win64_console.exe --path desktop --disable-vsync res://character_lab.tscn -- --bench
```

To regenerate a recording, run `.local/venv/Scripts/python -m tools.record_lab actions`. Other take names are `studio`, `support`, `directions`, `wait`, `detail`, `contacts`, `travel`, `poses`, `steps`, `face` and `review`. Use `all` to replace all twelve files. The recorder requires FFmpeg and writes a per-take log under `.local`.

The installed copy already has speech. [voice_demo.ps1](../../tools/voice_demo.ps1) re-creates a WAV and a matching time track through Windows System.Speech. There are 61 local timing events in the reviewed example. A missing voice leaves text-only dialogue without a fabricated vowel sequence.

## Audit and engineering decisions

The earlier editable rig contained 136 bones. Its body had 45,010 vertices and 86,950 faces. 6,348 vertices had five to seven nonzero influences. The lower-leg authoring bone stopped at roughly 146 mm along a roughly 416 mm shin. Its end now lines up with the foot pivot. The upper arm and forearm are about 220 and 215 mm in bind space. The model scales by 1.115 in Godot. The face has 4,175 source vertices, 7,257 triangles and 57 morph channels. The original UVs, four 2K maps, proportions and anime features are retained. The existing eye, mouth, hand and clothing meshes made this a useful base for an upgrade.

- Blender reshapes and subdivides the sleeves, binds the fabric to the arm, blends the elbow and knee hinges and normalizes the strongest four influences. Eight roll helpers distribute axial rotation. Four hinge helpers reduce joint collapse. The runtime has 148 bones. Animator targets stay out of the runtime skeleton.
- The baked library has 34 clips on 52 tracks, including the hidden seated transition. Eight clips come from the CC0 motion library. CMU motion supplies gait, turn and greeting reference. The greeting preserves body timing with a reauthored arm and hand arc. The two-hand squat and lift are authored in Blender with runtime palm, finger and support corrections.
- Godot chooses the closest leg and arm phase between moving clips, advances gait by distance, locks walking support and uses two-link IK. Navigation still owns travel. This is a small pose search over known clips. The system has no large learned motion database.
- The pink sweater has damped sleeve motion, elbow clearance and a cuff that gathers at the collar. The white shorts use the original Free3 surface, albedo and weights directly. Run the lab with `--knit` after the Godot argument separator to restore the earlier embroidered knit.
- The default hair uses the source mesh, highlights and 15 spring chains. The earlier guide simulation is available with `--strand-hair`. The toon skin uses a fixed character-relative key light to keep the pink shadow band visible through an orbit.
- The studio motion uses the weighted sock surface to set ankle height. In the home scene the leg solver retains control of the feet while the gesture plays. Side steps and backward travel use the CMU 141_33 and 141_31 captures with reworked contacts. Home navigation still turns to travel forward.
- Body movement uses the existing capsule, hand clearance volumes and a lab-only constrained arm impulse with recovery. The intentional movement always has an authored base pose.
- The runtime remains Godot 4.8. [ozz-animation](https://github.com/guillaumeblanc/ozz-animation) was evaluated for skeletal sampling and blending. The existing player already exposes the pose data needed here. No additional native bridge was installed. [Epic's Game Animation Sample](https://dev.epicgames.com/documentation/unreal-engine/game-animation-sample-project-in-unreal-engine), [Fab](https://www.fab.com/listings/880e319a-a59e-4ed2-b268-b32dac7fa016) and [Mixamo](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) were considered. This build uses the reviewed local motion library. It contains no newly downloaded Epic or Adobe motion assets.

## Local intent API

Call `liya.request_intent(kind, params)` from trusted game code. A true result means accepted. Observe `activity.phase` for navigation or activity outcome. The home planner routes goals through this interface. Provider messages do not have access to bone commands.

| Intent | Parameters and behavior |
| --- | --- |
| move | A finite navigable world point under `point` |
| look, turn | A world `point`. Turn defaults to the camera when the point is omitted |
| reach | A reachable right wrist point in front of an idle actor |
| sit, stand | Use `name` of Sofa or Desk for sitting. Stand needs a seated actor |
| pickup, activity | Use a registered object or activity `name`. The home cup has an authored grip. The lab ball has a separate two-hand solver |
| emotion | Use a preset `name`. Automatic releases the override |
| speak | Provide a local AudioStream under `audio` and sorted `events` rows of seconds, SAPI viseme ID and duration |
| interrupt, resume | Save and reissue an interruptible destination. The next approach restarts from the current location |

## Verification and remaining work

The support test compared 459 vertices and 732 triangles of the white shorts with the reviewed Free3 source. It checked positions, triangle indices, UVs, bone indices, weights and use of the source albedo. Sock contact was measured separately from the hidden slipper meshes. The planted sock stayed within 0.62 mm of the studio floor and the other heel rose 47 mm.

The seated test measured 0.13 mm maximum wrist drift and 9.05 mm minimum sampled slipper clearance from the opposite leg envelope. During backward, left and right steps, flat support drift stayed below 0.015 mm. Contact height varied by up to 0.072 mm from the 3 mm slipper margin. The idle collar gesture left leg placement unchanged and released into a walk.

The Blender checks exercised 48 hand and forearm controls and 32 IK/FK matches. Maximum observed switching displacement was 0.225 mm. The skin check measured 47,057 runtime vertices over three surfaces, including UV splits, and 6,032 outer sleeve weights with zero wrong drivers. The largest weight sum error was 0.000046. Across 2,078 baked frames all joint transforms stayed finite with zero driver recoveries. The check exercises four IK chains and each of 30 finger joints independently.

In the extreme-input check the maximum head angles relative to the chest were 44.8° pitch, 72.9° yaw and 29.5° tilt. The greeting fingertip swept 18.2 cm. During the two-handed pickup the largest measured palm target error was 0.84 mm or less. The fully closed finger capsule test found a largest gap of 0.37 mm or less with no measured overlap. These are sampled joint and capsule results. They do not certify every vertex.

The standing test kept knees at least 175 mm and ankles 156 mm apart in the two test runs. Eleven kitchen interactions stayed below 0.75 mm of reported target error. A headless workstation run recorded 62 presses and three mouse clicks with a maximum key target error of 0.2161 mm. The deterministic autonomous test reached Sofa and Reading. The Python suite passed 23 tests.

An earlier live travel test on the RTX 3050 6 GB Laptop GPU used the Godot OpenGL compatibility renderer, 1280 × 720, 2× MSAA, a 60 FPS cap, vsync off and a one-second warm-up. In 1,270 measured frames it averaged 60.0 FPS with 21.67 ms median and 23.72 ms p95 intervals. Frame pacing varies. This measures the isolated lab. The whole residence and capture encoding have different costs.

**Known limits**

- Peak horizontal walking support error reached 16.1 mm in the measured run. The newer sideways and backward tests measure planted feet on a flat surface. Running and uneven surfaces need separate checks. Stairs use known tread dimensions. Uneven-ground probing has a limited range.
- Floor transitions and the lowest squat can still look staged. Knees, sweater, hair and fingers use approximate clearance. Extreme gestures can still cause clipping. The knit uses springs and shader displacement with no full self-colliding cloth simulation.
- The basketball pickup targets the lab prop at a calibrated position. Arbitrary furniture, phones, writing tools and moving objects need their own grip metadata and approach tests. The arm response is partial physics. Full-body ragdoll, generalized get-up recovery and global full-body optimization remain open.
- The face uses the original 57 morphs, independent lid timing and five vowel shapes. Dedicated tongue, jaw and complete ARKit capture are absent. Production speech needs matching audio and timestamps.
- The project has no claim of perfect movement in every possible situation. Review the continuous clips and reproduce any defect at the same speed and angle before changing the rig.
