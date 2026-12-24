# LIYA’s footwear

Use **2** to visit the garden and **1** to come back inside. LIYA stops at the cedar tray on the left of the sliding doorway. She balances on one leg, sets the worn shoe down and slides her foot into the other one. She repeats the action on the other side before walking on. Let the camera follow her to see the whole action. The change is a foot-operated slip-on animation. The Mary Jane straps stay fastened and stretch with the opening. She slides farther back to clear the chappal arch and rolls higher onto the toes to clear the Mary Jane heel cup. The entry and heel deformations use timed blend shapes. They are fitted to this model and do not simulate pressure at every sock vertex.

[Watch the round trip](shoe-fit.mp4)

[Watch the hand placement from both sides](tray-arms.mp4)

The fixed post beside the door carries a small cedar handrest. LIYA rests her right palm there during the first exchange, then lifts it clear before her weight shifts to the left leg. Each arm follows its own balance motion. The rest is part of the indoor Blender export. Its placement depends on the tray position and horizontal scale in `desktop/shoes.gd`.

For the upper-body review, add `--tray-arms` to `--film --footwear`. The log reports wrist target error in millimetres during the hold. Inspect the fingers and cuff visually too, since the wrist measurement only checks the joint position.

The original Blender designs use pink leather and bows outdoors and open-toed daisy chappals indoors. To generate the local models, run Blender in background mode with `--python tools/mary_janes.py`, then repeat with `-- --indoor` added to generate the chappals and tray. Files are written to `.local/world`.

The Mary Janes flex at the toes. Each chappal follows its foot rigidly, with a contoured sole and a low strap fitted to the sock. The tray models stay fixed until pickup. Both pairs use the same material shader for leather grain, fabric weave and rubber tread.

For a local review, record with `--film --footwear` at 24 fps for 41.25 seconds. Check both directions for interruptions or missed foot contacts.
