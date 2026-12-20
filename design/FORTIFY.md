# Carrying the last course

**[FICTIONAL]** Rainshadow · 89 · Garrison and construction

[Watch both crews](atlas/porters.html) · [29.6-second film](atlas/porters/course.mp4) · [Motion, art and sound credits](../reference/people/SOURCES.txt)

## In the game

Use **F4** at deployment, then **Tab** for structures. **P** starts Fortify and follows one of the occupants. Try the low wall at the barracks and the angled approach to the motor pool. Let the clock run after the second handoff to see the return to the door.

| Keys | Action |
| --- | --- |
| **N**, **H** | Change worker, switch between the hands and a full-length view |
| **C**, **F3** | Toggle crew or building view, hide or reveal the controls |
| **R**, **Space** | Replay with this worker or pause to look around |
| **Left**, **Right**, **1–4** | Pick a building or force |
| Wheel and drag | Change distance and angle |

Try an occupied building in **F8**. Use **V** to select a rifle section, **G** and click a vacant house, then **U** after they enter. Watch the paths on both sides of the door. The same display runs during ordinary fortification in a match.

## Following the weight

The approach uses two stretches of Carnegie Mellon Graphics Lab [113_26, Walk and carry](https://mocap.cs.cmu.edu/search.php?subjectnumber=113). The last step blends into the lowering and recovery in [143_13, Walk and Pick up Laundry Basket](https://mocap.cs.cmu.edu/search.php?subjectnumber=143). The recordings supply posture, weight shifts, movement of both hands and the change of height. The game fits the performance to a new object and different people. Foot placement follows the ground, the pelvis yields to the shorter reach, and both arms track the sewn edges of the load.

The object in the hands comes directly out of the top row. [Ziggy Van Onacker’s sandbag scan](https://sketchfab.com/3d-models/sandbag-photogrammetry-9b7d708af7cc46fd854eae700780f7e9) supplied the folded mouth, seam and cloth colour. We removed the floor and closed and reshaped the mesh for a wall. [Hessian 380](https://polyhaven.com/a/hessian_380) supplies the finer fibres and roughness. Watch the lighter weave stay on the same fold through the change of owner. The crouch begins before the load reaches the wall. The middle hangs between the hands, the lower face stops first and the sides spread as the hands open.

Compare the approach and contact at 00:13 and 00:27 in [Brandy Fowler’s New York footage](https://www.dvidshub.net/video/527131/new-york-army-national-guard-soldiers-build-sandbag-walls). Short sounds from the latter sequence play at the wall. [Stephen Gifford’s Illinois footage](https://www.dvidshub.net/video/686974/ready-response-2019-b-roll-june-5-2019) at 00:46 shows a corner catching as the bag lands. [Steven Pavlov’s photograph](https://commons.wikimedia.org/wiki/File:Hessian_sandbags_as_flood_protection.jpg) shows compression between courses.

## Limits and checks

Up to two nearby occupants place the end bags. The rest of the row appears according to room progress. The timing is compressed into that job. Gravity, the soft landing and movement of fill use fitted curves. No fabric solver, extra controllable units or change to fortification cost, strength or income. The workers walk back using the live door and its approach lanes. Cancellation, a change of occupants, loss of sight or a distant camera can retire the detail. Finished jobs stay finished.

The near section has 18 loads and 78,804 triangles. Distant sections reuse the positions with 6,912 triangles. Keep the two handoff times in `code/fieldwork.gd` aligned with the ends of the top course in `pipeline/filled.py`. The test measures the skinned gloves against both the original and sagging triangles. It also measures continuity on the slope, width through the stride, contact and sound order. The route checks cover two bay layouts, houses, entrances with steps, a bunker and interrupted movement.

With the original recordings and scan in the local archive, run from the project root.

```powershell
python -B pipeline/people/porter.py
python -B pipeline/fieldwork.py --sacks
python -B pipeline/hessian.py
python -B pipeline/atmos/sacking.py
python -B tests/check.py --replay source --only delivery return_walk sites porters porters-film passages audio
```

The game and replays use the fitted assets in the checkout. The original media locations and checksums are in the source record. For offline review use the exported player’s `porters-2160` and `porters-film` inspections. Run `pipeline/atmos/porter_proofs.py` with the stills directory and `pipeline/atmos/field_reel.py porters` with the film directory. Both tools read the completed capture logs.
