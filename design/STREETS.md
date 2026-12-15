# Street lights and overhead lines

**[FICTIONAL]** [Watch two lights go out and the wires fall](atlas/streets/release.mp4) or open the [interactive street study](atlas/streets.html) locally. The 26 stills come from the Windows player running High at 3840 × 2160. The 12.6 second silent clip holds the original lit view for one second, then shows 349 moving frames at 30 Hz from the same 1920 × 1080 player run. Use the chapter buttons to jump to the blackout, the first post or the second. Both runs use seed 17091.

![A paired light above the road at night](atlas/streets/pair.webp)

## Try it in the Sandbox

1. Choose City, press **F8** and pause with **K**. Open **Streets**. Pick **Wood poles** and press **R** to turn the preview. Leave enough open ground for both bases. One click places two posts and the hanging lines.
2. Place **Lantern** and **Twin lamps** nearby. Move the clock to evening. Turn off automatic night vision with **F7** to see the warm light.
3. Choose **Light** under Fire and click a shade. Both heads are on one support. Its two pools of light disappear on that frame. The separate lantern stays on.
4. Press **period** to take one step. Use **J** for slow motion or **K** for continuous play. Watch the shade touch the pavement, lose glass and settle.
5. Return to daylight and click either wooden post. Follow the low curve to the other end. Click that post to release the whole length. Use **Ctrl** to reach the soil under the timber and change how it rests.

![The Streets page and the paired preview](atlas/streets/palette.webp)

| First change | Second change |
| --- | --- |
| ![The pole leans over the road](atlas/streets/falling.webp) | ![Both ends on the ground](atlas/streets/both.webp) |
| ![Both lamps shining](atlas/streets/lit.webp) | ![The other lantern still lit](atlas/streets/dark.webp) |

## What changes with the road

[FICTIONAL] A second pass walks the finished road curves after houses, gates and walls. It draws its own random sequence and breaks a run at sharp corners. The following counts describe this seed. More streets, larger lots and different gradients change the spacing.

| Landscape | Supports | Spans | Lamps | Road edge |
| --- | ---: | ---: | --- | --- |
| [Village](atlas/streets/street-Village.webp) | 83 timber | 68 | 39 lanterns | [Gate stones](atlas/streets/marker-Village.webp) |
| [Forest](atlas/streets/street-Forest.webp) | 68 timber | 54 | 36 single | [Reflectors](atlas/streets/marker-Forest.webp) |
| [City](atlas/streets/street-City.webp) | 107 concrete | 79 | 172 twin | [Iron bollards and short rails](atlas/streets/marker-City.webp) |
| [Desert](atlas/streets/street-Desert.webp) | 66 concrete | 45 | 27 single | [Reflectors and occasional stones](atlas/streets/marker-Desert.webp) |
| [Tundra](atlas/streets/street-Tundra.webp) | 31 pairs of uprights | 20 | 39 single | [Striped snow stakes](atlas/streets/marker-Tundra.webp) |

[FICTIONAL] The terrain supports the base and the outer edges of each fallen model. A new cut can lower one end or leave the shaft bridging a hole. The three curves have different heights, thicknesses and slack. Each moves in the vertical plane of its span at 72 steps per second. When a previously unseen change becomes visible, a one-pass fit places the loose ends on the new ground. The test checks the surviving attachment, surface gaps, maximum stretch, repeated impacts and changes while paused.

[FICTIONAL] These are scenery. A formation can drive through a post. Wires use the raster pass and cannot be picked individually. A support falls about one axis and can intersect nearby objects. The game has no electrical network. Lamp glass uses an opaque surface with simulated depth. The three damaged housings replace the intact versions at first ground contact. The chips share the glass sound and debris system.

![Close view of the broken diffuser and reflector in daylight](atlas/streets/daylight.webp)

## Sources

The [reference ledger](../reference/roadside/SOURCES.txt) gives credits, terms, checksums and observations for 25 photographs and two clips. The reference copies stay local. All street models and animations are original.

- [Rural winter lines](https://commons.wikimedia.org/wiki/File:Power_lines_in_winter,_Rural_Minnesota_(25820573247).jpg), [a forest lane](https://commons.wikimedia.org/wiki/File:Forest_road_with_adjacent_power_distribution_lines_-_geograph.org.uk_-_8432765.jpg) and [the close view of a pole](https://commons.wikimedia.org/wiki/File:Wooden_utility_pole.jpg) inform the gaps between posts, crossarms and irregular timber. Compare the [game crossarm](atlas/streets/arm.webp).
- See the dark sloping lines near 0:46 in [Evan Falls’ storm recovery footage](https://www.dvidshub.net/video/625899/utility-workers-repair-damage-power-lines) and the dark wood against grass near 0:26 in [Justin Toledo’s footage](https://www.dvidshub.net/video/707468/hurricane-dorian-power-line-replacement). Compare the [resting pole](atlas/streets/rest.webp). The timing and forces are artistic choices.
- [The rim under the compact fixture](https://commons.wikimedia.org/wiki/File:Small_HPS_street_lamp.jpg), [a fallen light](https://commons.wikimedia.org/wiki/File:A_fallen_street_light_pole.jpg), [a damaged shade](https://commons.wikimedia.org/wiki/File:Damaged_light_donostia.JPG) and [broken opal glass](https://commons.wikimedia.org/wiki/File:Shattered_light_fixture_4.jpg) guided the metal shell and loose fragments. [Cast iron in Quebec](https://commons.wikimedia.org/wiki/File:Green_cast-iron_street_lamp,_Quebec_City.jpg) informed the stepped cap. The mottled fittings reuse the [CC0 metal scan](https://polyhaven.com/a/metal_plate_02).
- [Delineators](https://commons.wikimedia.org/wiki/File:Warth-Hochtannberg-Delineators_with_hole_for_snow_pole-01ASD.jpg), [snow poles](https://commons.wikimedia.org/wiki/File:Snow_Poles_-_geograph.org.uk_-_37340.jpg) and [bollards at a corner](https://commons.wikimedia.org/wiki/File:Bollards_in_Haringey_London_England_1.jpg) informed the street boundaries.

The appearance of U.S. Department of Defense (DoD) visual information does not imply or constitute DoD endorsement.

## Rebuild and check

1. Run `python -B pipeline/hamlet/furnishings.py`. Use the headless editor with `--path . --script res://pipeline/hamlet/pack.gd -- roadside`. The packer writes eleven new silhouettes and three broken variants. The last card uses the existing road sign.
2. [Rebuild the Sandbox pictures](SANDBOX.md#rebuilding-the-pictures) and run **Build.cmd**. Preserve the local preferences.
3. Run `python -B tests/check.py --only utilities roofline preview streets-720 streets-2160 --replay player`. The headless replays exercise the controls and counts. For pixels, run `python -B pipeline/inspect_player.py streets-2160 --name review-streets-2160` and then `python -B pipeline/inspect_player.py streets-film --name review-streets-film` on a secondary display. Use a fresh prefix.
4. Run `python -B pipeline/hamlet/street_atlas.py review` with the matching prefix. It checks both packaged runs, verifies the frame sequence, encodes the silent clip and decodes it before replacing the gallery. Run `node tests/atlas.cjs` with Playwright and Edge to check the controls and chapter offsets.
