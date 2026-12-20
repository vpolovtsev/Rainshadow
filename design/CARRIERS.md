# Rocket trucks

**[FICTIONAL]** Rainshadow · 88 · Ground vehicles · Role 14

[Open the comparison](atlas/carriers.html) · [Play the stereo reel](atlas/carriers/rise.mp4) · [Sources, authors and changes](../reference/carriers/SOURCES.txt)

## Inside the game

At deployment choose **F4**. From the first rifle section press **Left** twice. Use **1–4** to switch forces. The road exercise keeps all four models on the same course.

| Keys | What to look for |
| --- | --- |
| **V** | Stop on the road. Lift from the bed, turn towards the first pair of cues, turn again and fold. |
| **H** during the exercise, then **R** | Follow both hydraulic pins, the front openings and the rear row. **H** restores the previous orbit. |
| **W**, **C**, **R**, **R** | Inspect the glass, driver, side window and view from the other seat. Try a small drag inside the cab. |
| **Y** then **R** | Compare the hubs, shoulder blocks and steering. The second pair on the eight-wheeler follows a shallower arc. |
| **L** then **R** | Switch from the front lamps to the rear cluster. |
| **D** four times | Lose the truck. Try this with the rack part way up, and then again on a moving truck. |
| **R** after loss | Replay from the original pose. A paused replay stays at the first frame until **Space**. **C** looks into the cab. |
| **F3**, **Space**, **F7** | Hide controls, pause or resume, and switch night vision. The film uses ordinary night lighting. |

In **F8** choose Units and the rocket group. Select the placed truck with **V**. Press **F** and hover over the ground. **Shift-click** queues the source on a held scene. Add **Ctrl** to edit the ground under other objects. **Period** advances one frame and **K** resumes the field clock. The impact and the animated source have separate clocks. The edit is immediate, even while the truck is still turning.

## What changed

| Subject | Exterior and running gear | Inside |
| --- | --- | --- |
| M142 HIMARS | Edited DeadLink cab and locker surfaces, six-port box, plated hubs, short bumper and two step wells | Narrow panes, recessed board and three-spoke wheel |
| PHL-03 | Original wide cab, two banks, two steering axles, green paint blocks and an ochre replacement drum | Raised four-gauge panel, indicator strip and a broad padded boss |
| BM-21 Grad | Edited LM3D bonnet, frame, cab and glass, forty open ends, spare wheel and weathered flanges | Green stamped surround, five dials and a thin four-spoke wheel |
| Fajr-5 | Original white cab, long side lockers, four tubes and bright ventilated dishes | Three gauges, rocker switches, black brow and two-spoke wheel |

The hero models and the four production images use the same artwork. The original M142 and BM-21 files carry Creative Commons Attribution 4.0 credits. See the [supplier record](../reference/carriers/SOURCES.txt) for the creators, the mirror links, the extent of the edits and the 15 source hashes. The two other bodies were modeled from photographs. The [Mercedes-Benz NG interior](https://commons.wikimedia.org/wiki/File:Mercedes-Benz_NG_Fahrerplatz.jpg) informed the white cab. The dashboard layout, supports, proportions and seat fit are visual interpretations. The crew reuse the existing driver skeleton, steering and glove constraints.

One local coordinate system per moving piece serves the camera, paint, reflections and Sandbox cursor. An intact tyre gives the cursor its exact indexed triangles. The contact patch and sidewall deformation are applied later in the shader, so a click at their extreme edge can differ slightly. New cabs keep the original number of hand constraints while allowing independent steering rims. Traces from both seats check the 16 gauge centres against the dash and the body. Gloved hands and spokes can still move in front of a dial.

### Light and smoke

Compare [Bernardo Fuller's daylight footage near 1m32s](https://www.dvidshub.net/video/671005/live-fire-m142-himars-high-mobility-artillery-rocket-system) with [Stephen Wright's night footage](https://www.dvidshub.net/video/698988/himars-night-live-fire). The first light sits low on the ground behind the truck. The second moves ahead of the raised end and dies away before the cloud clears. Two edited sound cues come from the night recording. None of the reference video is composited over the game.

Each opening has a shared front and rear identifier. A short inner glow cools into a dark opening and spent covers remain off until the next display load. Both flash origins follow the current animated frame. After release the smoke stays in the world. The four close effects share a pool. Wider views, crowded scenes and reduced settings use less expensive particles and cloud sheets. Rain cuts the dry soil component. At night the lamps illuminate the road, trees and surrounding façades. The fire and wind are art-directed. No projectile guidance or change to damage resolution is involved.

### Losing a vehicle

The last paint contact and current extension control how much of the slide remains trapped. The joint carries the last turn rate and lift velocity into a damped fall. The lever is derived from the posed art, and a short angular solve finds the point where the pinned eyes meet the remaining extension. The bed then rebounds against that stop. The first impact emits a metal knock above the deck. Reusing the track contact sounds here avoids adding road dust at a point in mid-air.

The joint advances in fixed steps independently of display rate. Skipping to a cold wreck suppresses the sound. Replaying restores the original steering, cabin pose, rack and tyre phases. A folded load stays on its support. The rack remains attached. The constraint estimates a stop from the visible geometry and does not solve material stress. Individual lockers and panels, the split tread and the separate rolling hoop have their own releases. This work changes presentation only. See [Balance](BALANCE.md) for editable gameplay values.

## Reproduce the review

The comparison holds the camera, road, time and faction constant. The early set comes from the last exterior before the rebuild, with the registration camera added. For the matching present-day views and the 32-second film, use the exported player on the secondary-display inspection host. Keep the normal display free. Run these separately from the project root after exporting. The inspections write under `captures`. Choose unused capture names.

```powershell
python -B pipeline/inspect_player.py carriers-2160 --name proof88-carriers-2160 --timeout 1360
python -B pipeline/inspect_player.py road-report-2160 --name proof88-road-report-2160 --timeout 870
python -B pipeline/inspect_player.py carriers-film --name film88-carriers-film --timeout 1100
python -B pipeline/atmos/field_reel.py carriers captures/film88-carriers-film --quality 19.75
python -B pipeline/atmos/road_proofs.py prior captures/before88-carriers-pair
python -B pipeline/atmos/road_proofs.py current captures/proof88-carriers-2160
python -B pipeline/atmos/road_proofs.py street captures/proof88-road-report-2160
```

The first two captures supply the 4K stills. The original registration frames are local. The 100 full frames, stereo movie and [offline viewer](atlas/carriers.html) are in Git. The film uses ten direct game takes at 30 frames per second. The reference clips and superseded body meshes are never required to play it. The film assembly checks 13 frame anchors per cut and correlates each encoded channel with the engine recording. The new gallery shows four old and new angles per vehicle and two time comparisons per vehicle. The **Wreck** pair compares release and rest on the same truck. **Wet road** uses one Sandbox click.

## Working files

The following steps apply to artists rebuilding assets from the local source archive. A checkout already contains the baked game assets.

1. Use the column tool environment with Python 3.11, NumPy, SciPy, Pillow, trimesh, manifold3d, fast-simplification, meshoptimizer and Embree. Run `pipeline/column/carriers.py` for final exterior shading and `pipeline/column/roadwheels.py` for the unique rolling meshes. The optional `--quick` on carriers reduces the number of shading samples. The four suffixes are 140–143. `specialists.py` no longer owns them. Do a headless Godot import.
2. Run the following scripts through the local Godot console with `--headless --path . --script res://pipeline/column/NAME.gd`. Use `-- 140 141 142 143` on `tyre_skin`, `breakup` and `panels`. Then run `anchors`, `metal_streams` and `picking` without a filter. The first makes the complete anchor bank. Copy the four `body14?.res` files and `anchors.res` from `.work/panels42/shaped` into `assets/units/column/shaped` after checking the bake. Keep the matching `paint.bin`, salvage resources and metal streams.
3. `pipeline/atmos/liftoff.py` checks the movie hash before preparing two mono game cues. Reimport. For the production tiles run `pipeline/cards/extract.gd`, `prepare.py`, and Blender with `studio.py` on `unit-0-14`, `unit-1-14`, `unit-2-14` and `unit-3-14`. Use the full stills collection for `atlas.py`. Preserve the full-sized copies under `design/studies`. Only slots 14, 30, 46 and 62 changed.
4. Check `tests/traverse.gd`, `tests/tyres.gd`, `tests/drivers.gd`, `tests/lamps.gd` and `tests/showers.gd`. They exercise the moving sections, 62 port labels, 120 paired drops, light and glazing masks, contact surfaces, steering and camera positions. The additional replays in `tests/check.py` are `carriers`, `carriers-film` and `road-report`. Headless checks cover state and input. Use the rendered views to check appearance.

If geometry changes, keep the hood, deck, face labels and pivots in the same rest space. The relevant files are `pipeline/column/{forward,motor,roadstudies,transfer,roadwheels}.py`, `code/column/{launcher,rack_loss,ride,dashboard}.gd`, `code/atmos/liftoff.gd` and the two shaders `backwash` and `ribbon`.
