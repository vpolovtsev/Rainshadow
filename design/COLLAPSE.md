# After the wall falls

This page records the earlier two-stage model. The current building system uses [local impacts and surviving supports](FRACTURE.md).

[FICTIONAL] Two wall losses in the same Sandbox. The recordings use the City test field, seed 17091, fixed daylight, High, 1920 × 1080 and a 30 Hz game clock. These are game animations. The numerical values are art controls and test results.

[Open the moving comparison locally](atlas/fall.html) or [watch the 27-second player recording](../captures/release62-bays-film/bays.mp4) on the build machine. Each video button opens both versions on one timeline. Use **K** to play, **,** and **.** to step and **B** to hold the earlier view. The two halves of one video frame cannot drift apart when the browser seeks. Each half is 1280 × 720. The separate stills are native 1080p views.

## Look for three changes

In **F8 → Scenery → City**, place a housing block. **R** turns the entrance toward the camera. In Fire, choose **Heavy**. Shift-click the building, use period to advance, then **K** to play. Watch the lower edge of the balconies and the delay before the upper rooms open. Try the same edit on the back section. Keep the camera low while dust moves across the empty site. Repeat with a timber lodge and a workshop.

In **F4 → Structures**, select Damage. **C** moves in close on the larger shells, **Space** pauses and **R** starts the study again. The study keeps the original parent visible through the last panel frame. It allows the late veil to clear before the next loop.

| Subject | Earlier | Revised |
| --- | --- | --- |
| Four floors, first break | [![Earlier block](atlas/fall/estate-old.webp)](atlas/fall/estate-old.webp) | [![Revised block](atlas/fall/estate-new.webp)](atlas/fall/estate-new.webp) |
| Plaster shop, second break | [![Earlier shop](atlas/fall/shop-old.webp)](atlas/fall/shop-old.webp) | [![Revised shop](atlas/fall/shop-new.webp)](atlas/fall/shop-new.webp) |
| Bent sheet roofing | [![Earlier workshop](atlas/fall/front-works-old.webp)](atlas/fall/front-works-old.webp) | [![Revised workshop](atlas/fall/front-works-new.webp)](atlas/fall/front-works-new.webp) |
| Exposed timber | [![Earlier timber](atlas/fall/front-timber-old.webp)](atlas/fall/front-timber-old.webp) | [![Revised timber](atlas/fall/front-timber-new.webp)](atlas/fall/front-timber-new.webp) |
| Slate and plaster | [![Earlier remains](atlas/fall/full-shop-old.webp)](atlas/fall/full-shop-old.webp) | [![Revised remains](atlas/fall/full-shop-new.webp)](atlas/fall/full-shop-new.webp) |

## Motion and dust

[FICTIONAL] The authored panel trajectory depends on height and a band across the wall. Neighboring strips initially move together. The upper floors arrive later, then tip and settle. There are 32 clips for each of 16 height bands, each with 141 keys at 50 Hz. The surface shader, moving shadow approximations, dust and offline card renderer use the same samples. The average first contact in this bake ranges from 0.31 seconds on the lowest band to 2.03 seconds on the highest. All clips finish by 2.8 seconds.

The first low curtains spread along the cut. Distinct curls begin when representative panels reach the ground, then travel with the field wind. Timber and metal shed less dust. Rain shortens the effect. The inspection ran 65 releases across 23 shells, with a peak of 57 visible projections in the single-release test. At the tested settings all 65 still had a veil after five seconds and cleared by nine. Pausing holds the clock while the camera can orbit.

## What remains on the plot

[FICTIONAL] Seventeen street buildings and four large facilities have individual front and complete piles. Five smaller structures share a low pile. The offline rigid-body pass retained 19,967 pieces in 43 meshes. Each has a sloping bed, large remnant pieces, finer grit and a separate 65 × 53 contact surface. Some slabs have an exposed core and bent wire. A sheet can curl at one end. A plank has splintered fibres. The extra detail shares its parent's motion. The meshes total 923,700 triangles across the library. Only the chosen profile appears at a site.

A front pile ends at the open rooms. The final pile replaces it when the back comes down. A new foundation clears full deposits under it. Further cuts move the ground, debris and shadow together. Foot and vehicle heights sample a filtered envelope. The geometry is richer than this envelope, so a small chip can still intersect a foot or tyre. The rigid bodies run during authoring. Falling faces blend into a prepared heap and do not each persist as separate physical objects.

## Contact measurements

[FICTIONAL] The close suspension pass solves along each tilted axle. On steep slopes a short bounded correction brings it to the support surface. A chassis crossing a ridge can rise along that same axis and bridge the lip on its middle rollers. Each wheel retains its previous individual extension limits. Movement costs, cover, HP, sight and income are unchanged.

| Path | Hub samples | Outer samples | 95th percentile absolute gap at the ends | Largest gap within suspension travel |
| --- | ---: | ---: | ---: | ---: |
| Parallel to the exposed wall or crossing a complete deposit | 22,446 | 9,976 | 0.32 mm | 2.31 mm |
| Forced across the clipped edge of an occupied half | 10,962 | 4,872 | 0.46 mm | 2.85 mm |

These values compare the running gear against the filtered height field. Both sides had a contact within 0.4 mm on every sampled frame. At full extension, an unloaded end roller could sit 0.37 m above a street crossing. In the second fixture a rig straddles the closed edge of a standing wall and the gap reaches 1.10 m. The second path deliberately bypasses navigation. Clearing or retiring a site returned both rigs to the original grade on all 43 tests.

## Visual sources

- The [demolition sequence](https://www.dvidshub.net/video/759450/youth-prison-demolished-make-way-readiness-center) shows the delay between the moving upper floors and the spread of dust along the ground. See the [local footage record](../reference/aftermath/SOURCES.txt).
- [Downtowngal’s concrete and rebar](https://commons.wikimedia.org/wiki/File:Pile_of_concrete_and_rebar.jpg) and [Anna Frodesiak’s demolition-site wire](https://commons.wikimedia.org/wiki/File:Metal_rebar_reclamation_for_recycling_at_building_demolition_site_-_01.JPG) guided the gaps, bent strands and exposed slab edges.
- [Paul The Writer’s broken blocks](https://commons.wikimedia.org/wiki/File:Pile_of_Broken_Concrete_Block_Rubble.jpg) and [Kotivalo’s wood pile](https://commons.wikimedia.org/wiki/File:Scrap_wood_on_hillside.jpg) informed edge shapes, mixed fragment sizes and the direction of timber clusters. [Credits and file digests](../reference/masonry/SOURCES.txt) identify the local review copies.
- Material colour and relief reuse the [existing architectural scans](../reference/hamlet/SOURCES.txt), including [Concrete Debris](https://polyhaven.com/a/concrete_debris), [Damaged Plaster](https://polyhaven.com/a/damaged_plaster) and [Rock Embedded Concrete Wall](https://polyhaven.com/a/rock_embedded_concrete_wall).

## Authoring and replay

Use the loose-panel and settlement recipe in [HANDOFF.md](HANDOFF.md). The same material coordinates and height fields are packaged into each pile. To rebuild the atlas, make fresh recordings on the secondary display. Both earlier 1080p recordings use release 61. For the earlier stills only, copy the new `code/inspection/bays.gd` and the `deposits` preset into an independent release 61 checkout. Keep the same layout, graphics, lot coordinates and fixed clock.

```powershell
python -B tests/check.py --only rubble openings billows shaders ruts wear workshops-720 bays-720 --replay source
python -B pipeline/inspect_player.py bays-film --name review-wall-film
python -B pipeline/inspect_player.py deposits --name review-wall-1080
python -B pipeline/inspect_player.py deposits-2160 --name review-wall-2160
python -B pipeline/reels.py bays review-wall-film
python -B pipeline/hamlet/fall_atlas.py --new-movie captures/review-wall-film --new-stills captures/review-wall-1080
node tests/atlas.cjs
```

The encoder needs FFmpeg with libx264 and libwebp. The browser test uses headless Edge and playwright-core. The checkout already includes the paired clips and stills. No encoder, browser automation or reference archive is required to play.
