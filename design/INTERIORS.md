# Rooms behind the wall

**[FICTIONAL]** Each room is an art layout for an original game building. Floor plans, damage, surfaces, animation and illumination use invented values. An opened house keeps the same gameplay footprint and occupancy rules as before.

These captures document the room changes in release 61. See the [later collapse study](COLLAPSE.md) for the motion, dust and settled surfaces in release 62.

[Compare all 17 street buildings and two lighting tests](atlas/rooms.html). Open the local page, choose a region, drag the divider or hold **B**. Left and right change buildings. Up and down change collections. The links below open individual captures on GitHub.

| Example | Earlier | Revised |
| --- | --- | --- |
| Four occupied floors | [Block](atlas/rooms/estate-old.webp) | [Block](atlas/rooms/estate-new.webp) |
| Shop below a workroom | [Shop](atlas/rooms/shop-old.webp) | [Shop](atlas/rooms/shop-new.webp) |
| Berth and stove | [Lodge](atlas/rooms/lodge-old.webp) | [Lodge](atlas/rooms/lodge-new.webp) |
| Tile, pots and cushions | [Courtyard](atlas/rooms/adobe-old.webp) | [Courtyard](atlas/rooms/adobe-new.webp) |
| Bench and shelving | [Workshop](atlas/rooms/works-old.webp) | [Workshop](atlas/rooms/works-new.webp) |
| One indirect sample | [Narrow filter](atlas/rooms/balanced-old.webp) | [Wider filter](atlas/rooms/balanced-new.webp) |

[![A building opened in Sandbox](atlas/rooms/shop-new.webp)](atlas/rooms/shop-new.webp)

## Try it

From deployment press **F8**, choose **Scenery → City → Housing block**, rotate with **R** and place on open ground. Press **F**, select **Heavy** and Shift-click near the middle of the building. **Period** steps, **K** resumes and **J / L** change speed. After the dust thins, lower the camera on the open side. Click the remaining half to see the contents go with it. **F3** hides the interface. See [the Sandbox guide](SANDBOX.md) for placing people, entering and fortifying an intact building.

The garrison view in a window and the broken building are different stages. Garrisoned people leave on the first wall loss. The new open rooms do not create extra places for squads, change protection or add independent simulation objects.

## How the geometry fits

[FICTIONAL] [The room generator](../pipeline/hamlet/bays.py) describes 108 separate spaces using 24 room types. It fits the back of 17 street models and four production buildings. Each entry in `PLAN` contains one row per storey. The first row is at ground level, with its three entries running across the cut. The sheds leave their existing racks, door workings and support frames in place. Furnishings use actual mesh coordinates. A blanket turns down over the edge of its support, a door can hang open and a broken fixing can leave a frame tilted. The order of the furnished rooms stays fixed for a given model.

[The section cutter](../pipeline/hamlet/sever.py) matches both boxes of each original display case by their complete dimensions. It subtracts exactly 24 source triangles per case, preserves the remaining surface area and checks both sides of the cut. Floor strips include the slope changes in the actual break. The generator verifies the fit of each furniture layout, the direction of the faces, and clearance from the walkable half. Old plaster, small splinters and a few chips can project over the broken edge. The finished assets contain 463,350 room vertices across all 21 open models. The first loss never draws these objects on the departing front. The rear fall and complete collapse use the same geometry in moving groups.

[Room finishes](../code/hamlet/furnish.gdshaderinc) use groups 27–31 for paint and plaster, wood, fabric, hard objects and floor coverings. These colors follow the room into the moving pieces and supported reflection hits. On the standing wall, [the shared building shader](../code/hamlet/wall.gdshaderinc) adds soiling, water tracks, material relief and shelter. Glass chips sample newly baked support heights. No extra objects run on intact streets.

## Measuring diffuse noise

[FICTIONAL] The room with a shelf of pots exposed a speckle pattern in the indirect lighting. At a stationary 1920 × 1080 view the lamp, props and texture stayed fixed when changing the diffuse setting. In the [Balanced pair](atlas/rooms.html#balanced) compare the plaster above and left of the pots. The [Full pair](atlas/rooms.html#full) keeps the same camera with three directions per pixel. These four development images use the same early room geometry, before the plaster and debris pass.

The original PNGs were measured on the 100 × 120 pixel patch starting at (279, 98). Take standard luma weights on 8-bit RGB, subtract a Gaussian field with a five-pixel standard deviation, then measure the standard deviation of the residual. Genuine texture contributes to this local measurement.

| Indirect light | Earlier | Revised |
| --- | ---: | ---: |
| Off, other settings held | 1.18 | 1.18 |
| Balanced | 9.75 | 1.59 |
| Full | 5.75 | 1.35 |

[Light transport](../code/rays/transport.gd) now estimates diffuse light with three spatial steps of 1, 3 and 8 pixels. Sample weights use normal agreement and distance from the local receiving plane. The narrow step alone handles the direct shadow. Surface color, specular highlights and interface pixels are never inputs to this spatial blur. There is no history to drag over a moving subject or a camera cut. [The compositor](../code/rays/lighting.gd) reuses one additional RGBA16F surface, about 63 MiB at 3840 × 2160 for an active indirect pass. The spatial design draws on [Dammertz et al., Edge-Avoiding À-Trous Wavelet Transform for fast Global Illumination Filtering](https://www.uni-ulm.de/fileadmin/website_uni_ulm/iui.inst.100/institut/Papers/atrousGIfilter.pdf). See [the engine notes](ENGINE.md) for timing and limitations.

## Photographs and motion

The [source ledger](../reference/bays/SOURCES.txt) gives authors, licenses, original pages, preview links, checksums and the specific observation for each of eleven studies. Original images remain in the local archive. The geometry and textures in the game are separate.

- [Kortedala living room](https://commons.wikimedia.org/wiki/File:Vardagsrum_50-tal_Kortedala_museum.jpg) and [cabin interior](https://commons.wikimedia.org/wiki/File:Interior_of_a_log_public_use_cabin_%2851079697198%29.jpg) informed props, cloth, bedding, stoves and the way furniture fits against a wall.
- [Auckland workbench](https://commons.wikimedia.org/wiki/File:19th_century_work_bench_with_many_tools%2C_Auckland_-_0858.jpg) informed the bench top, lower shelf and board lengths.
- [Exposed masonry](https://commons.wikimedia.org/wiki/File:Missing_pieces_in_the_wall_of_the_old_abandoned_house.jpg), [uncovered lath](https://commons.wikimedia.org/wiki/File:Demolition_project_plaster_and_lath_remaining_to_be_sheetrocked_over.JPG) and [eave detail](https://commons.wikimedia.org/wiki/File:Homes_in_Need_%2820220127-RD-LSC-0692%29.jpg) informed the torn lining and runoff.
- The [demolition sequence](https://www.dvidshub.net/video/759450/youth-prison-demolished-make-way-readiness-center) is a visual reference for the brief visible structure between the first movement and the dust.

## Rebuild or reproduce

The checked-in assets are sufficient for a normal player build. For an art rebuild use the existing project Python environment and the Godot console tool. Save the current structures first. [The pane survey](../pipeline/hamlet/windows.gd) must follow any change to triangle order. The regular asset pass through [fractures.py](../pipeline/hamlet/fractures.py) also creates the patterns on a fresh checkout. If the original pattern cache is in place, calling only its `register()` reuses the previous glass images.

```powershell
$godot = '.\runtime\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path . --script res://pipeline/hamlet/pieces.gd
python -B pipeline/hamlet/pieces.py
& $godot --headless --path . --script res://pipeline/hamlet/pieces.gd -- pack
& $godot --headless --path . --script res://pipeline/hamlet/windows.gd
python -B pipeline/hamlet/fractures.py
& $godot --headless --path . --script res://pipeline/hamlet/windows.gd -- pack
```

The first pack emits untagged open and moving surfaces. Check the 21 staged pairs under `.work/glass41/staged`, including 568 registered frames and 2,074 individual panes. With the same intact geometry and glass pattern, copy the staged open and loose pairs and `glass.bin` to their matching paths in `assets/structures`. Preserve the intact shells and `fractures.dds` for a room-only pass. The two small production models without opening stages are separate.

```powershell
python -B tests/check.py --only shaders openings destruction glass coatings rubble scenery-720 bays-720 --replay source
python -B pipeline/inspect_player.py bays --name review-rooms
python -B pipeline/inspect_player.py bays-2160 --name review-rooms-4k
python -B pipeline/inspect_player.py bays-light --name review-bounce
python -B pipeline/inspect_player.py bays-film --name review-rooms-motion
python -B pipeline/reels.py bays review-rooms-motion
```

Use new capture names. The GPU review uses the hidden second-display host in [the handoff](HANDOFF.md). The default replay visits the regular Sandbox, places a model, opens the front, records the remaining rooms, removes the rear and checks that the ground is open. The 17 stills share the City map, fixed daylight, High preset and seed 17091. Their collection labels identify where the model is available. The materials in another landscape follow its weather and finish rules.

The separate full-speed film records a block, shop and lodge through both changes at 30 frames per game second. The [local clip](../captures/release61-bays-film/bays.mp4) stays outside the checkout. The [gameplay replay](../code/inspection/bays.gd) and [encoder](../pipeline/reels.py) rebuild it from real frames. The film is silent. Movable groups, the finite set of room arrangements and the separate settled heap remain visible approximations at very close range.
