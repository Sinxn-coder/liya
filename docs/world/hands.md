# Free3 hand controls

Use J while LIYA is standing still to cycle through open hands, spread fingers, fists, pointing, pinching, a peace sign and relaxed hands. G waves. H walks to the shelf, lifts the cup by its handle and returns it. F2 starts the desk routine and B toggles the monitor view. The typing demo follows a local Python example. Each letter is gated by a joint target, including paired Shift presses. The spacebar alternates thumbs.

[Hand poses](soft-hands.mp4) · [Typing close-up](typing.mp4) · [Cup grip](cup-handle.mp4)

## Blender sources

The original avatar stays in the local asset directory. Run Blender 4.5 in background mode with `--factory-startup --python-exit-code 1 --python tools/free3_motion.py` from the repository root. This regenerates `.local/world/Free3-Motion.blend`, the detailed skin and the baked animation library. Select J_Bip_L_Hand or J_Bip_R_Hand in Pose Mode and open Bone Properties → Custom Properties. The bend, spread, opposition and palm controls are additive. The Hands_ actions are pose assets. Run `tools/check_hands.py` in that file to verify the bend drivers.

The shared poses live in `desktop/finger_poses.json`. For each hand the rows specify index, middle, ring, little and thumb angles, followed by palm cupping. Update this file and rebuild to change both the Blender pose assets and the runtime. Manual edits in Blender do not sync automatically. The skin is retargeted by bone name at load time. The rest of the avatar uses the original model.

The cup and its attached loop are one mesh in `.local/world/Residence.blend`. Rebuild with `tools/residence.py` and reimport the Godot project. The grip is fitted to this specific handle and avatar. The prop follows the wrist during the lift. The recorded fit diagnostics approximate the ceramic cross section and do not simulate contact forces.
