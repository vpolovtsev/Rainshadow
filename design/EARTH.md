# Broken ground

Press **F4** at deployment, then **T** for terrain. **C** cycles through the orbit, rim, plan and soil cameras on Single and Overlap. **R** repeats the event and **Space** freezes it. Hide the desk with **F3**. Drag to look under the lip. Back in deployment, use **F8** to try the same terrain changes in Sandbox.

The [offline comparison](atlas/earth.html) pairs three moments in City with three views of settled ground in Village. Drag the line, hold **B** to see the previous build or choose **Earlier** and **Revised**. The original dimensions are available from the two links below each caption.

| Moment | Release 56 | Release 57 |
| --- | --- | --- |
| Saloon, frame 8 | ![Original debris over the bonnet](atlas/earth/saloon-old.webp) | ![Smaller chips above the exposed roof](atlas/earth/saloon-new.webp) |
| Wagon, frame 11 | ![Earlier flight](atlas/earth/wagon-old.webp) | ![Heavier earth settling first](atlas/earth/wagon-new.webp) |
| Van, frame 15 | ![Previous breakup](atlas/earth/van-old.webp) | ![Finer scatter](atlas/earth/van-new.webp) |
| Crater | ![Original open field](atlas/earth/rim-old.webp) | ![Discontinuous overhangs](atlas/earth/rim-new.webp) |
| Close soil | ![Earlier close-up](atlas/earth/clods-old.webp) | ![Planted pieces and loosened soil](atlas/earth/clods-new.webp) |
| Profile | ![Earlier side view](atlas/earth/horizon-old.webp) | ![Turf and grit at the edge of the cut](atlas/earth/horizon-new.webp) |

## What to look for

- At 1:18 in the [Forest Service culvert film](https://www.dvidshub.net/video/1023423/taylor-county-crew-installs-culvert-chequamegon-nicolet-national-forest), a stream of gravel separates from dark clumps and roots. Follow the smaller pieces beyond the main fall.
- [Dehaan’s broken bank](https://commons.wikimedia.org/wiki/File:Soil_Erosion_With_Roots.JPG) has roots still gripping the top layer. [Bob Forrest’s stream edge](https://commons.wikimedia.org/wiki/File:Stream_erosion_-_geograph.org.uk_-_297897.jpg) shows the dark returning edge below the grass.
- [Mark Marathon’s dry surface](https://commons.wikimedia.org/wiki/File:Pedestalling.jpg) shows angular clusters and dark pockets in direct sun. See the [bank credits](../reference/banks/SOURCES.txt) for the original authors, licenses, source URLs and file hashes. The [material credits](../reference/terrain/SOURCES.txt) document the ground scans.

## [FICTIONAL] Where the shape comes from

- The terrain grid carries the depression. High refines a nearby bank to 3.125 cm spacing and Cinematic to 1.5625 cm. The close shader traces a short apparent offset through the scanned height layer and applies surface normals. Fast skips the extra split and parallax.
- A regular height grid cannot turn under itself. On soft ground, `code/terrain/ledge.gd` fits short sections with forked roots, grass blades and loose grit where the exposed edge has room underneath. The center, both ends and inward drop are sampled against the field. A second cut can take out the supporting soil. This fine edge affects appearance only.
- `code/terrain/clod.gd` supplies the chipped, closed mesh. The coarse pieces peel up near the rim on low arcs. Smaller chips stay airborne longer. The shader bends the mesh and turns the attached root ball with it. Boots and wheels can still disturb the landed pieces.
- `code/atmos/trajectory.gdshaderinc` supplies the shared arc. On High and Cinematic a nearby release sheds fine grains using `sift.gd` and a second group bounces on first contact. The dust begins on the parent landing clock. Rain suppresses it. A second cut can relocate a waiting puff. A puff that already lifted stays airborne. A fixed ring holds 160 transient groups of 19 grains each. Old patches cannot move a recycled group.
- The F4 study owns a temporary surface history. A paused orbit never advances its debris. Fast, distant and previously unseen changes skip the extra airborne layer. The inspection values and timing are authored for the game.

## Reproduce the review

The [local street clip](../captures/release57-street/parked.mp4) and [local bank study](../captures/release57-bank/bankfall.mp4) use complete in-game frames. The bank study opens at viewer half speed for the separation, then returns to Live for settling, orbit and overlap. Each output runs at 30 frames per second. The native clock runs for the separate performance tests. The clips and the local source archive are excluded from Git.

```powershell
python -B tests/check.py --only banks debris sift billows bankfall --replay source
python -B pipeline/inspect_player.py bankfall-film --name review-bank
python -B pipeline/reels.py bankfall review-bank
python -B pipeline/inspect_player.py parked-film --name review-street
python -B pipeline/reels.py parked review-street
python -B pipeline/inspect_player.py soil --name review-ground
```

Use a secondary display and a fresh capture name each time. The encoder expects FFmpeg on PATH or a path supplied with `--ffmpeg`. Run `python -B pipeline/bank_review.py` with the four archived run folders, or set `--old`, `--new`, `--ground` and `--next-ground` to compare two other releases. This checks the two parked-vehicle locations for each model, camera side, seed, fixed cadence, dimensions and successful run logs before updating the comparison.
