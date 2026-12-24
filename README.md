# LIYA

LIYA is a local-first Windows companion built with Godot 4.8, Blender and Python. This repository contains the source, room models, reviewed materials and tests. The character files, local diary, tools installed under `.local/` and review recordings stay on the development machine. Links to local previews in the notes require those files.

### Setting up a fresh checkout

1. Use the Godot 4.8 stable Windows executable at `.local/godot/Godot_v4.8-stable_win64.exe` and import `desktop/project.godot`.
2. Create a Python 3.12 virtual environment with `py -3.12 -m venv .local/venv`. Run `.local\venv\Scripts\python.exe -m pip install -r requirements.txt`.
3. Character interactions require a local copy of the reviewed FREE 3 model. Follow the [asset manifest](assets/manifest.md#current-user-selected-model) for the exact file, terms and conversion command. Keep it outside Git.
4. Run `.local\venv\Scripts\python.exe -m unittest discover -s tests -v` to check the project. The local asset verification test skips when its private files are absent.

### Using LIYA

Open **Launch.cmd** to start with LIYA at the dressing room mirror. In **Wardrobe**, choose a garment from the panel or click it on the rail. Drag to turn her, scroll for a closer look or press **R** to reset the view. **Original** restores her pink sweater and shorts. [Watch the outfit preview](docs/world/wardrobe.mp4).

Open **Wardrobe → Bottoms → View shelf** to [see all six shorts and three cute anime pants styles in a full change](docs/world/liya-bottoms.mp4). Click a folded pair or its name. LIYA brings it to the pink ottoman, slips off her footwear and changes one leg at a time. She puts her footwear back on and returns the old garment to its cubby. The empty cubby marks the pair she’s wearing.

LIYA keeps her current top and wears the last set chosen in **Rack** during the change. If she starts in a dress, choosing shorts also puts on her **Original** top. Press **Enter** to finish early or **Esc** to undo the change.

Use **Ask LIYA** to [send her to the bed](docs/world/liya-room-goals.mp4). Click the field or press **Enter**, type one request and press **Enter** to send. In the computer view, click the field to direct typing there. **Speak** listens once for a short English command on this PC. Click **Cancel** or press **Esc** to stop listening. The microphone stays off until you click **Speak**. Typing also works without the optional [Windows speech helper](docs/engineering.md#adr-6--bedroom-requests).

| Try saying or typing | What LIYA does |
| --- | --- |
| Walk to the hallway | Stops by the arch facing the round window |
| Open the bedroom door | Plants her feet, presses the lever and [lets go from either side](docs/world/liya-door-release.mp4) without walking through |
| Walk to the living room | Walks through the arch toward the wide window |
| Walk to the bedroom | Returns through the hinged door and stops near the bed |
| Walk to the bed | Finds a reachable spot beside the bed and stays standing |
| Lie down on the bed | Walks to the entry side and gets into bed |
| Walk to the sofa / Sit on the sofa | Stops beside the sofa or sits down |
| Walk to the wardrobe / Walk to the window | Opens the sliding door when necessary |
| Use the computer / Write in your diary | Walks to the chair and starts the in-room activity |
| Open the window / Close the curtains / Turn on the lights | Walks to the matching control |
| You decide / Take a break / Go somewhere | Picks one activity, resting place or walking destination |
| Stop walking | Cancels the walk. You can also steer with WASD or give a new destination |

The bedroom door opens onto a 1.94 m wide hallway. The oak arch leads to an unfurnished 6.16 × 5.04 m living room. [Watch LIYA walk there](docs/world/liya-ground.mp4). She opens the hinged door from either side and waits for clearance before walking through. Click the closed door to ask her to open it. In **Walk as LIYA**, **E** by the bedroom door also starts her reach. In the free **Walk** camera, **E** operates the door directly.

Turn left in the hallway to see the garden bridge through the round window. Walk through the arch for a wide view of the bay. At dusk the garden lantern lights up and the lighthouse starts flashing. All three [window paintings](docs/world/wall-art.md) follow the house clock and work offline.

Run `.local\venv\Scripts\pythonw.exe -m tools.launch_bedroom --window-preview` to start at the living room window with live local lighting. Add `--from-dawn` to watch the day from 04:45 to the current time at two seconds per hour. The clock returns to live time automatically.

Run `.local\venv\Scripts\python.exe -m tools.launch_bedroom --hall-preview` to start facing the arch. The [Blender generator](tools/ground_floor.py) writes `.local/world/GroundFloor.blend` and `desktop/groundfloor.glb`.

[Watch LIYA move around the bedroom](docs/world/room-actions.mp4). Choose **Chair**, **Desk**, **Sofa**, **Bed** or **Wardrobe** to send her to the next activity. She finishes releasing what she’s holding, stands if needed and walks there in the same outfit. **Walk as LIYA** returns control to you. Her steps use short, quiet recordings, with softer contacts on the rugs.

Use the second row to turn the **Lights** or **AC** on and off. LIYA walks to the wall plate and presses the matching rocker. **Open window** and **Close window** guide her to the handle. She opens the curtains first if needed, then steps sideways while sliding the pane.

In **Walk**, look between the bed and sofa for the [sleeping kitten rug](docs/world/kitten-rug.png). LIYA’s footsteps soften on the pile. [A bunny and a sleepy star](docs/world/floor-plushies.png) sit beside the sofa. To open the [bedroom facing the rug](docs/world/bedroom-rug.png), run `.local\venv\Scripts\python.exe -m tools.launch_bedroom --rug-preview` from the project folder.

Click the beaded loop beside the left curtain to have LIYA pull the curtains closed or open. For a partial draw, drag down on the outer strand to close or the inner strand to open. She grips the chain, pulls, releases and takes a second grip for longer pulls. [Watch the curtain action](docs/world/curtain-chain.mp4).

The wall plate beside the headboard has two rockers. The sun controls the ceiling lights. Press **L** to cycle Auto, On and Off. The snowflake and the unit above the door both toggle the air conditioner. Its display shows a fixed 23 °C setting. The flap opens and oscillates, and airflow gently stirs the curtains. The window and room lighting follow the computer's local clock offline, using a simulated spring day. [Watch the lighting and AC preview](docs/world/bedroom-lights.mp4).

All 12 rail outfits have animated changes. Starting in **Original**, choose [Kitten tee](docs/world/kitten.mp4) or [Mint floral](docs/world/dress-change.mp4) to watch LIYA brace the hem, pull down the zipper and slip out of each sleeve. Select **Original** again to see her put the sweater on and zip it up. [Watch the zipper in both directions](docs/world/sweater-zip.mp4).

LIYA gathers the old garment, sets it on the ottoman and turns toward the selected hanger. Her approach and return footsteps depend on the hanger's location. Click the ottoman to select the previous outfit. **Enter** finishes early and **Esc** restores the previous outfit. Selecting a different outfit interrupts the current change.

The last matching set chosen in **Rack** stays in place during the change. The default is **Lavender daisy**. LIYA keeps her shorts on between tops. She steps out of them before switching to a dress, swimsuit or cabinet set and retrieves them when changing back to a top. Switching between cabinet colors updates the selected print directly. Cloth motion follows the hands, elbows, head and legs with procedural folds and a separate moving hem.

Press **Space** in the wardrobe to [jump in place](docs/world/wardrobe-jump.mp4) in any outfit. LIYA plants both feet before jumping and lands on the same spot. Holding Space triggers one jump.

[Compare the four shirt hems](docs/world/shirt-hems.mp4) at normal speed and in a half-speed replay. The bunny hoodie, kitten tee and sailor blouse follow the same jump as the original pink sweater. The fitted hoodie band moves less than the loose jersey hem.

The fabric follows LIYA's movement on each side of the torso. [Watch the shoulder fit during jumps and turns](docs/world/wardrobe-fit.mp4) in Sky ruffles, Mint floral, Midnight and Coral swimsuit.

Open **Wardrobe → Rack** and click either [cabinet door](docs/world/cabinet-doors.mp4) or **Open doors** to see the [seven satin sets](docs/world/satin-rack.mp4). In **Walk**, click the cabinet to open it directly. Click either hanging piece or a color swatch to try on the pair. **Close doors** hides the rack. **Back** or **Esc** closes the doors and returns to the mirror. Choosing an outfit also closes the doors. Each set is worn on its own and returns to its hanger when you choose a dress.

Open **Wardrobe → Shoes** or click the two lower shelves below the left cabinet to [see the six pairs](docs/world/shoe-shelves.png). Click either shoe or choose a name to [try on a pair](docs/world/shoe-fits.png). Drag to [inspect the left and right shoes from above](docs/world/shoe-sides.png) and scroll to zoom. **View shelves** returns to the cabinet. **Original sandals** restores her starting pair. **Back** or **Esc** returns to the mirror with the selection still on. Try **Walk as LIYA → Feet** to [see the shoes in motion](docs/world/shoe-walk.mp4). The fitting is immediate. She wears the same pair with other outfits and leaves it beside the sofa when lying down to read. Rebuild the models with `blender --background --factory-startup --python-exit-code 1 --python tools/shoe_shelves.py` and reimport in Godot.

Press **Twirl 360°** in Honey knit, Mint floral, Lilac check, Sky ruffles, Strawberry, Midnight or Ivory lace. Drag during the turn to take over when her foot lands. **Turn around** still makes a half-turn. [Compare six skirt styles](docs/world/dress-turns.mp4) or [watch Ivory lace from two angles](docs/world/ivory-twirl.mp4).

Select **Walk as LIYA** to steer her in the selected outfit. **W/S** moves forward or backward, **A/D** turns, **Shift + A/D** sidesteps and **Space** jumps. Adjust **Walk speed** from 0.40× to 1.80×. Choose **Walk to sofa** for a guided approach. Steer to interrupt the walk. Selecting **Walk as LIYA** while seated lets her stand up and continue from the sofa.

Walk toward the closed dressing room door and LIYA will stop, reach into the brass pull and slide it open. Keep holding **W** to walk through after she releases it. **E** near the opening, a click on the doorway or **Sliding door** asks her to open or close it from either room. **Walk to sofa** includes the same action. In the independent **Walk** camera, you operate the door directly. [Watch LIYA open and close the door](docs/world/liya-door.mp4).

Use **Camera** or **V** to change views without interrupting a walk. **0** selects Auto, **1** Follow, **2** First person, **3** Front, **4** Side, **5** Orbit, **6** Overhead, **7** Face, **8** Hands and **9** Feet. Drag to look around and scroll to zoom. In first person, dragging turns LIYA. **R** restores Auto during direct control. [Watch all ten camera modes](docs/world/liya-walk.mp4).

Watch [LIYA walk, turn and stop in two outfits](docs/world/liya-turn-stop.mp4). Her hands follow opposite footsteps, with separate elbow bends, wrist motion and finger curls. She can [brush a skirt while the other hand swings](docs/world/liya-steps.mp4). Each palm and finger can press the fabric locally on all seven dresses.

Release **W** or **S** to let her finish the step. She can settle with one foot ahead and shifts her weight before turning. **Auto** holds the camera angle during an in-place turn and follows her again as she walks.

Her stride changes with speed and direction. Watch her [shift her weight from heel to toe and turn to sit on the sofa](docs/world/liya-stride.mp4). Press **4** for a side view or **9** to follow her feet. Her sandals sound softer on the rug.

**Walk** switches to the independent room camera. Returning to **Wardrobe** recalls your last choice for this session. LIYA uses the reviewed local Free3 model. The wearable versions are fitted separately from the hanging garments. Rebuild them with `blender --background --factory-startup --python-exit-code 1 --python tools/outfits.py` and reimport in Godot.

Choose **Liya** to watch her take the diary and pen from the top pink drawer, write a [short entry](docs/world/writing.mp4), then close the book, return both items and push the drawer shut. Choose **Hand view** for a close-up, drag to orbit and scroll to zoom. **Put away** ends the activity early. Once she finishes, **Replay** starts from the closed drawer. **My diary** opens your own pages. LIYA’s demonstration uses separate paper and leaves your writing untouched.

Choose **Walk** or press **Esc** to explore while she writes. Left-drag to look around, use **WASD** to move and scroll to zoom. **C** switches to an outside view of the flat white roof. **R** returns to the starting view. The room runs offline without starting the companion server.

The [small sliding door](docs/world/pocket-door.mp4) beside the framed picture to the right of the main entrance leads to the [walk-in dressing room](docs/world/dressing-room.mp4). Click the slider or center it in **Walk** and press **E**. Walk through using **WASD**. Click the open doorway to close it from either side. Inside the dressing room, **E** always controls the slider. The main entrance still ends at the threshold.

Select **Bunny hoodie** in the wardrobe. **Lower hood** lets LIYA’s hair fall down her back. **Raise hood** tucks it inside the cream fleece trim, leaving her bangs visible. [Watch the hood from all sides](docs/world/bunny-hoodie.mp4).

The wardrobe has twelve rail positions (the original pink sweater, a periwinkle bunny hoodie, ginger-kitten tee, sailor blouse, mint floral sundress, lilac gingham dress, ivory lace-and-tulle wedding gown, sky-blue ruffled bathing dress, coral swimsuit, strawberry-milk pinafore dress, midnight starry velvet dress and honey-butter cable-knit sweater dress) with individual swiveling beechwood hangers. The full-length mirror reflects the scene as you move. The independent room camera uses a first-person view. To start facing the open dressing room, run `.local\venv\Scripts\python.exe -m tools.launch_bedroom --writing --dressing-preview` from the project root.

The walking view faces the oak desk beside the sofa. Select **Liya** to return to her writing view. Selecting **Chair** or **Desk** gives LIYA time to put everything away before the view switches and the chair settings return. With the chair free in **Walk**, right-drag the chair to roll it across the floor, or click it to swivel between the desk and the room. Click a drawer front to slide it open or closed. If the chair or the player is blocking a drawer, move aside.

Once LIYA has put the stationery away, open the desk’s top pink drawer in **Walk**. Click the diary to type or the matching pen to draw. Click either page to work on it. The diary has **50 individual pages** in 25 spreads. Use the side arrows, **Page Up / Page Down** or the menu at the top to turn pages. **Esc** or **Close** returns to the previous view.

- **Type** uses the installed Ink Free handwriting font when available. A swatch sets the text color for the active page. Each page has a fixed number of ruled lines. Move to the next page when full.
- **Pen** draws in four colors. **Eraser** removes entire strokes. **Undo** and **Redo** apply to the selected page and tool. The date appears with the first entry.
- **Launch.cmd** runs a local diary service that saves automatically under your Windows account. **Ctrl+S** requests an immediate save. Check the status at the top. Starting Godot directly without the launcher gives a session-only notebook. Diary pages are separate from Desk Notes and chat.

[Watch the diary](docs/world/diary.mp4) · [Watch the drawer open](docs/world/stationery.mp4) · [Blender model](.local/world/Stationery.blend) · [Blender build script](tools/stationery.py)

Select **Desk** or click the monitor in **Walk**. Choose **Liya at PC** if the desk is empty. When LIYA walks to the desk, she sits, swivels into place and starts using the computer. **Watch Liya** replays a short [mouse and typing demo](docs/world/liya-pc.mp4). Choose **Take over**, type or left-click to end the demo and restore your note and wallpaper. Cycle through **Hands**, **Screen** and **Wide** to change the view.

Type a short note or click the keycaps. Move over the curved display to guide the paw cursor. Click **Home** to hide the note or **Wallpaper** to change the picture. The clock uses local system time. Desk notes stay in memory until you close the room. Right-drag to orbit, scroll to zoom and press **Esc** to return to Walk. **Desk only** hides the chair and restores its previous settings.

[Watch the computer tour](docs/world/computer.mp4) · [Open the Blender model](.local/world/Computer.blend) · [Wallpaper and art prompts](docs/world/wall-art.md)

Select **Chair** to [see LIYA change posture and adjust the chair](docs/world/seating.mp4). If the chair is empty, choose **Seat Liya**. Try **Upright**, **Relax**, **Forward**, **Cross ankles**, **Side sit** or **Stretch**. Each starts with a suggested lean and backrest angle. Adjust **Lean** and **Spacing** to fine-tune her posture. **Hands** cycles through automatic placement, lap, armrests and one hand on each. **Mirror** swaps the leading leg and the supporting hand in asymmetrical poses. When the backrest reaches 120°, [LIYA folds her hands over her stomach](docs/world/chair-arms.mp4). She can still reach the switches. Your hand setting returns when the backrest comes up to 115°.

Use **WASD** to roll and **Q / E** to swivel. Drag the sliders for swivel, recline (100°–160°), seat height and armrest height. LIYA reaches for the controls before the chair adjusts. Nearby furniture can limit travel. In the starting view, hold **S** briefly to roll away from the desk. **Seat view** follows the seat, **Inspect** resumes the orbit camera and **Empty seat** gives you direct control. **Reset** or **R** restores the starting chair position and posture.

[Watch the chair in motion](docs/world/chair.mp4) · [Watch the corner tour](docs/world/corner.mp4) · [Open the Blender file](.local/world/Gaming_Corner.blend)

Click the glass in **Walk** to slide the window open or shut. Click either rose linen curtain to draw both panels or pull them back. The brass rings carry the folds along the rod, and the open window stirs the hems. The indoor daylight and the shadow of the window frame respond as you do. The outside view is an original painted panorama with drifting petals. [Curtain fabric and movement](docs/world/drapes.mp4) · [Bedroom tour](docs/world/walls.mp4) · [See the artwork and prompts](docs/world/wall-art.md)

Select **Bed**, **Blanket**, **Sofa** or **Chair** at the top left to test the furniture. **Walk** restores the room camera. **F1** hides or restores the controls. Drag on the background to orbit a piece of furniture, and scroll to zoom.

- **Bed** guides LIYA to the open space by the pillow. She sits, slips out of her shoes and slides her feet under the blanket. The fabric lifts around her legs and settles in place. Choose **Back**, **Left side**, **Right side**, **Stomach**, **Curl up** or **Stretch** and adjust **Knees**. **Sleep** or **Space** closes her eyes. **Wake** leaves her lying down. **Get up** returns her to her feet.
- Select **Walk as LIYA** from bed to stand and take control at the bedside. She slides her legs out without pulling the blanket down. Select **Bed** to walk back and lie down.
- Move **Duvet** to ask LIYA to adjust the cover. She turns onto her back to reach the edge with both hands, then returns to the chosen pose. At zero the cover rests at the foot of the bed. The separate **Blanket** view retains your manual arrangement.

- **Blanket (B)** — Left-drag across the mattress to move fabric. Right-drag to raise it, or scroll while holding either button to adjust height. **Grip size** controls the area affected by the next grab. **Pull back** gathers the cover toward the foot of the bed. Enable **Keep lifted** before releasing to hold one or more raised folds. **Lower** releases the lifts. **Undo** or **Ctrl+Z** steps back through up to 16 edits. **Reset** restores the original Blender drape. Right-drag on the pillow to lift or compress it.
- **LIYA on the sofa** — Choose an outfit in **Wardrobe**, then select **Sofa**. You can queue this while she changes. **Enter** finishes dressing early and **Esc** cancels the change and the queued walk. LIYA opens the sliding door. She walks from the mirror around the bed, turns and sits in the selected outfit. Set **Walk speed** between **0.40×** and **1.80×** before she leaves or adjust it mid-stride. She slows for the final turn. The slider leaves the dressing and sitting speeds unchanged. You can also click the sofa in **Walk**. **Space** toggles standing and sitting, **A/D** shifts her weight and **W/S** adjusts her posture. Drag to orbit. [Watch the walk from the wardrobe and the seated movements](docs/world/liya-dress-sofa.mp4).
- **Reading on the sofa** — Select **Sofa → Read** to have LIYA sit, leave her slippers on the floor and turn onto her elbows with a book. She looks up from the pages occasionally. Drag to orbit in the Auto view. **Sit up** returns her to a seated position and **Space** makes her stand. The book uses a sample spread and never opens your diary. [Watch the reading pose and return to sitting](docs/world/liya-reading.mp4).
- **First-person sofa (F)** — Click a seat in the sofa panel or use **Sit down**. Press **A/D** to shift and **W/S** to lean forward or recline, or use the sliders. Drag to look around. **Inspect** shows the loaded cushions from outside and **Seat view** returns to first person. Press **Space** to sit or stand. You can also right-drag across the seat or back cushions to test pressure.
- **Esc** cancels a grab, stands up or returns to walking. **R** resets the current view. Furniture edits last for this session. The blanket uses a deformable grid over the baked cloth and stays on the bed.

[Watch the controls in use](docs/world/furniture.mp4) · [Sofa close-up](docs/world/sofa.mp4) · [Sofa in Blender](.local/world/Sofa.blend) · [Bed walkthrough](docs/world/bedroom.mp4) · [Room in Blender](.local/world/Bedroom.blend) · [Bed in Blender](.local/world/Bed.blend)

To rebuild the bed with Blender 4.5, run `blender --background --factory-startup --python-exit-code 1 --python tools/bed_linen.py` from the project root. It runs `tools/bed_drape.py` if the cloth cache is missing or stale, saves the editable bed in `.local/world/` and exports `desktop/bed.glb`. Use the same command with `tools/sofa.py` for the sofa, `tools/gaming_corner.py` for the desk and chair, `tools/computer.py` for the PC, monitor, keyboard, mouse and mat, `tools/bedroom.py` for the room, window, curtains and framed art, or `tools/dressing_room.py` for the [dressing room](.local/world/Dressing.blend), or `tools/garments.py` for the [hanging garments](.local/world/Garments.blend). Reimport the project in Godot after rebuilding.

Open **Character Lab.cmd** separately to inspect LIYA and replay the greeting and two-handed pickup.
[Watch the movement test](docs/world/lab-actions.mp4) · [Lab controls, measurements and limitations](docs/world/character-lab.md)

## Historical residence build

The following notes, recordings, commands and controls describe the retired build. The bedroom replaces it as the project entry point.

[Scene review, measurements and controls](docs/overhaul/README.md)
· [Downloaded avatar preview](.local/free3-preview.mp4)

Earlier anime build · [Continuous gameplay](docs/overhaul/iris.mp4)
· [Turns and close-up](docs/overhaul/iris-turns.mp4)
· [Greeting](docs/overhaul/hello.mp4)
· [Stairs](docs/overhaul/iris-stairs.mp4)

**FREE 3 by AnimeFreak** opens by default using the reviewed local copy. Use **V** to change colors. Press **F8** in the running scene to switch to the locally installed Ara model and back.

Double-click **Launch.cmd** in this folder under your usual Windows account.
It starts Python and Godot together. Close the game to stop both. No AI request
is made until you submit a message. CLI discovery does not confirm account access.

![FREE 3 in the salon](.local/free3-0.png)

| Key | Action |
|---|---|
| Enter | Focus chat, then send text to Antigravity |
| C | Switch between cinematic follow and first-person |
| WASD and mouse | Walk and look in first-person |
| G or click Liya | Wave |
| 1 through 6 | Tea, garden, kitchen, sofa, reading nook, desk |
| E | Slide the garden door |
| Q | Toggle 60 FPS with shadows or 30 FPS without sun shadows |
| F1 | Show or hide controls |
| Esc | Cancel chat and release mouse |

Use non-sensitive chat only. The official CLI may retain session data. Local notes
are separate. Close the game before using the single-writer note console.

## Developer commands
Run in PowerShell from this directory under your Windows profile.

~~~powershell
.local\venv\Scripts\python -m tools.launch
.local\venv\Scripts\python -m unittest discover -s tests -v
.local\godot\Godot_v4.8-stable_win64_console.exe --headless --path desktop --fixed-fps 60 -- --routes
.local\venv\Scripts\python -m tools.console
~~~

See [engineering report and rebuild notes](docs/milestone.md),
[original specification](docs/spec.md), [current request](docs/milestone-request.md),
[architecture](docs/engineering.md), [protocol](shared/protocol.md)
and [asset terms](assets/manifest.md). Local tools and avatar binaries are excluded from Git.
