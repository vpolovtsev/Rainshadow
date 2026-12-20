# Tracked vehicles

**[FICTIONAL]** Rainshadow uses identifiable exterior art with game motion, wear, damage, visibility and effects. Named equipment has variant differences. The fits, colors and stowage are interpretations. The models supply no combat ratings. Change those independently in the [balance editor](BALANCE.md).

[Open the interactive study](atlas/fleet.html) · [Play the stereo film](atlas/fleet/turrets.mp4) · [Models, textures, recordings and photo credits](../reference/fleet/SOURCES.txt)

## At the controls

Open **F4** at deployment, pick the tank and switch forces with **1–4**. Drag to orbit and roll the wheel for distance. **F3** hides the controls. Try a low angle near the front corner and leave some room for the barrel.

| Key | In the viewer |
| --- | --- |
| **V** | Turn, fire from rest, accelerate and fire while moving. Press again for a driving pass. |
| **Space** | Hold or resume the action. The orbit still works while held. |
| **H** | Follow the gun at the hinge. The camera stays with the turret during recoil. H again returns to the previous orbit. |
| **Y** | Follow the guide wheel. Press again to return to the whole body. |
| **R** | Step along a track to the drive, then around the other side. Outside a detail view, restart the action. |
| **D** | Advance damage through three strikes, a wreck and a fresh model. Let time run to see pieces fall. A held wreck goes directly to rest. |
| **C** | Follow a strike. Use **R** here to cycle the marks. |

Once the wreck appears, H cycles through [three loss outcomes](LOSS.md). C moves in above the ring and R repeats the same event. Compare the exposed lower body, cast base and [interior variants](atlas/loss.html).

Use Y on the wreck for the [broken track](LINKS.md). U changes the break and R repeats the release. Use Y and R before damage to choose which wheel to mark. [Compare closed and split runs](atlas/links.html#comparison).

In **F8**, select a tank before choosing **F**. Move the pointer over the field. The turret turns with a little lag and comes to rest independently of the suspension. **Shift-click** holds the contact, **period** advances a frame and **K** resumes. Click at a different point with another vehicle selected to mark a moving part. The editor applies a shot at the click. A tank still turning can finish its visual response later. Rapid edits can replace an outstanding turn.

![M1A2 in the player](atlas/fleet/20-new.webp)

## What changed

| Subject | Geometry and surface work | Close view |
| --- | --- | --- |
| M1A2 SEP | Started from Calvin Parsons’ SEPv2 artwork. Restored the turret to center, split the skirts and running gear, rebuilt the deck fittings and used Ajay Kumar’s M2 model in the roof station. | [Roof](atlas/fleet/20-roof.webp) |
| Type 99A | Retained the lower structure of Risama’s T98. Shaped a stepped upper body and front wedges, added a roof station based on Nth Engine’s QJC88A and projected the digital pattern over the seams. | [Side](atlas/fleet/21-sun.webp) |
| T-90A | Separated the welded islands in alexxx_xarchenko’s T-90, built the wheel pairs, defined the glass and added soft stowage. The log wraps a bark scan and has a different photographed face at each end. | [Drive and straps](atlas/fleet/22-drive.webp) |
| Karrar | Reworked jorasketch’s T-72 lower body, replacing the dome and canopy with a faceted turret, a separate station using hensyu_leader’s model, a rear rack, skirts and two sets of slats. | [Rear](atlas/fleet/23-back.webp) |

The [source record](../reference/fleet/SOURCES.txt) pairs each model with the original artist, the changes, the photographs and the recordings. The models are CC BY 4.0. The Poly Haven and ambientCG textures are CC0. The Windows build copies the record to `player/credits/fleet.txt`. The original downloads stay in the local art library. The project contains the cooked artwork and the authoring code.

## Motion and damage

Each tank has a lower body, a turning upper assembly and a moving barrel. `code/column/traverse.gd` holds the art pivots. The pitch changes around the hinge. Recoil translates the barrel along its own local axis. The effect records the end position before recoil. Suspension and track positions keep their own time.

The imported mesh remains on an undrawn frame. The visible children share material groups, level-of-detail index buffers and shadow geometry across vehicles. The ray scene follows those rigid transforms. Close damage replaces each section of the shell using the same material order. Pick rays are transformed into each section’s original coordinates, then the closest visible contact wins. A mark stays on one moving section. Loose plates start at the current position of their attachment when the crew loses the vehicle.

A short, bright event in [Ryan Smith’s clip](https://www.dvidshub.net/video/921072/m1a2-firing-downrange) and the rolling dry trail in [Jacob Nunnenkamp’s footage](https://www.dvidshub.net/video/883259/m1a2-sepv3-abrams-main-battle-tank-live-fire-b-roll) guided the effect. The game plays alternating edits of those recordings in 3D. The nearby flash has a separate light. A lower layer samples terrain height, slope, road and weather. Airborne smoke outlasts the light. The track trail spaces larger rolls by distance. The pooled effect has eight flashes and four detailed close clouds. Far views, overflow and the portable setting use simpler effects. The visible direction and timing do not decide a hit or reveal hidden units.

There are limits. The firing study is a repeatable viewer sequence. The smoke uses a changing volume field and particles. The game does not solve fluid dynamics, model internal components or run a rigid body simulation for every link. Secondary fittings move with their parent assembly. The side plates, bags and fittings can come free in groups. Wreck fragments can overlap.

## Rebuilding and checking

Begin with the credited originals under `reference/column/models`, `reference/column/coats` and `reference/fleet/video`. Run from the game root. Use Python 3.11 with NumPy, Pillow, SciPy, trimesh, embreex and imageio-ffmpeg, the local Godot console runtime and Blender 4.5 for the UI cards.

1. Run `python -B pipeline/column/coats.py`, then `python -B pipeline/column/stencils.py` and `python -B pipeline/column/column.py 20 21 22 23`. The art pass computes occlusion, edge weights and finish classes. Keep mipmaps enabled on the four new maps. Run `python -B pipeline/atmos/report.py` for the two tank recordings and the two [artillery recordings](ARTILLERY.md).
2. Import with Godot. Under `pipeline/column` run `panels.gd` and `breakup.gd` with `-- 20 21 22 23`, then `metal_streams.gd`, `anchors.gd` and `picking.gd` without filters. Use `--headless --path . --script res://pipeline/column/<file>` for each script. Publish the four affected `body*.res` and `anchors.res` from `.work/panels42/shaped` to `assets/units/column/shaped`. Keep the shared archive and picking data from the same bake.
3. Refresh the production images with `pipeline/cards/extract.gd`, `pipeline/cards/prepare.py` and Blender’s background `pipeline/cards/studio.py`, filtering each to `unit-0-2 unit-1-2 unit-2-2 unit-3-2`. Review the 400 × 250 renders in `.work/cards/stills`, copy them to the local `design/studies` archive and run `pipeline/cards/atlas.py` with all 73 images available.
4. Run `python -B tests/check.py --replay source --only traverse fleet fleet-film sandbox-720 sandbox-2160 shaders simulation`. These are headless logic tests. For visual review use the [isolated capture setup](HANDOFF.md) with `fleet-2160` and `fleet-film`. Pass the film folder to `python -B pipeline/atmos/field_reel.py fleet <folder> --quality 19`. The encoder finds the matching draws in the movie writer, then checks the decoded video length and both audio channels on each cut.

The [review page](atlas/fleet.html) uses matched 1080p frames for the slider. Full-frame links are 4K. Every shot in the film runs in the Windows player. The cards in the purchase menu use Blender’s studio lighting.
