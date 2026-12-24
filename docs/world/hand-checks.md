# Hand animation checks

At the desk, LIYA pauses after eight keystrokes, moves the mouse to the file list, clicks and resumes typing. Subsequent reaches alternate between the editor and the file list every 24 keystrokes. The pointer only controls the simulated editor. The left little finger holds Shift for shifted keys.

[Watch the desk sequence](mouse-use.mp4) and [watch the interlaced stretch](clasp.mp4).

## Reproduce the checks

Run Godot with the desktop project and `--headless --script res://check_joint_stability.gd` to test 36,000 walking and resting frames. This checks local joint translation and scale while walking gestures repeat.

Record the desktop project at 24 fps with `--write-movie` and a local AVI path. Use one capture at a time. Each capture replaces `.local/clasp.bin`.

- For the clasp, use `--quit-after 210 -- --film --clasp --check-clasp`.
- For the desk, use `--quit-after 460 -- --film --desk-film --equipment --key-close --mouse-close --check-clasp`.

Run Blender with `--background --factory-startup --python-exit-code 1 --python tools/check_clasp.py` after each recording. The check compares the two hands, each hand against itself, and both hands against central body skin. It excludes neighboring triangles within 12 mm in the bind pose for same-hand tests. The check covers sampled frames and the body skin surface. Sleeves, hair, props and motion between frames are outside its scope.
