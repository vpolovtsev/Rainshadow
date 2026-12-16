# Rendering decision · Rainshadow

**Keep the game in Godot 4.8 with Forward+ and Vulkan for the current production pass.** The Windows build can already query hardware geometry for indirect light, contact shadows and reflections while buildings and ground change. Clothing, motion, repeated shapes and the way an object meets its surroundings still give the game away in close views. Changing engines would leave that art work to do.

Open the [reflection comparison](atlas/lighting.html) from a local checkout. Move the divider or press **B** for Screen. The scene buttons select the vehicle at two moments, an empty street, a building before and after an impact, and a controlled test. The [landscape atlas](atlas/index.html) covers variation across the five fields.

[![Wet street, approaching vehicle](atlas/light/arrival-hybrid.webp)](atlas/light/arrival-hybrid.webp)

[Compare the camera profiles](atlas/optics.html). [Lens settings and measurements](OPTICS.md) cover the native camera and the same six views through four treatments.

## [FICTIONAL] Volume lighting

[Under the smoke](PLUMES.md) follows one Sandbox edit in a city block. [Compare the camera views](atlas/plumes.html). Release 75 integrates the [moving volume](../code/atmos/plume.gdshader) at the selected output resolution with a shorter march at distance and above flame height. The fractional final step prevents bands when an adjacent ray needs one more sample. The screen depth limits only the final interval. It cannot move every earlier sample. Smoke age follows the presentation clock. No temporal history, pixel jitter or film grain enters this integral.

### Checking transparency

Hardware lighting uses the depth and normals of solid objects. Applying that change directly to the colour after transparency once drew windows through thick smoke. The [coverage pass](../code/atmos/veil.gd) runs after the indirect filter, compares the opaque and transparent HDR resolves before the shutter correction and shares the resulting weights with diffuse transport, Hybrid reflections and cloud shade. That order matters when the camera moves. The two passes only run with a smoke source and active surface lighting. Balanced already has the viewport scratch image they use. When only cloud shadows or reflections are active a 3840 × 2160 RGBA16F scratch image can cost an additional 63.3 MiB. Coverage is an estimate based on colour change, so a near match between the foreground and background can still admit a surface correction.

The dedicated layer replay holds the same eight columns still, switches between five groups in six alternating tours, discards the first 12 frames per switch and samples 30. Each row in the log contains 180 intervals. In `captures/release75-layer-plumes` the reported viewport GPU medians were 13.75 ms with all three transparent layers hidden, 15.95 with the volume alone, 14.35 for the projected shade alone, 14.32 for heat alone and 16.41 with all three visible. The held view with everything visible measured 16.50 ms median wall time and 19.15 ms at p95. The underlying lights, effects clock and coverage pass stayed active in every condition. These differences do not add linearly.

At the same instant, the replay also compares two areas across lighting settings. Samples that differed by over four of 255 brightness levels between High and the raster control occupied 0.00% of the obscured facade and 6.49% of an exposed wall. Hybrid gave 0.00% and 6.01%. The original artifact affected roughly 29% of the hidden patch in a development image. In the separate 4K morning view, hiding just the projection brightened 5,741 of 230,400 sampled points by more than 0.043. All of those samples returned within 0.02 of the original after restoration.

### Native capture

Two uncapped packaged runs on an RTX 5090, native 3840 × 2160, High with 2× MSAA, Balanced indirect light and Screen reflections. City seed 17091. Every cell gives the first run followed by the repeat in milliseconds. Each view has 45 settling frames and 180 measured intervals. The first five hold the fire at 6.13 seconds. The last three run the field in real time, so elapsed age can vary between tests. See `captures/release75-native-plumes/run.txt` and `captures/repeat75-native-plumes/run.txt`.

| View | Median ms | p95 ms | Highest interval ms |
| --- | ---: | ---: | ---: |
| Side, held | 17.65 / 17.44 | 20.13 / 19.94 | 21.28 / 21.31 |
| Full plume, held | 11.78 / 11.31 | 14.35 / 14.18 | 15.97 / 18.28 |
| Along the street, held | 16.39 / 15.99 | 19.90 / 18.92 | 20.77 / 20.75 |
| Crossing from above, held | 10.58 / 10.54 | 12.91 / 12.51 | 14.30 / 14.46 |
| Bed, held | 17.87 / 17.14 | 20.45 / 19.49 | 22.48 / 20.72 |
| Side, live | 17.53 / 17.15 | 20.44 / 19.37 | 21.48 / 21.22 |
| Block from above, live | 11.41 / 11.37 | 13.83 / 13.85 | 16.49 / 15.77 |
| Along the block, live | 17.08 / 16.73 | 19.76 / 19.84 | 21.03 / 21.96 |

The full-column view and both aerial views met 16.67 ms at p95 here. Several close views and the low shot down the crowded block missed it. The film uses a fixed clock and cannot demonstrate that target. Hardware, background load, scene and lens matter.

### Repeat the first impact

Each process starts fresh. This is the same three-subject [wheel replay](../code/inspection/tyres.gd) used for release 74. The first two numbers in a cell are release 75 and its repeat. The third is a fresh run of the archived release 74 player. Timings are consecutive frame intervals in milliseconds. The archive uses PCK SHA-256 `3EFB24C34E496D7A668D9868670C0096D530959AC1D0B1730F579227B9848AB2`. See `captures/release75-native-tyres`, `captures/repeat75-native-tyres` and `.work/bench-player74/captures/reference-native-tyres`.

| Camera | Before, 28 frames | Peak, first 18 | Following median | Following p95 |
| --- | ---: | ---: | ---: | ---: |
| Truck | 15.62 / 15.04 / 15.39 | 30.55 / 30.09 / 71.53 | 18.21 / 18.33 / 17.03 | 21.06 / 21.10 / 20.30 |
| Crossing | 18.31 / 17.97 / 17.20 | 24.93 / 23.80 / 23.07 | 20.89 / 20.41 / 19.34 | 23.96 / 24.43 / 22.25 |
| Van | 17.16 / 15.69 / 15.34 | 20.11 / 21.38 / 19.17 | 17.89 / 17.77 / 16.75 | 20.43 / 20.38 / 19.74 |

In this series the median after the truck impact rose by 1.18–1.30 ms compared with the archive. The first peak in the archived run was unusually high. It is a single interval in a new process and does not establish a sustained gain. This PC was in use and the runs shared it with other applications. Compare the pre-impact figures before drawing conclusions across different sessions.

### Tracing a single edit

`python -B pipeline/inspect_player.py trace-impact --name your-first-trace --timeout 540 --reserve-mb 4608` records the 4K route. Use `trace-impact-720` to repeat it at 1280 × 720. These developer-only replays add a [timer](../code/inspection/impact_cost.gd) around the usual three camera moves. The normal game and `native-tyres` leave the trace disabled.

- `HIT` reports the raw interval between two renderer callbacks. Zero is the frame the test sent the edit. The field can consume it on a later update.
- Each `COST` row gives a relative frame number, total milliseconds and three consecutive intervals. The intervals run from the previous completed draw to the start of scene processing, from there to the draw signal and from the draw signal to the callback. The first interval includes input. The middle interval includes scene work and waits on other threads.
- The next columns are the rendering setup, viewport CPU and GPU times from [RenderingServer](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-gpu). Hardware timestamps can arrive several frames late. Inspect the surrounding window. These values overlap the earlier intervals, so adding them would double-count work.
- The final three counters track new surface, draw and specialization pipelines. A nonzero count shows creation activity. It does not establish that the renderer blocked that frame. See [Godot’s pipeline compilation notes](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html).

### [FICTIONAL] First edit across three builds

On the same RTX 5090, at native 3840 × 2160, High with 2× MSAA and hardware ray queries, I ran fresh packaged processes in the order 74, 75, 76, 76, 75, 74. No project editor, other Rainshadow player, export, test suite or local movie encoder ran alongside them. Windows reported about 27–28 GiB of available commit at the start of each run. These are short local samples. They do not control driver caches, background tasks or temperature. The labels `cold` and `return` in the capture paths indicate pass order. No caches were manually flushed.

| Release and pass | Truck before | Truck peak | Truck after | Truck p95 | Crossing peak | Van peak |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 74 · first | 9.16 | 21.99 | 10.44 | 10.79 | 12.91 | 10.64 |
| 74 · return | 9.17 | 22.39 | 10.50 | 10.88 | 12.62 | 10.94 |
| 75 · first | 9.31 | 54.81 | 11.22 | 11.59 | 14.20 | 15.59 |
| 75 · return | 9.30 | 21.51 | 11.21 | 11.53 | 15.97 | 12.06 |
| 76 · first | 9.29 | 25.00 | 11.21 | 11.47 | 17.15 | 13.53 |
| 76 · return | 9.31 | 22.55 | 11.19 | 14.75 | 17.39 | 15.80 |

The two truck medians cover 28 frames before and 140 frames after the first 18-frame window. All peaks refer to the 18-frame windows on their respective passes. The values are milliseconds. See `.work/bench-player{74,75,76}/captures/{cold,return}-native-tyres/run.txt`. The archived player hashes are

- 74 · `3EFB24C34E496D7A668D9868670C0096D530959AC1D0B1730F579227B9848AB2`
- 75 · `6031487670B709E797302876A8839360229EF45B4E5773AFF85475B1463DBB6D`
- 76 · `2888DD62EA7007E546A7364E0E8A659DF1BFA914E94FB562866E3355D93FAFE7`

The truck peak recurs in all three builds. The earlier 71.53 ms observation in 74 did not repeat. During a separate period with very little free physical memory, the first truck peaks were 496.51 ms in 74 and 539.67 ms in 75. See `.work/bench-player74/captures/again2-native-tyres` and `captures/clear75-native-tyres`. Both runs recovered. A separate smoke run stopped at the commit guard and has no result. The trace cannot attribute those two stalls to a particular cause.

Two additional instrumented 76 runs bracketed the sequence. The first peak of 49.49 ms included 14.67 ms between process and pre-draw and 34.76 ms from pre-draw to the callback. The return peak of 28.87 ms included 18.22 and 8.34 ms in those intervals. Both showed 18 new surface pipelines and 33 specializations on the peak frame. Neither had a nearby viewport GPU sample above 11 ms for that truck. See `.work/bench-player76/captures/{baseline,new}-trace-impact`. These traces show that a frame can miss the 16.67 ms budget even while its GPU pass fits.

### Release 76 smoke and fire

Two more fresh processes ran `native-plumes` in the same conditions. Paths end in `{cold,return}-native-plumes`. No diagnostic trace was active. The measurements include the streaks and falling flakes in the packaged player.

| View | Median ms | p95 ms | Highest interval ms |
| --- | ---: | ---: | ---: |
| Side, held | 10.55 / 10.60 | 10.78 / 10.85 | 11.06 / 16.43 |
| Full plume, held | 6.78 / 6.68 | 7.89 / 7.01 | 8.16 / 8.41 |
| Along the street, held | 9.90 / 9.87 | 11.15 / 11.24 | 13.42 / 11.79 |
| Crossing from above, held | 6.35 / 6.36 | 6.58 / 6.59 | 6.73 / 6.82 |
| Bed, held | 10.28 / 10.23 | 10.52 / 10.48 | 10.64 / 10.55 |
| Side, live | 10.44 / 10.41 | 10.71 / 10.65 | 11.02 / 10.82 |
| Block from above, live | 6.92 / 6.94 | 7.15 / 7.16 | 7.29 / 7.35 |
| Along the block, live | 10.28 / 10.30 | 10.50 / 10.55 | 10.71 / 10.74 |

All the medians and 95th percentiles here fit a 60 Hz frame. These windows start after the edit. They do not include the first contact above or guarantee that the rest of a match will keep that pace.

### [FICTIONAL] Moving the first edit off the busy frame

For a visible loss immediately followed by a ground cut at the same point, wait for that cut before fitting the loose body to the terrain. A separate loss, a quiet reveal and a vehicle appearing out of view must still fit immediately when shown. The field and the view both use the strip grid, but each keeps its own break mask. Sorting the view's small candidate list preserves the previous reverse creation order even on a cell boundary.

During the loading screen the game submits the real stone, asphalt and exposed surface formats once. The hardware lighting scene can prepare up to three nearby body surfaces each frame. It stops at five total additions, uses the existing CPU streams and publishes no transforms until the shape is visible. An immediate edit gets the same cached key, with no queue wait. The 16 sections of each loose tread share eight unit cube corners, which avoids having to ask a new BoxMesh for its vertex buffers on a busy frame.

With the same native settings as above, the uninstrumented source run `captures/clean77-native-tyres` had peaks of 16.35, 15.21 and 15.66 ms. The 140-frame medians were 11.44, 13.36 and 11.24 ms. In `captures/clean77-trace-impact`, the first click interval was 22.00 ms including 17.48 ms up to the end of input. That timing includes the preceding trace sample. Two frames later the 14.85 ms interval includes the changed geometry and six new surface pipelines. A single sub-budget pass is insufficient evidence of a reliably smooth first frame.

#### Packaged release 77a

Three more native 4K launches used the same settings and player hash `0F43D665A507EC4297818074C5AC8893FA507C233BF9C3BB81064A2859321E91`. Each launch had a fresh process. The middle one used the diagnostic trace. Other Rainshadow builds, tests and encoders were idle during these windows.

| Capture | First input ms | Truck peak | Truck p95 | Crossing peak | Crossing p95 | Van peak | Van p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `fresh77a-native-tyres` | 4.52 | 19.10 | 13.00 | 16.54 | 15.41 | 12.80 | 12.74 |
| `fresh77a-trace-impact` | 2.52 | 14.29 | 13.98 | 15.84 | 17.56 | 15.48 | 13.21 |
| `repeat77a-native-tyres` | 23.18 | 39.65 | 13.73 | 18.15 | 15.42 | 15.91 | 13.83 |

The peak covers 18 frames and p95 covers the following 140. The packages still dropped frames. In the middle run the first visible change took 10.02 ms in process and 4.15 ms from pre-draw to return. Six surface pipelines appeared with 29 specializations. The GPU measurement near that frame was 10.04 ms and may reflect an earlier frame. System commit headroom fell to 4.54 GiB in the final test. The 23.18 ms input interval includes the simulated pointer move, button down and release. There is no evidence here to assign all of it to any one step.

### Working memory

The [inspection runner](../pipeline/inspect_player.py) records the hidden child process’s peak commit and samples available system commit in `memory.txt`. Add `--reserve-mb 2304` to stop that replay if the sampled margin falls below 2,304 MiB. The optional check does not change the display or the player's settings. Allocation errors that occur before the game writes its log are now reported using the engine log. Two development runs reached the Windows commit limit. Neither counts as a successful capture. All final comparison images and the film came from complete, separate packaged runs.

| Packaged replay | Peak process commit in GiB |
| --- | ---: |
| 720p Sandbox | 7.45 |
| 1080p film | 7.61 |
| Native 4K block | 8.90 |
| Native 4K full survey | 8.67 |

The numbers are for one Windows PC. Process commit differs from active physical memory and dedicated video memory. The two comparisons use the same render scale. The loaded model set, current view and scene history can change the peak. See [aircraft loading](#fictional-aircraft-loading) for the startup change.

## [FICTIONAL] Aircraft loading

The [model library](../code/flight/hangar.gd) starts empty. At the front of a production queue, or when a pointer enters the aircraft’s card in Studies or Sandbox, Rainshadow asks Godot to [load the original scene in the background](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html). The scene stays cached across previews, matches and rematches. A direct selection with no advance notice may still wait for a first read. The renderer gives each instance an independent transform and the same material overrides it had at startup in release 74. Order, cost and match timing stay unchanged.

The [loading regression](../tests/hangar.gd) checks a cold field, repeated requests, all eight original scenes, independent instances, immediate selection and a close with two unfinished requests. Run `python -B tests/check.py --only hangar wear air --replay source` after import. A cold field keeps all eight scenes out of the resource cache. The actual savings depend on the renderer and driver.

## [FICTIONAL] Wheel impacts

[Compare the same street views](atlas/tyres.html) and see [how loose rubber and metal are animated](TYRES.md). Two new processes ran the exported Windows player on the RTX 5090 at native 3840 × 2160, High, 2× MSAA, Balanced indirect light, Screen reflections, seed 17091. The uncapped Sandbox test uses the normal camera and a single Ruin edit on a fresh subject at each stop. The first vehicle in each process pays for any resources still missing after load. Each pair lists the first and second run in that order.

| Subject | Median before, 28 frames (ms) | Peak from click, 18 frames (ms) | Following median, 140 frames (ms) | Following p95 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Truck | 9.19 / 10.07 | 24.25 / 23.25 | 10.58 / 10.59 | 11.48 / 11.35 |
| Crossing | 10.51 / 10.53 | 16.00 / 14.06 | 12.47 / 12.52 | 13.33 / 13.35 |
| Van | 9.38 / 9.20 | 12.49 / 14.94 | 10.23 / 10.35 | 11.43 / 11.07 |

The truck still exceeded a 16.67 ms frame in both runs. No frame in the subsequent 140-frame windows exceeded 15 ms. These are short local measurements. Hardware, background load, camera and scene density matter. Open `captures/release74-native-tyres/run.txt` and `captures/repeat74-native-tyres/run.txt` for the individual intervals and engine counters. Reproduce with `python -B pipeline/inspect_player.py native-tyres --name verify-wheel-time`.

### Development measurements

A source run with temporary timers reached 166.20 ms on the first truck. Of that, 85.46 ms passed in the retirement call and 29.32 ms in lighting preparation. The game now draws a single model behind the opaque startup screen for one frame and builds the wheel picking triangles there. The model never enters the match. The lighting pass reads a compressed copy of 428 rigid surfaces with 747,414 positions instead of requesting those arrays from the renderer during impact. A source check compares each point and index to the visible mesh. The loose band uses short moving segments around its centreline.

In a later instrumented run, retirement took 2.36 ms and lighting preparation took 8.80 ms. First-impact surface compilations fell from 48 to 24. These timers were removed for the release. Their individual values include waits on other work and cannot predict the player frame time.

For a source-to-source comparison, the same replay drove the release 73 art and the final release 74 tree from the portable editor. The first truck peaked at 114.62 and 89.22 ms with the earlier art, then at 27.60 and 23.66 ms with the new art. The crossing peaked at 31.39 / 30.50 ms earlier and 15.68 / 14.74 ms later. The van peaked at 24.16 / 27.20 ms earlier and 18.37 / 13.47 ms later. The earlier van also had one 121.66 ms frame in the following window. Before the truck, median frame intervals were 12.46 / 13.78 ms earlier and 9.16 / 9.39 ms later. The different baseline speeds mean this comparison cannot isolate the contribution of the loading changes. The local capture prefixes are `prior74`, `warm74`, `after74` and `steady74`, all with the suffix `-native-tyres`.

## [FICTIONAL] Yard impacts

[Compare the five landscapes](atlas/yards.html) or read the [garden and service yard notes](YARDS.md). The same Windows PC ran the two packaged players consecutively on High, native 3840 × 2160, RTX 5090, 2× MSAA, Balanced indirect light and Screen reflections. Both runs used seed 17091 and no frame cap. The populated run sampled 600 frames. The other views sampled 96 apiece. The camera moves during measurement.

| View | 72 FPS | 73 FPS | 72 median ms | 73 median ms | 72 p95 ms | 73 p95 ms | Ray instances 72 → 73 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| City overhead | 139.5 | 140.5 | 7.156 | 7.033 | 7.881 | 7.916 | 585 → 685 |
| City on foot | 70.0 | 71.5 | 14.235 | 13.970 | 15.068 | 14.731 | 871 → 1,030 |
| City vehicle | 75.4 | 76.3 | 13.246 | 13.089 | 13.914 | 13.803 | 916 → 1,095 |
| 64 formations | 101.0 | 99.3 | 9.619 | 9.741 | 12.225 | 12.361 | 1,900 → 1,966 |

The timed yard build preceded a correction that preserves the placement of road covers beside parking bays. The 4K yard atlas and its movie use the corrected build.

The small frame-rate differences fall within the spread between runs on this machine. The older results below illustrate the size of that spread. Each new City view includes more visible geometry. A moving camera, other software and the GPU clock can all change the result. Use the local `captures/control73-*` and `captures/after73-*` reports for a paired comparison.

The live Sandbox run uses **Ctrl-click** on the ground at the centre of each item with **Heavy** selected. It measures time between rendered frames while the game continues. Each run samples the median of the previous 20 intervals, the longest interval in the first 18 frames from the click, and the 95th percentile over the next 96 frames. Both passes use freshly generated fields in a new process. Inspect the `HIT` lines in `captures/after73-native-yards/run.txt` and `captures/repeat73-native-yards/run.txt` to see which frame took longest.

| Location | First peak ms | Repeat peak ms | Repeat baseline ms | Repeat following p95 ms |
| --- | ---: | ---: | ---: | ---: |
| Village · Hay | 37.31 | 15.62 | 8.29 | 10.91 |
| Village · Beds | 18.95 | 12.07 | 7.52 | 8.82 |
| Village · Wrap and byre | 59.92 | 29.14 | 9.41 | 12.17 |
| Forest · Saw logs | 27.85 | 10.95 | 9.00 | 11.56 |
| Forest · Shelter | 31.68 | 12.06 | 7.81 | 10.73 |
| City · Bay | 61.76 | 18.34 | 10.28 | 12.87 |
| City · Pallets | 42.94 | 15.95 | 8.54 | 10.85 |
| Desert · East shade | 20.43 | 19.38 | 7.65 | 10.37 |
| Desert · West shade | 20.25 | 20.45 | 7.28 | 9.69 |
| Tundra · Shed | 10.32 | 10.76 | 8.92 | 11.32 |
| Tundra · Reels | 11.55 | 11.83 | 9.86 | 12.16 |

A single edit beside a byre can dent the grade, release wrapped bales, break the enclosing hedge, open the building, scatter glass and trigger a new lighting survey. In a development run that edit peaked at 54.98 ms. Reusing the hedge's existing CPU geometry, preparing the wall groups and contact table at load, and retaining the rubble streams moved several reads out of the first cut. All yard models keep the local indices and CPU positions used for their fragments and [triangle picking](https://docs.godotengine.org/en/4.8/classes/class_trianglemesh.html). The lighting cache uploads the prepared groups when they are needed. Some simultaneous cuts still exceed the 16.67 ms budget for a sustained 60 fps.

## [FICTIONAL] Light over the valley

[Over the ridge](SKY.md) explains the sky and far terrain layers. [Compare the results](atlas/skyline.html) or [watch the time-lapse](atlas/skyline/day.mp4). The cloud and air effects use the normal graphics pipeline and a compute pass. Nearby shadows, diffuse lighting and hybrid reflections keep their existing ray paths.

The following High runs used the same RTX 5090, native 3840 × 2160, two samples per pixel, seed 17091, Balanced diffuse light, Screen reflections, sun rays and an uncapped Windows player. Timing was measured outside the video and image capture runs. The 64-formation sequence contains 600 measured frames with 1,912 ray instances. Each City view contains 96 measured frames. The camera and scene continue moving, so individual runs vary.

| Camera | Release 71 FPS | Release 72 FPS | 72 median ms | 72 p95 ms |
| --- | ---: | ---: | ---: | ---: |
| 64 formations | 113.4 | 113.4 | 8.456 | 10.627 |
| City overhead | 160.4 | 157.0 | 6.367 | 6.531 |
| City on foot | 80.4 | 77.4 | 12.849 | 12.977 |
| City vehicle | 85.9 | 83.1 | 12.038 | 12.156 |

The three City views cost roughly 0.15 to 0.43 ms more at the median in this sample. These are short runs on one high-end adapter. Longer play, different settings, other GPUs and a migration to another engine remain unmeasured by this comparison. Local reports are in `captures/after71-crowd`, `captures/after71-native-city`, `captures/after72-crowd` and `captures/after72-native-city`.

## [FICTIONAL] Live ground edits

The player still runs in Godot 4.8. Windows builds with the x64 Visual Studio C++ tools use a small [GDExtension](https://docs.godotengine.org/en/4.8/engine_details/engine_api/gdextension/what_is_gdextension.html) for terrain contacts. A fresh checkout without those tools keeps the script implementation. The native path reads the same contours, roads, crossings, depression profiles and grit. It has its own copy of the height changes for each field, including the F4 study. The shaders draw the same triangles, with the same material maps and detail levels. No fragments are skipped or deferred.

**Building.** [Build.cmd](../Build.cmd) calls [the compiler step](../pipeline/grade/build.cmd). It obtains the C header from the portable editor with `--dump-gdextension-interface`. The [bridge](../pipeline/grade/bridge.cpp) uses the standard single-precision Windows x86-64 ABI. Its method signatures and type sizes come from the same release's `--dump-extension-api`. The [math](../pipeline/grade/surface.hpp) has no dependency on an external SDK for Godot. The local compiler and editor generate the DLL, manifest and UID under `code/native`. They stay out of source control. Keep **rainshadow_grade.dll** alongside the EXE and PCK when copying a build produced with the extension. A machine that previously built it and subsequently lost the compiler keeps its existing local copy. Use `-- --script-ground` on the player for a comparison with the script path.

**Surface parity.** The headless `grade` case compares height, excavation and distance from the road edge at 113,057 locations. It exercises all five regions, the centre circle, paths near bases, ramps, mixed road widths, signed cell boundaries, dense repeated edits and private study histories. The two paths returned identical results at Vector3 precision for this set. The timed query loops took 901 ms in script and 72 ms through the extension in the first development run. This measures contact queries alone.

**Lighting.** The ray scene now replaces entries for individual paths, surface chips, poles and cut borders. Newly generated stone and pavement share CPU vertex and index buffers with the lighting pass. A window particle or moving flake has a vertex-shader path, so the static cache leaves out its bind pose. Large construction changes and camera movement beyond 16 m still refresh the neighbourhood. The `street_rays` case checked 50 snapshots against fresh scene walks at the same anchor. It also matched 60 loose meshes against their uploaded geometry. Preparing concrete samples and split-plant materials when the map loads reduces the cost of the first break.

### December 15, 2026 · City, High, 3840 × 2160

These runs used seed 17091 on a single RTX 5090 with hardware ray queries. The uncapped Sandbox replay sent 12 live **Heavy** ground clicks, two at each of six crossings. The twenty preceding frames establish each baseline. For each click the replay records the slowest of 18 frames including the input, then the 95th percentile of the following 96 frames. No images were saved during the timed intervals. Times below are milliseconds. A 60 Hz display has about 16.67 ms per frame.

| Run | Baseline range | Median of 12 peaks | Worst peak | Hits within 16.67 ms | Following p95 range |
| --- | ---: | ---: | ---: | ---: | ---: |
| 68 source with timing replay | 7.56–10.71 | 30.07 | 60.08 | 0/12 | 9.76–14.02 |
| 68b source, native contacts | 7.24–10.33 | 13.22 | 32.65 | 8/12 | 9.49–12.93 |
| 68b player, script contacts | 7.35–10.80 | 21.32 | 28.81 | 3/12 | 9.34–12.76 |
| 68b player, native contacts | 7.23–10.01 | 12.41 | 31.56 | 10/12 | 9.12–14.49 |

The two exported runs isolate the sampler in the same binary. The median peak dropped by 42%. The native run still had a 31.56 ms spike on the third hit and 22.72 ms on the tenth. The script run had a lower single worst peak. These short captures cannot establish a worst-case rate across systems or large battles.

Local logs are under `captures/measure68b-native-cuts`, `measure68h-native-cuts`, `release68b-native-cuts-script` and `release68b-native-cuts`. Run `pipeline/inspect_player.py` with `native-cuts` or `native-cuts-script` and a fresh `--name` on the hidden secondary display. The fixed-step comparison uses `corners-2160` and `corners-script-2160`. The [crossing gallery](atlas/corners.html) shows the original geometry and timing.

Of 21 paired 4K player views, 14 were byte-identical, including both settled cuts and the view in flight. Across the other seven the largest mean absolute RGB difference was 0.42 on a 0–255 scale, looking along the street. Lighting builds local terrain tiles on a time budget. These captures wait a fixed number of displayed frames after moving the camera, so the two samplers can finish different numbers of tiles by the time a frame is saved.

## In the player

**F5 → Reflections** controls the effect. **Screen** is the default on High. **Hybrid** combines screen-space reflections and a local hardware ray query. The change is easiest to see in rain near a building or a vehicle. **Off** removes both local techniques. Sky lighting remains. Old saved On and Off values map to Screen and Off. A device without ray queries falls back to Screen for a saved Hybrid choice. Fast bypasses the optional passes without erasing the preferences.

**Indirect light** and **Sun shadows** switch independently of reflections. Balanced uses one diffuse direction per covered pixel. Full uses three. A depth and normal filter integrates this incoming light. Standard sun shadows still cover distant terrain. The separate fog control changes scattering in the atmosphere.

| Profile | Native anti-aliasing | Lighting |
| --- | --- | --- |
| Fast | FXAA | Raster with the optional effects bypassed |
| High | TAA by default, FSR 2 or 2× MSAA | Independent controls, Balanced indirect by default |
| Cinematic | TAA by default, FSR 2 or 4× MSAA | The same controls, finer terrain and surface detail |

The [moving image test](SAMPLING.md) measures shimmer while the lens moves at less than one pixel per frame. The input and output sizes stay equal. Both temporal modes can soften fine details. MSAA keeps the frame independent of its predecessors. No setting generates frames. The camera adds grain only through active night vision. Screen capture compression can still obscure fine motion. Compare with native play.

## How the renderer works

[FICTIONAL] The light transport, surface response, material proxies and view ranges are authored visual approximations.

- [Device support](https://docs.godotengine.org/en/4.8/classes/class_renderingdevice.html) is checked at startup. The [compositor](https://docs.godotengine.org/en/4.8/tutorials/rendering/compositor.html) runs the project’s own compute passes before and after transparent drawing. [Lighting](../code/rays/lighting.gd) takes the live render buffer size. [Transport](../code/rays/transport.gd) reconstructs positions from depth and the current lens. Ordinary CPU-only tests cannot validate these passes.
- [Scene collection](../code/rays/scene.gd) follows moving meshes, opening doors, construction, falling panels and local elevation edits. [Structure](../code/rays/structure.gd) reuses bottom-level geometry across repeated instances. A painted solid appends vertex colors, texture coordinates and material tags after the position data. A negative alpha in the ray material table encodes that solid’s vertex count. The ordinary top-level visibility mask stays intact.
- For visible reflections, the forward renderer already has detailed on-screen color. Hybrid checks secondary hit position and depth. At the screen edge or behind intervening geometry it evaluates local shading with a sun visibility test. It uses the original triangles, [shared regional finish](../code/hamlet/district_palette.gdshaderinc), filtered material arrays and authored paint on supported buildings. [Godot’s texture bridge](https://docs.godotengine.org/en/4.8/classes/class_renderingserver.html) exposes the existing sRGB arrays. The pass reads only its own resolved color pixel and needs no extra full-resolution history.
- This is a hybrid raster renderer. It does not provide complete path tracing. The gloss ray fades with camera and hit distance, excludes rough materials and replaces a bounded estimate of reflected sky. Some small or distant objects, fully transparent layers and foliage are missing from the query scene. Figures use simplified moving shapes. Seats, lit rooms and second reflections have approximations. Expect differences at thin geometry, occlusion boundaries and under transparent smoke. Built-in screen reflections remain part of Hybrid.

## Interior light and 4K cost

**[FICTIONAL]** Release 61 adds a geometry-aware three-step filter for indirect light. [Two pairs of held frames](atlas/rooms.html#balanced) isolate it on a shelf with very little background texture. The [room study](INTERIORS.md) explains the metric and [shader](../code/rays/transport.gd). The original linear lighting buffer alternates with a second RGBA16F buffer. At native 4K that scratch surface occupies about 63 MiB. The lighting integration is entirely spatial. It preserves the current-frame image without carrying a history across camera moves.

On the same RTX 5090, 96 intervals per lens, seed 17091, native 3840 × 2160. The baseline was the release 60 packaged player. The comparison ran the development build with the revised filter. The timings include the whole game and minor differences in the number of visible instances. They give a rough estimate of the cost. The later packed player has a separate verification run.

| Preset and lens | Earlier p95 ms | Revised p95 ms | Revised average FPS |
| --- | ---: | ---: | ---: |
| High, command | 5.627 | 5.887 | 174.5 |
| High, person | 10.822 | 11.196 | 91.5 |
| High, column | 10.149 | 10.549 | 98.8 |
| Cinematic, command | 7.568 | 7.807 | 132.9 |
| Cinematic, person | 13.286 | 13.912 | 75.1 |
| Cinematic, column | 12.402 | 12.641 | 81.9 |

High used Balanced indirect light and Screen reflections. Cinematic used Full and Hybrid. Source and earlier player logs are under `captures/timing61-{new,old}-native-{rt,cinema}`. These short camera tests cover a specific scene and device. Measure a moving battle separately, especially for worst-case frame times. A spatial filter can still leave a soft blotch in a deep recess or spill light between nearly coplanar faces.

## What was checked

The Windows release 54 inspection used a GeForce RTX 5090 at 1920 × 1080, seed 17091, High, rain and fixed daylight. Five scenes were paused for a Screen → Hybrid → Screen comparison. The two Screen captures match across every RGB pixel in each scene. The native test also examined a grid of 32,400 pixels per image. It counted a change when any channel moved more than 0.025 on a scale of zero to one.

| Scene | Samples changed by Hybrid | Control drift |
| --- | ---: | ---: |
| Empty wet street | 881 | 0 |
| Vehicle approaching | 261 | 0 |
| Vehicle passing | 193 | 0 |
| Frontage | 284 | 0 |
| Breach | 229 | 0 |

The controlled sample places a colored test card completely outside the field of view and checks its image on a glossy tile. Removing the card restored the center sample to the sky color. The test card belongs only to the inspection. The [paired frames](atlas/lighting.html) preserve the original RGB pixels. Only the explicitly marked **Changes ×4** view amplifies differences. These fixed-step captures prove a visible change. Frame timing uses a separate uncapped run.

## Frame times

### Crew detail · releases 70a and 71

[FICTIONAL] These repeat the same two native High paths on the RTX 5090. The populated run uses 60 added formations for 600 frames. Each rainy City view uses 96 frames. The sampler and ray settings stayed in place. The comparison includes the new fitted models, hair fields, surface shading and microphone motion.

| 3840 × 2160 | 70a average FPS | 71 average FPS | 70a p95 ms | 71 p95 ms |
| --- | ---: | ---: | ---: | ---: |
| 64 formations | 111.4 | 113.4 | 10.93 | 10.59 |
| City command | 159.5 | 160.4 | 6.45 | 6.41 |
| City on foot | 80.7 | 80.4 | 12.58 | 12.64 |
| City column | 85.8 | 85.9 | 11.71 | 12.08 |

The results are close on this machine. Small differences in a single pair of runs can come from other GPU activity or the number of visible props. The column view had 931 ray instances at the end of the first sample and 903 in the second. Both populated samples ended at 1,912. The logs are in `captures/before71-crowd`, `captures/after71-crowd` and the matching `native-city` runs.

### Lower background load, native 3840 × 2160

Each cell reports **average FPS / p95 frame interval in milliseconds** on the RTX 5090. These are consecutive Windows player inspections, with 6–21% GPU use just before each launch. All use real-time updates and uncapped presentation. There are 96 intervals per camera. Use these short runs to check for regressions. Longer matches and different machines still need testing.

| Windows release and settings | Command | On foot | Vehicle |
| --- | ---: | ---: | ---: |
| 52 · High · Screen | 162.8 / 7.68 | 83.5 / 13.31 | 91.0 / 12.11 |
| 53 · High · Screen | 162.6 / 7.05 | 83.9 / 12.69 | 88.6 / 12.44 |
| 55 · High · Screen | 163.6 / 6.96 | 83.2 / 13.20 | 87.8 / 12.53 |
| 55 · High · Hybrid | 159.5 / 7.47 | 82.5 / 13.16 | 88.7 / 12.14 |
| 55 · High · Screen · City rain | 149.1 / 7.71 | 76.3 / 14.29 | 81.5 / 13.31 |
| 55 · High · Hybrid · City rain | 148.4 / 7.76 | 71.5 / 16.00 | 76.9 / 14.64 |
| 55 · Cinematic · Full · Hybrid | 112.6 / 9.26 | 66.4 / 16.29 | 71.8 / 15.01 |
| 56 · High · Screen | 162.9 / 7.11 | 83.3 / 13.14 | 88.6 / 12.42 |
| 56 · High · Hybrid | 161.6 / 7.32 | 83.9 / 13.16 | 87.6 / 12.78 |
| 56 · High · Screen · City rain | 146.7 / 7.98 | 77.4 / 13.89 | 81.2 / 13.45 |
| 56 · High · Hybrid · City rain | 144.9 / 7.86 | 76.5 / 14.25 | 81.0 / 13.43 |
| 56 · Cinematic · Full · Hybrid | 118.4 / 9.56 | 66.4 / 16.51 | 72.3 / 15.05 |

The release 55 populated field with 64 moving formations delivered **100.4 FPS / 12.94 ms** over 600 frames. The closest High result to the 16.67 ms target was the City infantry camera in rain with Hybrid on. Screen remains the default. The old builds show how much variation comes from contention for the same device. See `captures/idle55-*`, the earlier packages’ runs under `.work/release-53/captures/idle55-old52` and `.work/release-54/captures/idle55-old53`, and `.work/release-54/load-idle55.txt`.

Release 56 with the [new cars](PARKED.md) recorded **99.5 FPS / 12.90 ms** over 600 frames in the same populated test. See `captures/idle56-*` and `.work/release-54/load-idle56.txt`. There was no other Rainshadow test or build running during these performance samples. Changes of a few frames per second are inside the variation seen between short runs. The demanding Cinematic follow camera has little time left for a larger scene. Keep High as the initial profile.

### Settled terrain · release 57

These are native 3840 × 2160 Windows player runs on this RTX 5090. The same Village seed, four starting formations and camera points were used in both builds. The High and Cinematic tests run `soil` and `soil-full` with no frame cap, no temporal AA and scale 1.00. They measure a settled field. The [recordings](EARTH.md) cover motion separately.

| Preset and view | Frames | Release 56 FPS / p95 ms | Release 57 FPS / p95 ms |
| --- | ---: | ---: | ---: |
| High, crater | 300 | 95.4 / 11.54 | 96.4 / 11.06 |
| High, close soil | 240 | 88.8 / 12.50 | 92.5 / 11.65 |
| Cinematic, crater | 300 | 78.2 / 14.24 | 75.5 / 14.97 |
| Cinematic, close soil | 240 | 75.2 / 14.55 | 70.5 / 15.40 |

All recorded frames used the hardware ray path. The camera spans were 9.90 m and 3.25 m. Each number represents one short run and includes ordinary load variation. High stayed above 88 FPS across this set. The new Cinematic close view took about 0.85 ms longer at p95. Logs are in `captures/before57-soil*` and `captures/release57-soil*`.

### Shared GPU, native 3840 × 2160

Each cell shows **average FPS / p95 frame interval in milliseconds**. These are four consecutive runs on one RTX 5090 with a background workload. Just before the launches, GPU utilization varied from 56% to 71%. The older packages use their original scenery. All runs use High with real-time updates and 96 measured intervals per view. The close views follow moving subjects. The simple mean FPS and p95 need not describe the same experience.

| Windows package | Command | On foot | Vehicle |
| --- | ---: | ---: | ---: |
| 52, Screen | 71.2 / 20.71 | 46.3 / 23.79 | 33.4 / 37.55 |
| 53, Screen | 80.1 / 16.15 | 37.7 / 34.64 | 41.8 / 30.74 |
| 54, Screen | 77.5 / 16.71 | 41.4 / 28.41 | 42.1 / 29.97 |
| 54, Hybrid | 72.9 / 21.80 | 36.1 / 30.16 | 40.3 / 28.74 |

A separate release 53 stress run with 64 formations visible recorded 50.4 FPS over 600 frames with a p95 of 27.01 ms. The earlier builds also missed the 16.67 ms target under load. These short, shared runs cannot isolate the cost of Hybrid. The lower-load results above compare the same camera sequence.

Local records are under `.work/release-53/captures/shared54-old52`, `.work/release-54/captures/shared54-old53`, `captures/shared54-native-rt`, `captures/shared54-native-hybrid` and `captures/release53-crowd`. The pre-launch sampling log is `.work/release-54/load-shared54.txt`.

## Why this engine

Unreal Engine 5 is a serious alternative if the production team needs [Lumen’s integrated illumination and reflections](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-technical-details-in-unreal-engine) or [Nanite’s virtualized geometry](https://dev.epicgames.com/documentation/en-us/unreal-engine/nanite-virtualized-geometry-in-unreal-engine) for large scanned asset libraries. The [Lumen performance guide](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-performance-guide-for-unreal-engine) describes console lighting budgets of 4 and 8 ms at 1080p internally with temporal upsampling for 4K output. Rainshadow’s current comparison target is native 3840 × 2160. Those budgets cannot predict performance here.

The Godot version already has working terrain edits, moving construction, broken shells, animation, a playable match and reproducible native captures. Keep the specialized rendering work in the current engine. Owning a complete replacement engine would also mean maintaining the editor, asset import, driver support and profiling infrastructure. No Unreal build of this game was timed. Reconsider a port if a matched scene shows a clear benefit. Use the same populated city, changing terrain, wet street, camera path, image size and motion. Compare p95 frame time, memory, close-up artifacts and the time needed to revise an asset.

## Reproduce

Run `python -B tests/check.py --only coatings lighting wet-drive --replay player` after building. These headless checks exercise data, fallback controls and the scene script. For native work use a secondary display and a fresh capture name. The inspection host refuses the primary display. Run one benchmark at a time.

```powershell
python -B pipeline/inspect_player.py gloss --name verify-gloss
python -B pipeline/inspect_player.py light-720 --name verify-light
python -B pipeline/inspect_player.py native-rt --name verify-high
python -B pipeline/inspect_player.py native-hybrid --name verify-hybrid
python -B pipeline/inspect_player.py native-city-hybrid --name verify-city
python -B pipeline/inspect_player.py native-cinema --name verify-cinema
python -B pipeline/inspect_player.py crowd --name verify-crowd
```

Use `python -B pipeline/lighting_review.py captures/verify-gloss` with Pillow and FFmpeg to regenerate the lighting atlas. The publisher requires a verified packaged replay and rejects control drift or a lossy conversion. Original captures and console output remain in the local capture directory. Run `node tests/atlas.cjs` with Playwright Core and Edge to exercise both offline viewers.
