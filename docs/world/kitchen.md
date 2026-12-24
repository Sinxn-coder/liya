# Kitchen

Press **3** to visit the kitchen. Click a kitchen object to ask LIYA to perform a task. She walks to the station and the camera follows her hands. Let her finish before selecting the next task. Press **Esc** to leave the close view. When autonomy is on, she can also choose a task on a kitchen visit.

- Click the fridge to have LIYA pull the door open. Click the shelves or door to have her close it.
- Click the tap to toggle water at the lever. Click the glass for the complete filling sequence. She sets it on the rack, works the lever, then brings the glass back to the counter.
- Click the coffee machine to brew and serve. Select the mug to take it back to the machine.
- Click the cooktop, pot or bowls to heat, stir and serve soup, then switch off the hob. The scene contains one serving.
- Click the basket or plates to transfer three pieces of fruit. Repeat to put them back.

[Watch LIYA work in the kitchen](kitchen-work.mp4)

Each hand has four metacarpal joints between the palm and the finger bases. The ring and little fingers cup farther around a handle than the index finger. LIYA advances her shoulder before leaning forward and limits the added spine bend to about 22 degrees. Her head tracks the task separately.

The controller uses hand targets, finger poses, arm and spine inverse kinematics and timed interactions. Liquid flow, steam, heat and serving sizes are visual effects. The scene does not simulate grasp forces or fluid dynamics. Other countertop tools are decorative.

## Rebuild and verify

Use Blender in background mode with `--python tools/residence.py` for the counter cutout and `--python tools/interior.py -- --kitchen` for the kitchen set. Reimport the desktop project before running Godot with `--path desktop --script res://check_kitchen.gd`. This checks object picking and runs the local Free3 rig through the kitchen actions. The distance reported is the wrist joint’s error relative to its target. It does not measure fingertip skin clearance.

The test checks for all eight metacarpals and exercises the glass from two lateral offsets. To check where navigation actually stops, record 690 frames at 12 fps with `--film --kitchen` as user arguments and inspect the station positions and peak wrist errors in the log.
