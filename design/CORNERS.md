# City crossings and broken pavement

**[FICTIONAL]** [Watch the two cuts](atlas/corners/crossing.mp4) or open the [interactive crossing](atlas/corners.html) locally. Select **Impact** to compare intact and broken pavement, then use **Asphalt → Aggregate** to look back out from the cut. **See detail** shows one source pixel per CSS pixel. Press **B** to hold the first image.

![From below the fractured surface](atlas/corners/binder.webp)

## Try the same view

1. Choose **City** and seed **17091**, then press **F8** for the Sandbox. Use High or Cinematic for the loose asphalt. Move away from the base and look for the yellow tactile panels at a crossing.
2. Press **F** and choose **Heavy**. Hold **Ctrl and Shift** while clicking beside a curb drain. This applies a ground edit and holds the frame. Press **period** for a single tick or **J** for slow playback.
3. Use **Q** or **E** to orbit. Change the angle with **Page Up** and **Page Down**. Follow the grate and the round lid. Use **K** to stop or restart the clock and **F3** to hide the interface.
4. Move the second click along the same kerb, close enough to catch one side of the first opening. Inspect the old support points from the other side of the road.

| Earlier source | Windows player |
| --- | --- |
| ![Former crossing](atlas/corners/along-old.webp) | ![Four landings and bars of white paint](atlas/corners/along-new.webp) |
| ![Former cut](atlas/corners/chips-old.webp) | ![A grate rests below the broken kerb](atlas/corners/chips-new.webp) |
| ![Street seen across the second cut](atlas/corners/cut-old.webp) | ![Loose paving and an iron cover above the bank](atlas/corners/cut-new.webp) |

## How it works

[FICTIONAL] The City plan finds the actual arms of three-way and four-way intersections. It packs the junction position, road widths and four direction bits into a 4 m lookup in the terrain network. A missing arm keeps its normal sidewalk height. The CPU and graphics shaders share the landing profile. The road paint, repair seams, joint lines and raised tactile panels stay in world space. Lamp placement leaves the landings clear.

The example has 22 road runs, 44 eligible intersections, 10,607 curb blocks, 484 grates and 121 road covers. These are counts from one layout. The street plan, grade and random spacing change the counts. At rest the graphics system draws the fittings in 232 groups. A cut only animates the pieces it moves. The three break outlines for an edge and a flagstone each have complementary halves. Castings use sampled underside points for contact. A second edit checks the new position, including pieces that have crossed a group boundary.

On a paved surface the height field supplies the bank below the asphalt. Separate geometry lets the thin upper course hang out over the bank. The edge samples the cut profile, checks the depth change under its nose and keeps a bearing at the back. The second click in the recording removes four of the first ten projections. A field of bare soil skips this material. The small flakes and overhang use the existing asphalt and crushed-stone scans.

Driveways and garden margins in every landscape retain their original corners. A nearby edit subdivides only the touched sections and buries the inside edge. Further edits reuse these vertices. The test driveway goes from 72 to 962 vertices on the first cut and stays at 962 on the second. Ray-traced views discard the previous driveway mesh. The small instanced ironwork and loose chips use raster lighting and shadows.

[FICTIONAL] The rotations and flight paths use game timing. Pieces can overlap. The contact test checks support against the terrain and allows a piece to bridge a gap. The ironwork has no underground network and the loose paving does not block a formation. The relief, material response and flight times are artistic choices.

## Reference studies

[Seventeen photographs and two clips](../reference/paving/SOURCES.txt) have credits, original links, terms and checksums. The studies stay out of the game and the source checkout.

- Compare the [lowered kerb](https://commons.wikimedia.org/wiki/File:Lowered_kerb_at_pedestrian_crossing.jpg), [Winooski ramp](https://commons.wikimedia.org/wiki/File:Sidewalk_ramp_to_flush_curb_with_flat_tactile_paving_in_Winooski_VT.jpg) and [worn markings](https://commons.wikimedia.org/wiki/File:Road_marking_tapes_on_a_New_York_City_street.jpg) with the [game crossing](atlas/corners/ramp-new.webp). Look at how the road widths read from above near 0:42 in [David Bedard’s Alaska footage](https://www.dvidshub.net/video/644506/b-roll-alaska-air-guard-aircrew-pararescue-survey-earthquake-damage).
- Compare [the slotted inlet](https://commons.wikimedia.org/wiki/File:Curb_gutter_storm_drain.JPG) and [the raised pattern in Madrid](https://commons.wikimedia.org/wiki/File:Manhole_cover_in_Madrid.jpg) with the [game grate](atlas/corners/inlet.webp) and [wet lid](atlas/corners/iron.webp).
- Look under the plates in [Marek Ślusarczyk’s Bytom photograph](https://commons.wikimedia.org/wiki/File:031_Sidewalk_environmental_damage_-_dangerous_sidewalk_with_concrete_paving_tiles,_Bytom,_Poland.jpg) and along the exposed aggregate in [Frankie Fouganthin’s close-up](https://commons.wikimedia.org/wiki/File:Pothole_in_an_asphalt_pavement.jpg). At 0:36 in the [Vermont flood survey](https://www.dvidshub.net/video/124695/hurricane-irene-damage-vermont), the thin upper layer projects beyond missing soil. Those are shape and lighting studies. The causes of damage in the photos and footage differ from the game's effects.

The appearance of U.S. Department of Defense (DoD) visual information does not imply or constitute DoD endorsement.

## Native frame times

On one RTX 5090 the packaged release 68 City scene ran uncapped at 3840 × 2160. Each row is a separate 96-interval view. The High run used the default reflections. The second run changed only reflections to Hybrid. These are patrol views with four active instances. They do not measure a busy match or the instant a new crater forms.

| View | High, mean FPS | High, p95 ms | Hybrid, mean FPS | Hybrid, p95 ms |
| --- | ---: | ---: | ---: | ---: |
| Command | 153.8 | 6.899 | 152.7 | 6.929 |
| On foot | 78.8 | 12.952 | 77.6 | 13.142 |
| Column | 84.0 | 12.161 | 83.3 | 12.244 |

The local runs are `r68street-native-city` and `r68street-native-city-hybrid`. Each view issued ray queries on all 96 intervals. The separate headless path edits varied substantially between runs, including an outlier on the first cut. They give no guarantee of a hitch-free impact.

## Capture and test

The earlier frames use the release 67 source with the inspection cameras added. The new frames use the release 68 Windows player. Each uses High at 3840 × 2160 and the same seed. The comparison contains 11 earlier pairs and ten additional frames. The silent 1920 × 1080 clip holds one intact frame for one second and then plays 224 consecutive captured frames at 30 Hz. The edits begin at 1.00 s and 3.97 s. Offline capture controls the clock and provides no evidence of real-time frame rate.

- Run `python -B tests/check.py --only curb shaders debris corners-720 corners-2160 --replay player`. The CPU tests include the missing arm at a T, stationary and moving groups, mesh normals, displaced contacts and repeated cuts. Native replay checks the actual transforms in graphics memory.
- For a new comparison, use `python -B pipeline/inspect_player.py corners-2160 --name review-corners-2160` and `python -B pipeline/inspect_player.py corners-film --name review-corners-film` in sequence on the secondary display. Use a fresh prefix for each build.
- With the earlier local capture available, run `python -B pipeline/hamlet/corner_atlas.py prior68 review`. The encoder requires complete captures and decodes the reel to check its frame count before replacing the files. The published earlier WebP images remain available without that local capture. Run `node tests/atlas.cjs` with Playwright and Edge for the offline viewer checks.
