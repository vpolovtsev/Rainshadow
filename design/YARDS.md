# Beyond the back door

[Compare nine views at 4K](atlas/yards.html) · [Watch four impacts](atlas/yards/release.mp4) · [Sources and credits](../reference/yards/SOURCES.txt)

[![Timber and cloth above a courtyard](atlas/yards/shade.webp)](atlas/yards.html)

## Try the field

[FICTIONAL] Open **F8 → Yards**. Place a stack of hay on a gentle slope and a shade frame a short way downhill. Turn the preview with **R**. Choose **Light** and **Shift-click** an end roll. The game holds the first frame of the cut. Tap **period** to follow the upper roll off its supports, then **K** to let it settle. Switch to **Heavy** for the remaining stack or the shade frame. Try **F9** with the clock held to see shadows move over the folds.

[![Twelve cards in the Yards tab and a stack turned across the grade](atlas/yards/selection.webp)](atlas/yards/selection.webp)

| Film time | What to follow |
| --- | --- |
| 0.0 s | The straw spiral rotates as the upper course loses support. The rest of the stack stays in place. |
| 4.1 s | The next edit clears the surviving rolls. Watch the ones that start on the ground. |
| 7.2 s | Long slats twist away from the posts. Three separate cloth strips turn and settle into the new hollow. |
| 10.3 s | A wheel stop breaks. The parking stripes end at the torn edge of the pavement, and the two parked cars settle on the changed slope. |

## [FICTIONAL] From the road to the back of the plot

The street pass records the doorway side of each property. A second survey tests a rear plot and two side plots against the road, earlier plots, grade, sector boundaries, street furniture and starting areas. It has its own random stream. A narrow corner might take one bed. A wide clearing might have room for several stacks and a log shelter. The survey can leave an unsuitable site empty.

These are two-player results for seed 17091. The count of objects excludes the parked vehicles, enclosing walls and hedges.

| Landscape | Plots | Objects | Look closer |
| --- | ---: | ---: | --- |
| Village | 76 | 229 | [Kitchen gardens](atlas/yards/vegetables-new.webp), [the barn](atlas/yards/farm-new.webp), [cut straw](atlas/yards/hay.webp) and [plastic film](atlas/yards/wrap.webp) |
| Forest | 26 | 50 | [Clearings between cabins](atlas/yards/west-new.webp), [cut ends](atlas/yards/rind.webp) and [reels](atlas/yards/reel.webp) |
| City | 226 | 586 | [Parking bays](atlas/yards/bays-new.webp) with 123 additional vehicles, [freight apron](atlas/yards/goods-new.webp) and [stacked pallets](atlas/yards/stack.webp) |
| Desert | 53 | 137 | [Walled patio](atlas/yards/yard-new.webp), [timber shade](atlas/yards/patio-new.webp) and [clay pots](atlas/yards/vine.webp) |
| Tundra | 29 | 59 | [Tin roofs](atlas/yards/winter-new.webp), [wood racks](atlas/yards/rack.webp) and [storage sheds](atlas/yards/sheds.webp) |

A ten-player City on seed 73066 has 394 plots, 1,059 objects and 182 additional parked vehicles. Each painted row reserves at least one empty space. The ground shader reads two texels per overlapping plot from a 16 m cell index. Gravel, disturbed earth, tile, stall paint and loading stripes sit below the snow, wheel marks and crater layer. The wider opening in the kerb belongs to the parking row.

## [FICTIONAL] What survives a cut

Hay bales, Wrapped bales, Saw logs, Wood shelter, Steel bin, Pallets, Tool shed and Cable reels have solid footprints. Raised bed, Wheel stop, Shade frame and Plant pots leave the path grid open. A partial edit can release individual parts of a solid stack. The remaining footprint stays occupied until the simulation removes the stock record. Loose material does not block movement. Parked vehicles use the [parked car system](atlas/parked.html).

The twelve cards cover 23 meshes and 105,276 triangles across all variants. Each mesh carries a list of separable groups, their bounds and a CPU copy of the surface. Nearby pieces and any unsupported courses separate first. Boards follow their long axis over uneven ground. Their orientation and flight are approximations. The street keeps up to 112 small fragments. Another ground edit can disturb a resting roll or lower the cloth.

A roll uses a short contact simulation at 120 Hz. It samples the ground at both rims, contacts other rolls and can meet the fixed course left behind. The three loose canopy strips each use 75 contact points at 60 Hz. The [dynamic vertex buffer](https://docs.godotengine.org/en/4.8/classes/class_arraymesh.html#class-arraymesh-method-surface-update-vertex-region) carries the moving folds back to the original 29 by 9 surface. Hardware rays use the standing structure, moving rigid fragments and the settled cloth. The moving cloth uses the raster pass. Strips can pass through one another and through falling rafters.

## Visual references

The [study record](../reference/yards/SOURCES.txt) holds credits, source pages, times and checksums for 45 photographs and seven clips. The visual material stays in the local review collection. The game uses original meshes, generated grain, straw, fibre and leaf fields, and existing [surface](../reference/hamlet/SOURCES.txt) and [vegetation](../reference/growth/SOURCES.txt) textures.

* **Field edges.** Compare the enclosed backs of plots at 66.17 s and parking at 451.10 s in the [neighbourhood flyover](https://commons.wikimedia.org/wiki/File:Neighborhood_Drone_Flyover_%28No_Sound%29.webm). The [park flight](https://commons.wikimedia.org/wiki/File:Drone_flight_over_park.webm) at 5.10–20.40 s shows which narrow edges stay legible from above. The [crop survey](https://commons.wikimedia.org/wiki/File:Aerial_Crop_Scouting_Winter_Wheat_with_UAV.webm) at 49.22–147.61 s shows rows breaking into patches. Compare the [bed edges](https://commons.wikimedia.org/wiki/File:Raised_Vegetable_Beds.jpg) and [leaf clusters](https://commons.wikimedia.org/wiki/File:Raised_bed.jpg).
* **Storage.** Compare the [lengths of stacked timber](https://commons.wikimedia.org/wiki/File:Stacked_spruce_logs_beside_a_forest_road_near_Wernigerode%2C_Harz%2C_Germany_%E2%80%93_side_view_of_the_pile.jpg), [split grain](https://commons.wikimedia.org/wiki/File:Tree_rings_close-up.jpg), [cut firewood](https://commons.wikimedia.org/wiki/File:Stack_of_firewood.jpg) and [open reels](https://commons.wikimedia.org/wiki/File:Construction_site_with_large_wooden_cable_drums_and_orange_conduit_for_fibre-optic_installation%2C_Germany.jpg). Watch the [wrapped bale](https://commons.wikimedia.org/wiki/File:Round_bale_wrapping.ogv) at 79.12–83.71 s for the reflection, then 84.37–86.35 s for the mark rotating across its end. Compare [the straw spiral](https://commons.wikimedia.org/wiki/File:Round_hay_bale%2C_partially_eaten.jpg) with [wrinkles in the wrapping](https://commons.wikimedia.org/wiki/File:Silage_bale_tubes.jpg).
* **Street level.** Follow the paint across [parking spaces](https://commons.wikimedia.org/wiki/File:20200925-parking-lined-perpendicular.jpg) and past the [service doors](https://commons.wikimedia.org/wiki/File:Loading_dock.jpg). Look at the shoulders of the [wheel stop](https://commons.wikimedia.org/wiki/File:Broken_concrete_parking_chock_with_exposed_rebar.jpg) and the lid of the [street bin](https://commons.wikimedia.org/wiki/File:Skip_%28dumpster%29_parking_in_residential_area.jpg).
* **Shelter.** Compare [courtyard outlines](https://commons.wikimedia.org/wiki/File:Marrakesch-Luft-1-CTH_kasbah_edit_with_labels.jpg), [the slatted walk](https://commons.wikimedia.org/wiki/File:Pergola_walk_in_the_Jardin_botanique_Roger-Van_den_Hende_2.jpg) and [the rim of a pot](https://commons.wikimedia.org/wiki/File:Terracotta_Pot.jpg). In the [paper curtain clip](https://commons.wikimedia.org/wiki/File:Colourful_paper_stripe_curtain_moves_with_wind_120fps.webm) at 22.41–31.37 s, gaps open and close independently. The [flag animation](https://commons.wikimedia.org/wiki/File:American_Flag.webm) at 1.96–3.91 s is a separate study of a crease changing direction.
* **Snow.** Look at the raised floor in [this timber house](https://commons.wikimedia.org/wiki/File:Overview_of_houses_in_Qeqertarsuaq.jpg), the [sloping roof](https://commons.wikimedia.org/wiki/File:Estonian_winter_firewood.jpg) and the [ribbed shed](https://commons.wikimedia.org/wiki/File:Corrugated_iron_shed.jpg). In the [walk through Nuuk](https://commons.wikimedia.org/wiki/File:Nuuk_Greenland_take_a_walk_with_me.webm), compare the edge of the cleared path at 71.28 s with the piles against walls at 694.80–764.08 s.

## Rebuild and verify

1. Run `python -B pipeline/hamlet/fibres.py` and `python -B pipeline/hamlet/yards.py`. Run the headless editor with `--path . --script res://pipeline/hamlet/pack.gd -- yards`. Keep the part numbers and fabric grid sizes aligned with `topple.gd` and `awning.gd`.
2. [Rebuild the Sandbox cards](SANDBOX.md#rebuilding-the-pictures) if the models change. Run **Build.cmd** and then `python -B tests/check.py --only yards coatings street_rays preview borders shaders yards-720 yards-film --replay player`.
3. Use a second display and a fresh prefix. Run `python -B pipeline/inspect_player.py yards-2160 --name review-yards-2160` and `python -B pipeline/inspect_player.py yards-film --name review-yards-film`. Time a separate live run with `native-yards`. [Review the timings](ENGINE.md#fictional-yard-impacts).
4. The local baseline in `captures/prior73-yards-2160` uses the same cameras with the yard survey disabled. Run `python -B pipeline/hamlet/yard_atlas.py prior73 review` against that archive. The encoder compares all nine camera pairs and requires the two new captures to come from the Windows player. It exports 36 stills and a silent 402-frame movie. Use `node tests/atlas.cjs` with Edge and Playwright to check the divider, detail views and chapter points.
