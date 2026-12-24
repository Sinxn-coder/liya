# Free3 movement and Blender controls

[Turn review](turn-review.mp4) covers walking corners and two reversals. Large changes of direction use a single left or right clip with a weight transfer, a supporting heel swivel and one swing per foot. The pivot takes 0.59 to 0.98 seconds according to its angle. Near a reversal the character brakes before committing, and a short cooldown prevents repeated pivots. To review, record 17 seconds with `--film --turns --legs --kinematics`. The two right turns should have monotone unwrapped yaw and one lift per ankle.

During ordinary walks, LIYA alternates arm swing with a brief clasp, a sleeve adjustment and a raised hand. Desk work, cup handling and exercise take priority. The walking gestures need no keyboard input.

The [local walking recording](cloth-walk.mp4) shows the first two gestures. The white shorts use 12 coupled springs per leg opening and a simplified thigh surface. The sweater hem responds to acceleration and the sleeves fold with the elbows. These effects run in Godot and will not appear in Blender playback. Hand clearance uses joint samples against thigh capsules, so individual triangles can still intersect.

Use these shortcuts while LIYA is standing idle, with the chat field closed. Use an open area for kicks. The sequence has no combat collision or target detection.

| Key | Movement |
| --- | --- |
| K | Squat, heel raise and alternating knee lifts |
| T | Front kick |
| Y | Roundhouse |
| U | Side kick |
| I | Six kicks, alternating legs |

[Balance recording](legs.mp4) · [Karate recording](karate.mp4) · [Walking and turning](footwork.mp4) · [Stairs](treads.mp4)

The original Free3 avatar and its face remain separate from the Blender build. The runtime loads refined skin and garment surfaces with their original UVs and materials. The controls target Free3. The toes bend together at each forefoot. The two-bone leg solver uses knee direction, ankle targets and the skin weights of the lower leg, foot and toe base. Ground heights are calibrated to this house, its mats and the eighteen stairs. Clothing follows the skeleton.

## Editing

Open `.local/world/Free3-Motion.blend` in Blender 4.5. In Pose Mode select J_Bip_L_Foot or J_Bip_R_Foot. Bone Properties → Custom Properties has eight additive rotation controls on each side. In the Action Editor choose LIYA_Balance or LIYA_Karate and set the scene range to the selected action. The baked actions are snapshots of the runtime choreography.

To regenerate the snapshots run Godot at a fixed 60 fps from the repository root. Use `--headless --path desktop --fixed-fps 60 --quit-after 960 -- --film --karate --bake-legs`. Copy `.local/world/leg-capture.jsonl` to `.local/world/Karate.jsonl`. Repeat using 780 frames and `--leg-demo` in place of `--karate`, saving to Balance.jsonl. Run Blender with `--background --factory-startup --python-exit-code 1 --python tools/free3_motion.py`. This rebuilds the local project, so save edits to another file first. Run tools/check_legs.py and tools/check_hands.py in the resulting project to exercise all limb drivers.

Pass `--legs` after the Godot argument separator to log knee flexion and foot marker heights. Rendered films also log skinned sole clearance every fifth frame. A positive clearance means the skin was above the estimated surface at the sample time. This check does not cover every frame or guarantee clearance from furniture.
