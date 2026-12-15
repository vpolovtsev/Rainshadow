# Loose panels, cloth and broken pavement

**[FICTIONAL]** These are authored effects for the game. The pictures and film guide the appearance of paint, fabric and road surfaces. No game statistic is inferred from them.

Choose **F8** at deployment. Place a covered vehicle partway along a paved street in City. Use **F** and try Light and Heavy on different places along the side. Pick Ruin and **Shift-click** for the first frame. Press **period** to step and **K** to resume. **F3** hides the tools. The same mark should follow the body during a turn.

Open the [nine-pair viewer](atlas/salvage.html) locally. Drag the line or press 1–9 to choose a view. Hold **B** to see the earlier frame. The [local movie](../captures/release60-scrap-film/scrap.mp4) runs for 16.4 seconds. The tracked body starts at 0 s, the covered carrier at 5.47 s and the service body at 10.93 s. Each sequence shows two paint marks followed by the loss of the vehicle at half speed.

| Moment | Previous behavior | Revised behavior |
| --- | --- | --- |
| Marks on the carrier | ![Earlier marks](atlas/salvage/marks-carrier-old.webp) | ![Paint held near the clicks](atlas/salvage/marks-carrier-new.webp) |
| First movement | ![High rolling bundles](atlas/salvage/release-tracked-old.webp) | ![Staggered release above the rail](atlas/salvage/release-tracked-new.webp) |
| Fabric separates | ![Rust tint on the cover](atlas/salvage/release-carrier-old.webp) | ![Green sheets separate at ragged edges](atlas/salvage/release-carrier-new.webp) |
| Final placement | ![Broad flat panels](atlas/salvage/settled-carrier-old.webp) | ![Gathered cloth and broken asphalt](atlas/salvage/settled-carrier-new.webp) |
| Service body | ![Early loss of paint](atlas/salvage/release-service-old.webp) | ![Paint remains beyond the folds](atlas/salvage/release-service-new.webp) |

The left side uses the preceding source visuals with the new capture route. The right side comes from the release 60 player. Seed 17091, City, High, daylight held, frame steps at 30 Hz, native 1920 × 1080. The 4K replay covers the same cameras. The atlas uses high quality WebP copies. Original PNGs and the unedited footage stay in the local captures folder.

## What to inspect

- Pick a body panel. The first two scuffs stay in place and the last two alternate. A background task builds one triangle tree per design used in the Sandbox. A click that beats the loader can wait briefly. The original body coordinates stay with the mark when a detailed mesh replaces it. The six projected anchors in the 1080p run stayed within 0.003 pixels of the requested points. This measures the undeformed coordinates. A bent panel, a moving accessory, a wheel or a broad selection proxy can put the visible contour elsewhere.
- Compare the angular paint breaks with [IFCAR’s scrap pile](https://commons.wikimedia.org/wiki/File:Auto_scrapyard_1.jpg) and the bent edges in [Shixart1985’s loose panels](https://commons.wikimedia.org/wiki/File:Car_parts_and_scrap_metal_piled_inside_a_vehicle.jpg). [Dev Ncp’s stack of bodies](https://commons.wikimedia.org/wiki/File:Truck_loaded_with_scrap_car_bodies.jpg) shows intact areas of color alongside the dark folds.
- Compare the middle of the [loose sheet at Mount Rainier](https://commons.wikimedia.org/wiki/File:Folding_A_Tarp_%287641061284%29.jpg) with the tension lines in [SeppVei’s stretched cover](https://commons.wikimedia.org/wiki/File:Tarpaulin_to_cover_a_tent.jpg). The shader carries a traveling fold into a second baked pose on 27 torn sections. The rim and buckles follow. The resting contact and ray geometry share the same final vertices. During motion the ray scene switches between the two endpoint shapes.
- In [Frankie Fouganthin’s asphalt detail](https://commons.wikimedia.org/wiki/File:Pothole_in_an_asphalt_pavement.jpg), dark pavement surrounds a lower, warmer exposed layer. [Mateusz Konieczny’s street](https://commons.wikimedia.org/wiki/File:Damaged_asphalt_surface_1.jpg) shows connected cracks with uneven spacing. Look for the difference between a cut in road and soil. The crack shading stays in place when the camera approaches. High and Cinematic also place closed, tilted fragments over the displaced surface. Another cut can remove their support.
- For the contrast between large pieces and fine material, see the [time-coded earth and dust studies](EARTH.md). Close contacts raise short, low puffs. Rain suppresses them. A quiet reveal and a camera orbit while paused produce no new contacts. Each piece uses an authored trajectory and a local terrain fit. Debris can overlap another piece or nearby scenery. The effect does not solve collisions between moving sheets.

[Source URLs, rights, observations and checksums for all seven photographs](../reference/reclamation/SOURCES.txt) are in the repository. The photos remain in a separate review archive.

## Reproduce the checks

After changing an original vehicle body, run the normal mesh authoring sequence, reimport, then prepare the cursor data with the portable editor. Changes only to the gathering function can use the last line.

```powershell
$editor = '.\runtime\Godot_v4.8-stable_win64_console.exe'
& $editor --headless --path . --script res://pipeline/column/picking.gd
& $editor --headless --path . --script res://pipeline/column/breakup.gd -- --cloth-only
```

The source regression compares the cooked data with Godot’s [TriangleMesh](https://docs.godotengine.org/en/4.8/classes/class_trianglemesh.html) for all 24 body variants. It also checks 260 projected contacts and the earlier marks through changes of pose and display mesh. The debris fixture checks 218 contacts and 195,917 vertices on tilted ground. It resets and cuts the ground a second time.

```powershell
python -B tests/check.py --only paint wear wreckage billows debris shaders scrap --replay source
```

For the optional GPU capture, use the hidden secondary-display runner from the [handoff](HANDOFF.md). Use fresh folder names. The first two commands produce stills. The last two record 492 frames and encode the silent movie without interpolation. The encoder expects FFmpeg with libx264 on PATH or in `RAINSHADOW_FFMPEG`.

```powershell
python -B pipeline/inspect_player.py scrap --name check-paint
python -B pipeline/inspect_player.py scrap-2160 --name check-paint-4k
python -B pipeline/inspect_player.py scrap-film --name check-paint-film
python -B pipeline/reels.py scrap check-paint-film
```
