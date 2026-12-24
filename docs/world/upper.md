# Upper body and hair

During walking and running, the neck and head share a correction for the downward pitch of the base animation. LIYA looks ahead, glances around and looks toward an upcoming turn. These glances are procedural and do not identify specific objects. Desk poses retain their own head control.

Press **F7** while standing still to play the next gesture. **Shift+F7** steps backward. Each action lasts about three seconds. The cycle includes a bow, shrug, open arms, wrist check, pointing, shoulder roll, overhead reach, explanatory gestures, looking behind and a side stretch. After a long idle period LIYA can roll her shoulders, check her wrist or glance behind her. Use **N** and **P** for [seated movements](seated.md).

[Standing actions](upper.mp4) · [Walking and turning close-up](strands.mp4) · [Steady side view](steady.mp4)

Blender builds 4,096 separate chestnut curves along 61 guides from the original style. The original hair is hidden when the new groom loads. The ribbon and color texture are reused. Each strand has 25 rendered points with three independently integrated motion samples and a fixed root. The rear layers also use 56 chains with 16 moving links apiece. Each chain carries its own momentum through turns, with stronger resistance at the scalp and looser ends. Side curls are trimmed along their paths at jaw height to prevent forward-projecting tips. The renderer blends the bends along each curve. A patch of 135 skinned sweater samples follows the back from the waist to the collar. Inner layers follow the cloth more closely than the outer strands. Sleeve contacts push the rear lengths behind the arms. This does not simulate hair-to-hair contact, furniture or individual sweater folds.

To rebuild, run Blender in background mode on `.local/world/Free3-Motion.blend` with `--python tools/hair_locks.py`. It writes `.local/world/Free3-Strands.blend` and the local runtime file `.local/world/Chestnut.bin`.

The hand solver checks wrist, palm, finger, fingertip and forearm samples against the legs, torso, head and opposite arm. Typing and active prop contact have priority over generic hand corrections. Clearances are distances to simplified shapes. They do not guarantee separation of all mesh triangles.

For local review use Godot movie mode with `-- --film --upper --legs` for 32 seconds or `-- --film --turns --hair-review` for 17 seconds. For a side view, use `-- --film --steady --hair-review` for 8 seconds. The review logs the rear chain depth offset separately from the independent strand displacement. Neither metric includes the movement of the neck itself.
