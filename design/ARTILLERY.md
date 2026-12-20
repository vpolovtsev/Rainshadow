# Self-propelled guns

[Open the interactive review](atlas/guns.html) · [Play the stereo film](atlas/guns/elevation.mp4) · [Read the reference and adaptation record](../reference/fleet/SOURCES.txt)

**[FICTIONAL]** All vehicle poses, timing, effects and damage in this study are game art. The four names identify the intended subjects. The models combine original shapes with scans, model parts and shared materials. Running gear, roof fittings and stowage can differ from a particular vehicle or production year. The [balance file and editor](BALANCE.md) remain the place to change gameplay values.

## See it in the player

Open **F4** and select artillery. The **1–4** keys switch forces. Drag to orbit, roll the wheel for distance and press **F3** for a clean view.

| Key | What to watch |
| --- | --- |
| **V** | Stop for two shots. The barrel clears the saddle, the saddle folds and the turret turns. After the second shot the gun returns to travel position. Press V again to drive. |
| **H** | Follow the hinge during a turn. At half speed watch the tube slide into its stationary cradle and return. H again restores the previous orbit. This works on [tanks](FLEET.md) too. |
| **Space** | Hold the rig and smoke. Move around them with the camera. Press again to resume. |
| **Y** and **R** | Follow the front hub, then step down one side of the track and back along the other. The drive sprocket is at the front on three models. The Msta has its drive at the rear. |
| **R** | Outside the wheel or damage views, start the current exercise again. |
| **D** and **C** | Add damage, follow the mark, then orbit while the turret moves. At the last stage the remaining parts break away from the current pose. |

After the fourth press of D, H cycles through [the three loss outcomes](LOSS.md). Use C for a close look into the mounting and R to repeat the release.

Press Y on the wreck to see its [track links](LINKS.md). U cycles the three break patterns. R repeats the current release. To mark a particular wheel, follow it with Y and R before using D. [See all four gun carriages](atlas/links.html#comparison).

To try it against another model, open [Sandbox](SANDBOX.md) and place artillery. Select it, press **F** and click a target. Select **K** to hold or resume the field. A **Shift-click** holds at the hit. Step with **Period** to see the gun catch up. The order applies damage on the simulation clock. Traverse, recoil and smoke are delayed presentation, so a hit can precede the visible shot. Neither the angle nor the streak computes an impact.

## The four models

| Vehicle | Look for | Source triangles | Loose parts at loss |
| --- | --- | ---: | ---: |
| M109A7 Paladin | Short deck, angular rear box, rolled fabric and six paired wheels per side | 149,144 | 19 |
| PLZ-05 | Long barrel, stepped roof, digital paint, side vents and a front cable | 136,880 | 17 |
| 2S19 Msta-S | Raised turret, angled rear equipment, beaded fenders, sloped cover and rear drive | 120,075 | 18 |
| Raad-2 | Cropped cast shoulders, roof rail, mesh basket, striped finish and a strapped log | 134,542 | 17 |

The triangle counts describe the exported bodies before LOD generation and close damage subdivision. Wheels, belts and shadows are separate. The game reuses the running sets of the four corresponding tanks and fits them to the suspension of each gun. The old Paladin and Raad used the same short museum silhouette. The PLZ and Msta previously shared a low-detail body. The slider in the review uses a common hull-centred camera. Normal viewing allows extra space ahead of the longest barrels.

The five solid groups have named surfaces in the body file. The turret carries the cradle and sliding tube. The saddle rides on the hull. The same transforms apply to contact picks, visible wear, rigid ray instances and the starting poses of loose pieces. The new close view rides the hinge without tracking the tube's brief backward travel. A release also gives one small motion to the suspension.

## Smoke and sound

[Eric Franklin’s Fort Cavazos footage](https://www.dvidshub.net/video/944609/alpha-battery-soldiers-conduct-live-fire-exercise-with-m109a7-paladins-fort-cavazos) shows the side view around 13.8 seconds and a rear view around 25.1 seconds. The rear angle separates three plumes clearly. The two across the frame spread and thin while a narrower plume rises. Dust near the ground follows later.

The close effect in `code/atmos/propellant.gdshader` samples the shared turbulence field along the view ray. It clips at opaque scene depth and shades the curls with the local key and sky. Wind carries the plume from a fixed point in space, so it stays behind when the gun moves. Slope, road surface, ground colour, weather and height affect the dust. The game shares a four-volume pool with tanks. Wider shots use layers from the cloud atlas. These approximations can overlap at glass or show a soft edge on a steep bank.

Two short mono recordings alternate for all four vehicles. The second uses a piece of the first recording's outdoor decay to suppress a gust across the microphone. The study film uses the stereo player mix and gameplay camera, including the gun view. Select **At release** or step one frame either way. The stills open at 3840 × 2160. Purchase cards use a separate studio render of the same game geometry.

## Rebuilding the art

The Windows player uses the baked assets in the checkout. Source artwork and the full recording remain in the local archive. The [credits](../reference/fleet/SOURCES.txt) identify models, images, material sources, recordings and edits. See the [tank art steps](FLEET.md) for the shared running sets, finishes and masks.

1. Use Python 3.11 with NumPy, SciPy, Pillow, trimesh, embreex, imageio-ffmpeg and manifold3d 4.0.0. The latter forms recessed casting details and the open ends in the art pass. These packages are offline authoring tools.
2. Run `python -B pipeline/column/column.py 30 31 32 33`. Run `python -B pipeline/atmos/report.py` with the three sound source files under `reference/fleet/video`. Import through Godot 4.8 with `--headless --path . --import`.
3. Run the scripts in `pipeline/column` via `--headless --path . --script res://pipeline/column/<file>`. Run `panels.gd` and `breakup.gd` with `-- 30 31 32 33`. Then run `metal_streams.gd`, `anchors.gd` and `picking.gd` without a filter. Publish the four new `body*.res` and `anchors.res` files from `.work/panels42/shaped` to `assets/units/column/shaped` alongside the matching archives.
4. For production cards use `pipeline/cards/extract.gd`, `pipeline/cards/prepare.py` and Blender 4.5 in background with `pipeline/cards/studio.py`. Filter each to `unit-0-3 unit-1-3 unit-2-3 unit-3-3`. Review the 400 × 250 PNGs, copy them to the local `design/studies` archive and rebuild the complete sheet with `pipeline/cards/atlas.py`.
5. Run `python -B tests/check.py --replay source --only traverse guns guns-film fleet fleet-film shaders tyres wreckage bodywork`. For a rendered review follow the [capture notes](HANDOFF.md) with `guns-1080`, `guns-2160` and `guns-film`. Encode with `python -B pipeline/atmos/field_reel.py guns <folder> --quality 22`. The encoder checks draw indices, frame counts and the live stereo track.
