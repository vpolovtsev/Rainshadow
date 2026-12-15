# Ground cover along the road

**[FICTIONAL]** These are artist-built plants and approximations of growth, wind, soil cover and wheel pressure. The names below describe the visible shapes.

[Compare all five regions](atlas/verges.html) at three camera distances. Use **↑ ↓** to keep the landscape and change the lens, **← →** to change maps and **B** to look back at the earlier version. Drag on the picture to move the divider. The image links open the full native 1920 × 1080 frames.

## What to look for

| Region | Shape to look for | Photographic study |
| --- | --- | --- |
| [Village](atlas/verges.html#road-Village) | A short lip leads into thin seed sprays and larger grassy patches. | [Roadside](../reference/understory/verge.jpg) and [flowering grass](../reference/understory/heads.jpg) |
| [Forest](atlas/verges.html#close-Forest) | Small alternate leaves grow from a dark stem over the damp forest floor. | [Bilberry and moss](../reference/understory/moss.jpg) |
| [City](atlas/verges.html#road-City) | A low rosette and trailing joints reach the edge of the pavement. | [Paving gaps](../reference/understory/paving.jpg) and [a kerb](../reference/understory/kerb.jpg) |
| [Desert](atlas/verges.html#close-Desert) | Each loose crown has a dense foot and finer outer blades. Bare gravel separates the small colonies. | [Single tuft](../reference/understory/gravel.jpg) and [a rocky slope](../reference/understory/slope.jpg) |
| [Tundra](atlas/verges.html#close-Tundra) | Copper stems, bent dry outer skirts and scattered green blades emerge through the snow. | [Arctic tussocks](../reference/understory/sedge.jpg) |

[Backlit weeds](../reference/understory/backlight.jpg) informed the brighter margins and darker base of a leaf. [The study register](../reference/understory/SOURCES.txt) records authors, links, rights and checksums. None of these images is sampled by a shader. [The separate scan register](../reference/growth/SOURCES.txt) covers the existing vegetation textures.

## Rendering

The old short cover gave way to wide strips carrying many plants. At an oblique angle, these strips could look like paired dark lines in front of a building. The revised field overlaps three scales.

1. `code/growth/blades.gd` describes individual curved blades. The edge weights describe a raised vein and thin margins. Look for them in the nearest clumps.
2. `code/growth/verge.gd` builds a new local plant family and a patch of small curved sprays per map. Each spray has four cross sections above a common planting point. Eight generated mask layers carry cutout coverage, light and the slope across each thin leaf. The masks use mipmaps. Cinematic casts shadows from these sprays. The shorter blades and taller regional plants also cast shadows on High. The near plants and the masks live in the shared cache across map loads.
3. `code/growth/foliage.gdshaderinc` delays the long strips until the view is shallow. It thins them from above. The transition changes with quality and each root's phase. The large scanned flower and shrub cutouts stay clear of a close camera.

`UV` carries the local root in metres for the curved geometry. The same root must be used by all faces on a continuous stalk, from base through branches and leaves. Dry bunches and sedge have a shared colony decision with individual roots for pressure and cuts. `UV2.y` is the bend weight and vertex alpha gives the transverse position. The mask supplies opacity. `habitat.gdshaderinc` lets the terrain under the plants and the cover above it sample the same patches. A paved area, a cut or a wheel rut can override this footprint.

Small movement, very thin tips, hard shadow edges and partial coverage can still produce shimmer in motion. The atlas records appearance on a held frame. Frame times must be checked separately with a running simulation.

## Capturing the verge

In **F8**, pause the exercise with **K**. Move down to the short grass by a road and look along it. Move the camera up slowly. The near blades give way to the shoulder and field. Follow a moving vehicle, then stop and use **.** to check how plants bend along the new rut. A cut clears out the middle, leaving stalks along the lip. Replacing the field resets the planting mask.

To reproduce all 15 frames without moving a mouse, run `python -B pipeline/inspect_player.py meadow --name my-verge` on a workstation with a secondary screen large enough for 1920 × 1080. Use `meadow-2160` for native 4K. Use a fresh name per run. `--source` selects imported source. The game runs in a hidden host. The three lenses and their road selection are in `code/inspection/meadow.gd`. The selection depends on terrain grade, road width and spacing between plots, independent of the individual stalk positions. All five regions share the same daytime weather, the same High preset and the same held clock. The wide City shot is partly obscured by a rooftop.

Regenerate the web images with `python -B pipeline/growth/atlas.py --before captures/release62b-meadow --after captures/release63-meadow`. Supply `--ffmpeg` when needed. The script checks positions, times, resolution and completion logs before converting the pictures to WebP. It does not change lens, color or exposure. The repo includes the compressed pairs. The original PNGs and reference photographs stay with the local archive.

## Timing a moving scene

The same machine ran the two Windows players at native 3840 × 2160 with no temporal upscaling, on an RTX 5090. Each sample spans 96 intervals in a live field at seed 17091. The measures include all simulation and rendering work. This short run cannot predict every map or machine. The `meadow` replay is separate and fixed at 30 Hz.

| Preset and lens | 62b p95 ms | 63 p95 ms | 63 mean FPS |
| --- | ---: | ---: | ---: |
| High, command | 5.824 | 5.982 | 169.7 |
| High, on foot | 11.080 | 11.499 | 88.2 |
| High, column | 10.350 | 10.749 | 94.3 |
| Cinematic, command | 7.573 | 7.800 | 131.1 |
| Cinematic, on foot | 13.206 | 14.410 | 70.4 |
| Cinematic, column | 12.616 | 13.088 | 77.2 |

The largest measured increase is 1.204 ms on foot at Cinematic. High uses 2× MSAA, Balanced diffuse light and Screen reflections. Cinematic uses 4× MSAA, Full diffuse light and Hybrid reflections. To inspect the raw runs, open the `run.txt` files in `captures/timing63-old-native-rt`, `timing63-new-native-rt`, `timing63-old-native-cinema` and `timing63-new-native-cinema`. Run the `native-rt` and `native-cinema` presets with no other tests in progress for a fresh comparison.
