# Off the rim

[Compare nine camera pairs at 4K](atlas/tyres.html) · [Play the 18.9-second film](atlas/tyres/roll.mp4) · [All 30 credits](../reference/tyres/SOURCES.txt)

[![The rear wheel of a six-wheeled truck with the contact patch visible](atlas/tyres/axle-first-new.webp)](atlas/tyres.html)

## Watch one wheel

[FICTIONAL] At deployment open **F4** and choose a wheeled unit. Press **Y** or choose **Tyres**. Start on the front left. **R** moves to the next wheel, **Space** holds or resumes motion and **F3** hides the panel. Drag to look along the tread. Try **D** four times with playback running. The camera follows the selected tyre through the release. Afterward **R** rewinds it, **C** moves to the cab and **D** resets the model. If the clock was stopped at the final edit, use **R** and **Space** to see the animation.

[![Tyres, Glass, Next and Damage on the same row](atlas/tyres/study-deck.webp)](atlas/tyres/study-deck.webp)

In **F8**, place a wheeled subject. Press **F**. Try **Light** on the [centre cap](atlas/tyres/dish.webp), **Heavy** on the [rubber](atlas/tyres/axle-low-new.webp), then **Ruin** on that wheel. Hold **Shift** as you click to stop on the first frame. Advance with **period**, resume with **K** and use **Ctrl-click** to edit the road beneath a loose part. The contact point follows the steering, axle travel and spin. The picker uses the moulded triangle surface. Small displacements in the shader can put a click on the wrong side of an already folded edge.

## [FICTIONAL] The film

The [silent film](atlas/tyres/roll.mp4) uses the Windows player at 1920 × 1080. It starts with a one-second hold, then uses 537 frames of game motion at 30 frames per second. The player ran at a fixed time step for capture. See [frame times](ENGINE.md#fictional-wheel-impacts) for uncapped runs.

| Start | View | Look for |
| --- | --- | --- |
| 0.0 s | [Truck](atlas/tyres/axle-wide.webp) | The shoulder spreads under one wheel. The truck drops into the cut. The cover lifts, one ring rolls clear and the other opens. |
| 5.3 s | [Crossing](atlas/tyres/wheel-lift.webp) | A narrow shoulder makes first contact. The wheel tilts while the strip at the rear folds under itself. |
| 9.6 s | [Van](atlas/tyres/van-lift.webp) | The roll, bag, panels and loose rubber separate above the road. Look for the exposed cords at the end of the [unfolded strip](atlas/tyres/van-strip.webp). |
| 13.9 s | [Follow](atlas/tyres/study-fall.webp) | The camera follows the moving hub, stays with the ring as it comes away and stops beside the grass. |

## [FICTIONAL] What changed

| Earlier | Current |
| --- | --- |
| [![Former loaded wheel](atlas/tyres/axle-low-old.webp)](atlas/tyres/axle-low-old.webp) | [![A lowered hub and a bulge above the ground](atlas/tyres/axle-low-new.webp)](atlas/tyres/axle-low-new.webp) |
| [![Former truck after the cut](atlas/tyres/axle-bounce-old.webp)](atlas/tyres/axle-bounce-old.webp) | [![The band leans and the torn tread lies beside it](atlas/tyres/axle-bounce-new.webp)](atlas/tyres/axle-bounce-new.webp) |
| [![Earlier surface at the crossing](atlas/tyres/wheel-strip-old.webp)](atlas/tyres/wheel-strip-old.webp) | [![A strip bent back over itself at the crossing](atlas/tyres/wheel-strip-new.webp)](atlas/tyres/wheel-strip-new.webp) |

All sixteen wheeled subjects use the moulded wheel. The eight tracked models retain their existing running gear. Each wheel starts at its own angle. The three courses of tread blocks, washers, vents, bolts, stem and dish form one 16,940-triangle mesh. The sidewall lettering, shallow ribs and surface slopes use a 4096 × 512 texture. The separate 10,840-triangle rubber mesh keeps the original outer vertices. It adds a lining, end sections, broken strands and loose cords. The [unpainted opening](atlas/tyres/axle-rim.webp) is hollow.

A hit on the metal leaves one rotating chip per wheel. A hit on the sidewall changes the tyre's own contact shape. The patch flattens in road space while the torn area turns with the rubber. At release the first frame keeps the previous pressure, rotation and stain. The body dips, leans and settles over 0.734 seconds. The rims stay with the axle and the loose rubber changes colour over time.

The ring samples 48 shoulder points at 120 Hz. Weight, drag and bounce are chosen for game animation. Two linked strips of 17 points give the opened tyre its own 60 Hz movement, with constraints across the tread, along the shoulders and between folds. The renderer reads 33 sections per tyre from one small texture. It updates a single batch for the whole vehicle. The lighting pass uses short chords, halving the count beyond 34 m. Rigid pieces use the original triangle positions. [The timing notes](ENGINE.md#fictional-wheel-impacts) describe the initial loading pass.

The release reserves two landing areas for rubber before choosing positions for solid panels. The test checks both sides and the underside against the final bounds of each solid panel across 192 cases. It cannot rule out intersections in flight, against fabric, with neighbouring objects or on every surface. The ring and strip respond to changes in the ground. These are visual models and have no effect on unit movement, armour, health or income.

## Sources

Twenty-seven photographs and three video studies informed the original model and animation. The [credit file](../reference/tyres/SOURCES.txt) records creator, licence, file page, reviewed version, checksum and observations. The study copies stay in the local archive. No frames from those files appear in the game or the comparison.

- [Truck wheel](https://commons.wikimedia.org/wiki/File:Truck_wheel_%2853249013736%29.jpg) shows the far lip through an opening. [An older rim](https://commons.wikimedia.org/wiki/File:Rad_Felge_Lastkraftwagen_Oldtimer.jpg) shows the direction of the stem. [Raised lettering](https://commons.wikimedia.org/wiki/File:Close_view_of_a_worn_tire_with_tread_and_raised_lettering_in_a_dim_workshop.jpg) and [tread blocks](https://commons.wikimedia.org/wiki/File:Off-road_tire.JPG) guided the shoulder relief.
- Compare the [loaded sidewall](https://commons.wikimedia.org/wiki/File:Flat_Tire.jpg), [loop of loose tread](https://commons.wikimedia.org/wiki/File:Flat_Tire_%2851242035402%29.jpg), [wire ends](https://commons.wikimedia.org/wiki/File:Tire_failure_-_steel_ply.jpg) and [dark bead around a rim](https://commons.wikimedia.org/wiki/File:Burned_tyre.jpg).
- [Playing](https://commons.wikimedia.org/wiki/File:Playing.webm) at 0.75, 1.50, 3.75 and 4.50 seconds shows the contact shadow under an upright tyre and its change of lean. [Euler’s disk](https://commons.wikimedia.org/wiki/File:Euler%E2%80%99s_disk.webm) at 11.01, 31.03, 61.03 and 91.02 seconds helps isolate the changing contact around a tilted edge. Its timing is specific to the disk.
- In the [earthmoving footage](https://commons.wikimedia.org/wiki/File:JCB_vehicle_excavating_mud_to_a_truck.webm), compare the stains near the ground at 18.80 and 56.40 seconds with the shoulder and paths at 94.00 and 112.80.

## Rebuild and review

Normal builds use the committed art. Run the following only when revising it. Keep the rim, tread, picker and lighting copy together. After any edit to the rigid salvage meshes, repeat the metal bake. The tyre test checks the point and index arrays for every surface.

```powershell
python -B pipeline/column/tyre.py
python -B pipeline/column/mould.py
$engine = '.\runtime\Godot_v4.8-stable_win64_console.exe'
& $engine --headless --path . --import
& $engine --headless --path . --script res://pipeline/column/tyre_skin.gd
& $engine --headless --path . --script res://pipeline/column/metal_streams.gd
python -B tests/check.py --only tyres shaders wear wreckage paint ruts rubble catalogue tyres-720 tyres-film --replay source
```

The local comparison is built with `python -B pipeline/column/tyre_atlas.py prior74 release74`. It requires the original 4K source captures, the matching 4K player run, the 1080p player film and FFmpeg. The nine comparison cameras have identical recorded positions and directions on seed 17091. The other 21 stills show the current model only. Use `python -B pipeline/inspect_player.py tyres-2160 --name review-tyres-2160` and the corresponding `tyres-film` case for new captures. Keep the host on the hidden secondary display.
