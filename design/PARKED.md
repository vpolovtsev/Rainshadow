# Street vehicles

In **F8 → Sandbox**, find a parked car in City. Move close with the wheel, press **F**, choose an impact size and click the body. **Ctrl-click** reaches the road under it. **F3** hides the desk.

The [ground comparison](atlas/earth.html) shows the new debris at corresponding moments in the street study. The [new recording](../captures/release57-street/parked.mp4) uses the revised flight and landing effects.

The [offline comparison](atlas/parked.html) has front, rear and damaged views. Drag the line, choose **Earlier** or **Revised**, or hold **B**. Keys **1–9** switch views. The [local 11-second clip](../captures/release56-film/parked.mp4) shows the three changes in motion. It is a fixed-step sequence recorded in the Windows player.

| Body | Earlier | Revised | After the impact |
| --- | --- | --- | --- |
| Saloon | ![Earlier saloon](atlas/street/nose-saloon-old.webp) | ![Short trunk and recessed headlights](atlas/street/nose-saloon-new.webp) | ![Saloon on crater lip](atlas/street/shell-saloon-new.webp) |
| Wagon | ![Earlier wagon](atlas/street/rear-wagon-old.webp) | ![Long roof and quarter window](atlas/street/rear-wagon-new.webp) | ![Wagon with dropped roof](atlas/street/shell-wagon-new.webp) |
| Van | ![Earlier van](atlas/street/rear-van-old.webp) | ![High roof and rear doors](atlas/street/rear-van-new.webp) | ![Van with broken glass](atlas/street/shell-van-new.webp) |

## What to look for

- [DieselFordMondeo’s saloon](https://commons.wikimedia.org/wiki/File:2004_Toyota_Corolla_Saloon_(Front).png) shows how the bonnet, lights and wing turn around one corner. Look for that change in the grille view.
- Rudolf Stricker’s [wagon](https://commons.wikimedia.org/wiki/File:Ford_Focus_II_Kombi_rear_20080313.jpg) and [van](https://commons.wikimedia.org/wiki/File:Ford_Transit_front_20080222.jpg) show the two different roof heights, rear glazing, pressed ribs and relative size of the wheels.
- Compare the fold in [Garitzko’s door photograph](https://commons.wikimedia.org/wiki/File:Damaged_car_door.jpg), the [exposed window openings](https://commons.wikimedia.org/wiki/File:A_burnt-out_car.jpg) photographed by Ibrahim Achiri and [fractured light cover](https://commons.wikimedia.org/wiki/File:Damaged_car_tail_light_seen_in_a_junkyard.jpg) photographed by Shixart1985. Look for the transition from intact clear coat to darker exposed edges.
- See the local records for [vehicle shapes](../reference/kerb/SOURCES.txt), [damaged panels](../reference/panels/SOURCES.txt), [lights](../reference/lamplight/SOURCES.txt) and [street reflections](../reference/hamlet/SOURCES.txt). The thumbnails stay in the separate reference archive.

## [FICTIONAL] Art and simulation

The street models are original approximations. The doors, seats, lights, mirrors, roof rails and wheels are part of each body. The glass is a second surface. The opaque material and hardware reflection hit share the paint palette. Reflections omit the transparent panes and use an approximate compressed shell once the body folds. The existing street generator chooses the parking spaces. The same marking on the map continues to block travel until the plot is cleared.

On impact, the folding surface moves toward the interior, the roof buckles and local colour and gloss change. The screen fracture and flying fragments use a shared pane address. Fragments originate on planes fitted to the curved windows. Four ground samples move the vehicle with the new ground contour, including later cuts. If the event was hidden, the wreck starts at rest. An overlapping new foundation removes the remnant. These are visual approximations. Wrecks have no occupant, simulated engine, secondary collision or effect on navigation.

The Windows release 56 captures and earlier source captures share seed 17091, City, fixed daylight and the same plot locations. In a damaged pair the hit on the new curved body can land a little nearer or farther away. Compare the window openings, paint and silhouette. Small changes in the crater and nearby debris are expected.

## Reproduction

- `python -B pipeline/hamlet/parked.py` builds three local staging files. Run Godot headless with `--path . --script res://pipeline/hamlet/pack.gd -- parked`. The [importer](https://docs.godotengine.org/en/4.8/classes/class_importermesh.html) produces the distance levels. Keep both surfaces and the original plot extents. Commit all three resources.
- `python -B tests/check.py --only parking parked glass destruction shaders coatings --replay source` checks surfaces, contact and lifetime, including the path from the sandbox.
- With a secondary display, use `python -B pipeline/inspect_player.py parked --name street-check` for stills or `parked-film` for frame sequences. Use `python -B pipeline/reels.py parked street-check` after a film inspection. Each run needs a fresh folder name. FFmpeg with libx264 must be on PATH or given with `--ffmpeg`.
- `python -B pipeline/street_review.py` pairs the saved `before56-street` source replay with the release 56 `release56-parked` player replay. The script checks camera sites and frame sizes. The atlas contains quality-95 WebPs, with the native PNGs retained locally. Open the HTML from disk. Tests in `tests/atlas.cjs` cover all nine pairs.
