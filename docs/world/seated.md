# Seated movement

With chat closed, press **N** to walk to the desk, sit, roll closer and rest on folded arms. Press **N** again to sit upright. **P** cycles through a chin rest, an overhead stretch, left and right side stretches, left and right shoulder turns, then a neutral seat. Each pose holds until changed. Let the transition finish to see the full movement.

**F2** resumes coding. **F3** and **F4** return to the screen for music and film. **X** changes the desk camera angle. Selecting another destination lets LIYA straighten before rolling back and standing up.

[Watch the local recording](postures.mp4)

The pose layer coordinates three spine joints, neck, head, clavicles, arms, wrists and fingers. The seated animation retains control of the pelvis and feet. The contact points are fitted to the current chair, keyboard and Free3 body. Other tables and body proportions need their own targets.

For a regression check, run Godot with `--headless --path desktop --fixed-fps 60 --quit-after 2820 -- --desk-film --postures`. The sequence checks joint transforms through all seven poses and returns to typing before leaving the desk. Look for `POSTURES complete` and a successful exit.
