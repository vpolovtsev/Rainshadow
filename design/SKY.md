# Over the ridge

[Compare nine pairs of 4K frames](atlas/skyline.html) · [Watch the three time-lapses](atlas/skyline/day.mp4) · [Photo, film and image credits](../reference/sky/SOURCES.txt)

[![Morning over the valley](atlas/skyline/dawn-new.webp)](atlas/skyline.html)

## Change the light

From deployment, pick **F4** for a model or **F8** for the Sandbox. Press **F9**. Drag the marker, choose a light or click either one-minute button. The wheel over the strip changes the hour by five minutes. **[** and **]** move a minute back or forward, even with the panel closed. Add **Shift** to move a quarter hour. **F3** hides the controls.

[![Sandbox with the daylight controls open](atlas/skyline/time.webp)](atlas/skyline/time.webp)

- **Sandbox** has two clocks. **K** holds the field, including effects, drifting air and vegetation. **Hold sun** stops the calendar while the field keeps moving. Dragging the time or choosing a minute holds the calendar. **Run sun** resumes from that minute at the selected cycle length. The two one-hour buttons on the main panel work with either clock held.
- **Model Studies** keeps the light fixed until the next edit. Press **Space** to hold the pose for a comparison. **Reset** brings back the original time of day. Leaving the viewer restores the deployment clock. [See the two controls together](atlas/skyline/study-time.webp).
- **Matches** retain a 48-minute day by default, with 24, 96 or Fixed available at deployment. The time editor is confined to the two inspection modes. **F7** controls automatic night vision. Grain appears only while night vision is active.

## What to look for

| Frame | Look here |
| --- | --- |
| [06:23](atlas/skyline/first.webp) | A still-dark lower layer in front of the pink glow on the higher bank. |
| [13:12](atlas/skyline/mid-new.webp) | Trees against the crest on the left. Move the divider in the viewer to see how far the forest continues. |
| [18:15](atlas/skyline/town-new.webp) | Fading light on the roofs with a cooler bank on the right. |
| [19:02](atlas/skyline/after-new.webp) | The shadowed ridge beneath the moon, where a bright strip appeared after sunset in the earlier build. |
| [20:21](atlas/skyline/lunar.webp) | Dark and light patches on the moon through a gap in the banks. |
| [Tundra](atlas/skyline/peak-new.webp) | Bare rock above the last conifers and snow in the channels. |
| [Desert](atlas/skyline/canyon.webp) | Broad faces without the upland tree layer. |
| [City](atlas/skyline/squall.webp) | The road reflection shows up through the morning haze. |

The paired shots share seed 17091, weather, hour, camera and High settings at 3840 × 2160. The earlier side uses the release 71 source with the new camera script. The current side comes from the Windows build. Use **Z** for the full pixel view and hold **B** to see the earlier frame. Night vision is off in the outdoor pairs. Clear keeps distant detail in focus.

The silent 1920 × 1080 film holds the opening image for a second and then advances only the hour. The field stays frozen. The three recordings start at 0, 4.6 and 8.8 seconds. Each recorded hour waits for the indirect light to settle. Normal match speed is unchanged. The clip shows light and window changes, with no extra grading or interpolation.

## [FICTIONAL] Rendering model

The lighting clock drives the sun, the low night key, stars, moon and building lights. Field time drives the weather. The two can be changed independently. The visible solar disc is updated every frame. The more expensive reflection map advances on a slower cadence during play. A time edit updates both immediately.

- **Clear air.** `pipeline/terrain/air.py` integrates single scattering through three height profiles. The half-float table has 96 relative bearings, 64 ray heights and 96 sun heights. Extra samples near the horizon preserve narrow colour gradients. The alpha channel describes light that reaches the lower clouds. The shader supplies wide-angle fill, dusk colour and a separate sun.
- **Clouds.** The sky uses two photographic density and relief pairs and one high layer of thin cloud. Each intersects the view at a different height. An offset toward the light distinguishes an illuminated rim from the shaded side of a cloud. The overcast layer has its own opening pattern. High and Cinematic project the lower cloud onto the world along the light direction. The colour of the existing surface remains visible through its shadow.
- **Air between hills.** The local volume covers the first 152 metres. Beyond the near camera, a ten-sample view integration allows changing layers of mist in the valley. The cover near the upper slopes follows the wind. Use the mist setting to turn off the extra volume and drifting banks. Base distance haze remains.
- **Terrain.** The far slopes use the same source survey as the original valley. Four draped meshes each have 564 by 300 cells. The art pass combines the local fall line, bands of harder rock, runoff and exposure. The light tests the heights of successively more distant spurs. Seasonal masks follow steepness, aspect and hollows. Terrain edits and pathing still use the playable ground.
- **Uplands.** The source computes tree positions against the triangles of the draped strips. The 501,697 candidate trees in 100 tiles use existing scan silhouettes. Season, biome, altitude and local density control which appear. Desert omits the layer. Each visible upper tree uses two triangles with a cut edge. The lower woods retain their multi-plane crowns.
- **Night.** The 4,428 authored stars stay in the sky as the camera moves. Lunar surface shading uses a reduced NASA image. The orbital paths, scale, phase and lighting are designed for play. The sky uses layered surfaces and approximate scattering. There is no full three-dimensional cloud simulation or astronomical ephemeris.

## Visual references

[The research record](../reference/sky/SOURCES.txt) gives authors, source URLs, licence links, hashes and viewing notes for nineteen photographs, four videos, seven HDR panoramas and a lunar mosaic. The movie observations refer to the reference clips, which play at different rates.

- In [Clouds at sunset](https://commons.wikimedia.org/wiki/File:Clouds_at_sunset_%28time_lapse%29.webm), compare the lower cloud at 7, 13 and 19 seconds. In [Clouds transformation](https://commons.wikimedia.org/wiki/File:Clouds_transformation.webm), watch the bright edge near the sun between 3.83 and 10.69 seconds.
- In [Fog covering mountain](https://commons.wikimedia.org/wiki/File:Fog_covering_mountain_time_lapse.webm), compare the patch of low fog at 3 seconds with the wider bank at 39 seconds. The [Hidden Valley sequence](https://commons.wikimedia.org/wiki/File:Sunset_Near_Hidden_Valley_timelapse_%2840734114682%29.webm) shows the edge between a dark foreground and a brighter moving layer.
- The four [Poly Haven](https://polyhaven.com/license) CC0 captures used for game assets are [Kloofendal 48d](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky), [Kloppenheim 06](https://polyhaven.com/a/kloppenheim_06_puresky), [Rocky Ridge](https://polyhaven.com/a/rocky_ridge_puresky) and [Overcast Soil](https://polyhaven.com/a/overcast_soil_puresky). See the [base sky credits](../reference/SOURCES.txt), [terrain survey](../reference/terrain/SOURCES.txt) and [tree credits](../reference/growth/SOURCES.txt).
- The lunar image is from the [CGI Moon Kit](https://svs.gsfc.nasa.gov/4720/), NASA's Scientific Visualization Studio, Ernie Wright, using Lunar Reconnaissance Orbiter Camera data from Arizona State University.
- For rendering background see [Hillaire on sky and atmosphere](https://sebh.github.io/publications/egsr2020.pdf) and [Godot sky passes](https://docs.godotengine.org/en/4.8/tutorials/shaders/shader_reference/sky_shader.html). Rainshadow uses its own table, colour response and cloud approximations.

## Rebuild and verify

The repository contains the baked fields. Ordinary builds use **Build.cmd**. The raw study archive stays off GitHub. To regenerate, install NumPy and OpenCV. The cloud script reads the two additional 4K HDR files and the lunar JPEG from the paths listed in the research record. `ridge.py` needs only the checked-in `catchment.bin`. Keep its grid and triangle winding in step with `hinterland.gd` and the drape in `foothills.gdshader`.

```powershell
python -B pipeline/terrain/air.py
python -B pipeline/terrain/skyplates.py
python -B pipeline/terrain/ridge.py
python -B tests/check.py --only sky_clock shaders skyline skyline-film --replay source
```

For native screenshots use the hidden second-display procedure in [the handoff](HANDOFF.md). Choose a fresh prefix and preserve the prior side of the comparisons.

```powershell
python -B pipeline/inspect_player.py skyline-2160 --name review-skyline-2160
python -B pipeline/inspect_player.py skyline-film --name review-skyline-film
python -B pipeline/hamlet/sky_atlas.py prior72 review
```
