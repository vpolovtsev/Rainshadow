# Patrol cars and crew

**[FICTIONAL]** Rainshadow · 90 · Motor pool · Role 13

[Compare the cars in 4K](atlas/patrols.html) · [Play the stereo film](atlas/patrols/round.mp4) · [Art, recordings and credit record](../reference/patrol/SOURCES.txt)

## Try the cars

At deployment open **F4** and press **Left** three times from the first rifle section. Choose **1–4**. Use **Space** to pause, drag to orbit, the wheel to zoom and **F3** to put away the controls.

| Keys | View |
| --- | --- |
| **V**, then **H** | Drive through the bend, slow for the first burst, swing across the roof and fire again. H follows the turning head. H again returns to the previous orbit. |
| **W**, **C**, **R**, **R** | Check the windscreen, driver, side window and view from the passenger seat. Drag inside the cab. Try this in rain. |
| **Y**, then **R** | Follow a wheel, then move to the next one. Use **D** to build up wear. |
| **L**, then **R** | Move between headlamps and rear lights. |
| **D** four times | Lose the car. Try the last step partway through a turn. **R** repeats the same loss. **C** looks inside. A further **D** resets the car. |

For a different hit, open **F8** at deployment. Place a patrol, hold the field and aim a Sandbox shot with **F**. Try the visible rubber first, then the side panel. Shift-click to queue an edit while held. Use **Period** to advance by a step. The [Sandbox notes](SANDBOX.md) cover the selection and impact controls. A normal encounter also follows the moving roof. The display waits for a visible source and uses the posed muzzle for the flash, light, sound and trace. The match resolves contact separately.

## What to compare

| Key | Body | Exterior | Body triangles | One road wheel |
| --- | --- | --- | ---: | ---: |
| 130 | M-ATV | Projecting wings, wide steps, five roof panes and upright spare | 144,326 | 16,897 |
| 131 | CSK-181 Mengshi | Split digital paint, low remote head and small optics box | 125,984 | 15,755 |
| 132 | GAZ Tigr | Wide rear doors, low roof ring and a boxed instrument panel | 137,470 | 15,822 |
| 133 | Toofan | Tall hull, folded shields, side rail and recessed side glazing | 183,610 | 16,794 |

The counts describe the authored GLBs before import. Additional draws include the driver, instruments and some loose gear. The four earlier patrols reused utility and cargo bodies. The gallery keeps the earlier silhouettes at the same road positions, camera angles and ranges. The other views show the new version. The roof stations draw on M2, QJC88A, NSV and DShK meshes. The Mengshi is the one car with a remote head. The other three carry an extra person in the ring. These are visual interpretations of selected configurations. The [balance editor](BALANCE.md) still controls the roster. No price, damage rating or detection parameter was inferred from the art.

### From the passenger seat

The Carnegie Mellon recordings 79_76 and 80_38 are standing driving mimes. The new gesture track carries the upper body and reach into a seated pose. The two arms solve against the turning wheel independently so hands follow the steering even when a road bump shifts the spine. The knees and seat placement are authored. The lookout blends two looking-around performances, 77_04 and 139_03. The head moves against the turning body and the hands stay on the grips. The two loops have 1,471 and 825 samples at 60 Hz. The driver checks cover 16,512 poses and 1,213,824 glove points across the 16 wheeled vehicles. The largest measured gap at the wheel in this run was 4.234 mm in model space. These four performances came from the [CMU motion capture database](https://mocap.cs.cmu.edu/).

The driver work also applies to signal, recovery and rocket vehicles. A close passenger camera lifts exposure by one stop. It returns to the street setting when the viewer leaves the cab. The large dials respond to animated motion. Fuel and temperature are decorative. Door liners cover markings that belong outside.

### Wrecks

Each patrol has its own tyre shape, damage sheets, dent surfaces and clearance around the turning roof. The clearance bake samples 180 bearings against the fixed deck and a second time with the packs in place. A loss carries the last turn rate, pitch and recoil into the drop. A 120 Hz solver follows the slope and evolving clearance, with a brief rebound and a knock on contact. Moving the clock from paused to running must open the audio bus before the first step. The film cases check that first blast.

The 22 bracketed groups include mirrors, flaps, cans, steps and racks. A local strike is transformed back from the moving part. The game ranks nearby brackets by distance and leverage, detaches at least two and leaves the least stressed group on the bent body. The other groups can stay or come off. This is a constrained debris simulation. The fracture boundaries are prepared in advance. A replay uses the original input and seed. Try a different impact point, heading, road slope or vehicle to change the outcome.

### Sound

The approach and pass in [Peter Shinn’s M-ATV recording](https://www.dvidshub.net/video/90450/matv-b-roll) supply the low and high motor loops. The mixer blends and pitches them with movement and distance. Three short reports and their outdoor tails were cut from [Nathaniel Delgado’s range footage](https://www.dvidshub.net/video/926492/m2a1-range-b-roll). These sources are shared by all four patrols. The stereo film uses the player mix, including the road, weather, reports and roof contact.

## Rebuild and check

1. Start with the [input list and SHA-256 values](../reference/patrol/SOURCES.txt). Keep the downloaded art in `reference/column/models`, photographs and the two video remuxes in `reference/patrol/original`, and ASF/AMC files in `reference/people/original`. The two lookout takes use identical ASF skeleton data. The player ships the credit sheet in `credits/patrol.txt`. Original footage and source meshes remain outside the player.
2. In the project’s Python art environment run `pipeline/column/patrolwheel.py`, then `pipeline/column/patrols.py`. Use the final bake for exports. Run `pipeline/column/joinery.py 130 131 132 133` for the pane rays and connected mesh checks. It uses Embree through embreex. `coach.py`, `mrap.py`, `motorpool.py`, `toofan.py` and `cupolas.py` contain the exterior fits. Keep the axis and pivot records in `code/column/traverse.gd` aligned.
3. Run `pipeline/column/dials.py`, `pipeline/people/motorists.py` and `pipeline/atmos/patrol.py`. Import once in headless Godot. Run the column scripts with `--headless --path . --script res://pipeline/column/NAME.gd`. Use `-- 130 131 132 133` for `tyre_skin`, `breakup` and `panels`. The breakup bake includes the roof clearance table. Run `anchors`, `metal_streams` and `picking` without the filter. Copy the four updated `body13?.res` and the complete `anchors.res` from `.work/panels42/shaped` to `assets/units/column/shaped`. Keep the matching paint bank and salvage files.
4. Extract the four role 13 cards with `pipeline/cards/extract.gd`. Prepare and render with `prepare.py` and Blender’s `studio.py` for `unit-0-13` through `unit-3-13`. Run `atlas.py` with all 73 full-size stills present and sync the four full-size copies to `design/studies`. Atlas slots 13, 29, 45 and 61 change.
5. Test with `python -B tests/check.py --replay source --only drivers traverse bodywork lamps tyres showers wreckage patrols patrol-report patrols-film`. The checks exercise both gloves, passenger camera sight lines, pane IDs, bracket releases, lamps, tyres, replay and three Sandbox edits per car. Use `Build.cmd` to export the player. The full suite uses `tests/check.py --release --replay player`.
6. The packaged inspections are `patrols-2160`, `patrol-report-2160` and `patrols-film` in `pipeline/inspect_player.py`. Use `pipeline/atmos/patrol_proofs.py` with `prior`, `current` and `street` and the corresponding capture folder. Keep the original baseline images. Assemble the film with `pipeline/atmos/field_reel.py patrols captures/release90-patrols-film --out design/atlas/patrols/round.mp4`. The 13 cuts have 1,051 player frames at 30 fps. Run `tests/content.py` with the local archive or add `--source-only` for a checkout.
