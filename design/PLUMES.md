# Under the smoke

[Compare nine 4K pairs](atlas/plumes.html) · [Watch five moving views](atlas/plumes/lift.mp4) · [Open all 19 source records](../reference/plumes/SOURCES.txt)

[![A dark column above a truck at a city crossing](atlas/plumes/column-new.webp)](atlas/plumes.html)

In the local viewer, open **Watch the smoke rise** and choose **Lift**. At **0.25×** you can follow a bright fold until the upper smoke cuts it off. Use **−1 frame** or **+1 frame** to pause and step. The count is one-based and covers the full film. **Comma** and **period** work inside the playback controls.

## Follow one edit

[FICTIONAL] Open **Sandbox** with **F8**. Place a truck on a road, press **F** and choose **Ruin**. Shift-click the truck. Keep the first frame or press **period** to step forward. Play a few seconds with **K**, then freeze again.

Press **C** or click **Inspect** on the clock. The camera centres on the spot you clicked, even when the original model has already left the match. Hold **Ctrl** and drag with the middle button to orbit, or use **Q** and **E**. Press **C** again for **Wide**. A live column gets space above and downwind. Use **C** once more to return to the angle, distance and focus you had before inspecting. A new edit replaces the saved point. This also works on roofs, scenery and the ground.

[![The elevated view with the Return button beside the Sandbox clock](atlas/plumes/wide.webp)](atlas/plumes/wide.webp)

Press **F9** to compare noon, dusk and night while holding the same shape. Use **F7** to switch automatic night vision off to see the colour of the light on the road. Compare the [natural lens](atlas/plumes/night-new.webp) and [active night vision](atlas/plumes/green.webp). The latter carries the camera grain. **F3** hides the controls.

## [FICTIONAL] The film

The [silent film](atlas/plumes/lift.mp4) starts on one Windows player frame held for a second. It then shows 517 frames of movement captured at 1920 × 1080 with a fixed 30 Hz clock. The [uncapped frame times](ENGINE.md#fictional-volume-lighting) come from separate runs.

| Film time in seconds | Camera | Detail |
| ---: | --- | --- |
| 0.00 | Roadside | Watch the first flash give way to the light between the rails. |
| 4.90 | Across the street | The upper rolls widen as they pass the eaves. |
| 8.27 | Orbit | The camera turns while the entire field holds at the same instant. Follow the spaces between the folds. |
| 12.40 | Dusk | Look at the dark stem against the light behind it. |
| 15.03 | Night | The light changes on the truck and the road as the fire moves. |

[![The lower fire lighting the truck after dark](atlas/plumes/night-new.webp)](atlas/plumes/night-new.webp)

## Reading the reference footage

The [local reference archive](../reference/plumes/SOURCES.txt) lists the author, licence, file page, original download and checksum for each photograph and clip. The video times below use the versions linked there. The player contains the original game art and a copy of the credit list. The source photographs and clips stay in the study collection.

| Clip | Seconds | What shaped this pass |
| --- | --- | --- |
| [Sillerkiil, vehicle fire](https://commons.wikimedia.org/wiki/File:Veok_p6leng_pikk.webm) | 3.30, 5.10, 6.90, 7.80, 8.70 | A narrow dark column rolls over to one side. Separate higher forms leave gaps with a view of the sky. |
| [Perth Amboy First Responders](https://commons.wikimedia.org/wiki/File:Car_Fire_8-24-18_-_Perth_Amboy_FD.webm) | 13.00, 25.50, 50.50, 63.00 | The street behind the source comes in and out of sight through the moving veil. |
| [Tyler Jackson, Kadena](https://commons.wikimedia.org/wiki/File:The_Car_Is_On_Fire%21_Fire_Prevention_Week_on_Kadena_2026_%281026873%29.webm) | 12.17, 24.10, 30.03 | Tips separate above a dark outline. A narrow patch of light plays across the wet surface. |
| [Thilo Parg, Heidenheim](https://commons.wikimedia.org/wiki/File:Fahrzeugbrand_Heidenheim_BMW_E60_2020-01-18.webm) | 13.51, 26.53, 39.51, 52.52 | The body and street catch warm light well outside the bright central region. The edge of the cloud stays dark. |
| [Michael Margolis, San Bruno time lapse](https://commons.wikimedia.org/wiki/File:San_Bruno_fire_time_lapse.webm) | 0.40, 4.86, 9.32 | The elevated band takes on some of the sky colour as it crosses the valley. The time lapse only informs the distant appearance. |

## [FICTIONAL] Rendering

Each wreck owns one point, a phase, an age and a lifetime. All cameras look into the same three-dimensional field. Turning around a held frame reveals the other side of each curl. Moving the game clock carries the curls up through a widening, wind-bent region. The film has no reserved particles, scripted light levels or changes of render scale.

* [Flow field](../pipeline/atmos/turbulence.py) packs a wrapping 112 × 112 × 112 texture with three channels of motion and one of density. The generator checks the seam along all three axes. The [loader](../code/atmos/plume.gd) holds one [ImageTexture3D](https://docs.godotengine.org/en/stable/classes/class_imagetexture3d.html) per process. The shader samples it at different scales to distort the large rolls, turn the small edges and break up the tips.
* [Light and colour](../code/atmos/plume.gdshader) accumulate from the eye to the [nearest solid surface](https://docs.godotengine.org/en/stable/tutorials/shaders/advanced_postprocessing.html). The fire has its own faster flow inside the soot. The active sky, direct light and two samples toward the sun colour the denser folds. A warm point light varies with age and phase, fades with the lower flames and colours nearby material including the underside of the vehicle.
* [Heat](../code/atmos/thermal.gdshader) shifts [opaque colour](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html) inside a short region above the source. Depth tests on both the original and shifted samples help keep foreground objects from moving with it. At greater distances this fades out. It leaves the HUD and sky outside that region alone.
* [Shade](../code/atmos/column_shade.gdshader) projects a softer version of the same density onto lit surfaces along the actual sun direction. The upper volume can shade a road or a wall. Changing the time of day while paused moves that shadow. The projection fades as the sun approaches the horizon and gives way to the moving pool of light around the truck after dark.
* The [coverage pass](../code/atmos/veil.gd) compares the linear HDR images before and after transparency, before motion exposure. It uses the ray filter's full-size scratch image. The surface light, offscreen reflections and cloud shadows then lose weight where the smoke replaced the surface. Without this check, the frames of windows behind dense smoke remained sharply outlined. This is an estimate. Similar translucent and opaque colours can be difficult to separate.

## [FICTIONAL] Bounds and fallbacks

Each world has eight reusable sets of meshes and lights. A ninth source displaces the oldest active column. High and Cinematic shorten the integral for more distant smoke and take longer strides where the entire line of sight clears the small flames. The last interval covers only the remaining distance. This prevents bands as the number of samples changes across the view. The image stays at the selected resolution. A timed sequence of drifting cards runs on the same clock, takes over toward the end of the effect and blends in at long range. Fast keeps the lightweight particle effects. The shorter F4 preview uses the same shaders as the longer Sandbox sequence.

The motion comes from a seeded flow texture and a prescribed wind. The column does not solve fluid dynamics, collide with roofs, spread between vehicles or change the rules of a match. Two columns blend in mesh order and can intersect. The warm point light has no separate occlusion map. The projection reads opaque surfaces only. Older integrated cards, overhead dust, F7 grain and a hot air ripple have separate jobs. None of the photographed fires appear on a billboard in the game.

## Repeating the review

The packed field ships in source control. Rebuilding it requires NumPy and SciPy. Rebuild into a separate file to compare against the original.

```powershell
python -B pipeline/atmos/turbulence.py --out .work/rebuilt-flow.bin
Get-FileHash .work/rebuilt-flow.bin, assets/sky/turbulence.bin
python -B tests/check.py --only shaders plumes billows plumes-720 plumes-film --replay source
```

The [test](../tests/plumes.gd) checks continuity, timing, the fixed pool, lights, climate, level changes and the swap with distant cards. The [replay](../code/inspection/plumes.gd) exercises the real Inspect button, the camera and return shortcut, held and live frames, changing sky and F7. The morning readback temporarily hides just the projected shadow, then restores it to check that the same pixels darken again.

The following optional **packaged** tests use only the guarded, hidden secondary-display runner. Keep the names fresh and run them one at a time. The geometry and lighting baseline here is the preceding release with the same inspection poses. The atlas builder checks that the camera, smoke age and sky hour agree before preparing comparisons. Use the archived baseline and the names of your new captures. Raw captures are local working files.

```powershell
python -B pipeline/inspect_player.py plumes-2160 --name check75-plumes-2160
python -B pipeline/inspect_player.py plumes-block-2160 --name check75-plumes-block-2160
python -B pipeline/inspect_player.py plumes-film --name check75-plumes-film
python -B pipeline/inspect_player.py native-plumes --name check75-native-plumes
python -B pipeline/inspect_player.py layer-plumes --name check75-layer-plumes
python -B pipeline/atmos/plume_atlas.py matched75 check75 --out .work/checked-plumes
```

The last two renderer tests run uncapped. The layer comparison samples [viewport GPU time](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-gpu) as well as consecutive frame intervals. See the [timings and limitations](ENGINE.md#fictional-volume-lighting).
