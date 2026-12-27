# Under the grille

**[FICTIONAL]** The game invents the fittings, damage response, timing, fluid motion and lighting. [Photographs and footage](../reference/exhaust/SOURCES.txt) informed the silhouettes and color. Art coordinates belong to the corresponding game meshes. Refitting an outlet means looking at the replacement hull in motion.

[Watch the Windows player](atlas/exhaust.html) · [Compare the 4K frames](atlas/exhaust.html#comparison) · [Open the film](atlas/exhaust/heat.mp4)

## Try it in the field

1. Enter **F8** Sandbox. Place a tank from the first force on level ground and a truck a little farther up the road. Use **K** to run the clock. Lower the camera behind the tank with **Page Up / Down**, rotate with **Q / E** and zoom in with the wheel. Line up the open grille and the distant truck. The far outline trembles while the frame of the grille stays sharp.
2. Look at the lamp covers on either side of the grille. Try the same view after dark. The metal guards, individual lens grooves and lamps should still read as separate surfaces.
3. Switch to the second force's tank and look across the two outlets from one rear corner. Apply **Fire → Heavy** near that side, then a second hit higher up. Use **Shift-click** to hold after a hit and **Period** to step. A damaged outlet can cough while a second plume rises from the most recent injury. Turn the turret and move the vehicle to see where the streams separate. **Ruin** hands the fire over to the wreck.
4. Use **V** to select a tank. Right-click to move or press **Shift + Z** to withdraw under smoke. Follow with **Space**. Look for a short pulse on acceleration, pale propellant leaving individual cups and clouds falling behind the turn. Try a second drive in snow. Compare the cool haze farther from the outlet with the low wake behind the running gear.

## What moves with the model

**[FICTIONAL]** The origins, axes and radii in [vents.gd](../code/column/vents.gd) are local to each sculpture. The exhaust follows the sprung hull. The smoke cups follow the revolving mount. The first tank has separate slats and lugs on the rear door, different left and right guards, recessed lamps and a perforated strip. Pipe collars, fasteners, clamps and rolled lips catch oblique light on the other vehicle families. The coating, dirt and hit marks share the mounting part's space. Check the body mesh credit in [fleet](../reference/fleet/SOURCES.txt).

[Motors](../code/atmos/motors.gd) tracks the last position and load of each visible model. Every outlet gets the same emission times, interpolated independently along its own path. The scheduler carries a fraction of a second across a slow draw. A long absence or a teleport clears that history. Released wisps keep moving in world space. Holding the match stops the pulses. Repair, loss and hiding retire the live sources and their fire lights. Previously released, visible smoke dissipates on its own.

The heat pass bends opaque scene color using a short noisy volume along the jet. It checks depth halfway and at the end of the offset to keep foreground edges out of the sample. A bright object behind a grille is a better test than a blank sky. Transparent parts drawn later cannot appear in this pass. The detached curls sample moving 3D noise with a separate opacity falloff and a short light path. Cold-weather vapor blooms downstream. Nearby fuel smoke can cast a soft patch on visible ground or armor. The plume does not run a fluid solver or add sight penalties. [Smoke screens](SMOKE.md) have separate gameplay rules.

## Work per view

**[FICTIONAL]** These are upper bounds shared by all the engines, hot patches and valve streams in view. The closest and most conspicuous rolls receive more samples. Thin tails lose priority when the pool fills.

| Work | Fast | High | Cinematic |
| --- | ---: | ---: | ---: |
| Samples through a live jet | 8 | 14 | 24 |
| Samples through a detached roll, near / far | Sheets | 13 / 4 | 20 / 6 |
| Rolls with the longer light path | 0 | 22 | 38 |
| Projected shadows | 0 | 9 | 16 |
| Nearby fire lights | 0 | 3 | 5 |

Every tier limits the field to 64 active jets and 224 detached puffs. Fast skips heat refraction. A distant or unserved injury keeps the ordinary damage effect. This avoids drawing two live columns at the same hit.

## Following a busy column

**[FICTIONAL]** Roots keep moving on each draw. Within 46 game metres the full infantry pose also advances on every draw. Farther joints update on staggered schedules of 30 Hz, 15 Hz beyond 95, and every 0.12 s beyond 183. Each solve uses elapsed time. The renderer also shares unchanged ray material bindings and checks street visibility before rebuilding geometry. The bend and ground contacts on a flattened roadside fitting now use the same saved vertices. A rail cut duplicates any arrays it will edit so the next impact starts from the intact model. The vertex shader rotates the two sides of the crease through the fall. A lamp can bend on its original mesh. At touchdown the permanent bent form takes over, including any missing glass. Each solid yard stack also shares a set of loose parts prepared at placement. A vehicle can break the whole stack in one draw.

Use the hidden replay helper on a suitable second monitor. `crowd` is the ordinary moving run. `trace-crowd` and `trace-follow` additionally write `times-*.csv` in the inspection folder. Columns use milliseconds, apart from frame, tick and counts. The inner sections overlap their parents. Viewport measurements can lag the game callback. Keep the traced and untraced timings separate.

```powershell
python -B pipeline/inspect_player.py exhaust-2160
python -B pipeline/inspect_player.py exhaust-frost-2160
python -B pipeline/inspect_player.py motors-2160
python -B pipeline/inspect_player.py motors-cold-2160
python -B pipeline/inspect_player.py crowd
python -B pipeline/inspect_player.py trace-crowd
python -B tests/exhaust_pixels.py
```

## Timing on the Windows player

On the RTX 5090, `crowd` followed a live game with 60 additional moving formations, 64 visible entities, seed 17091, a stationary camera and an uncapped native 3840 × 2160 TAA view. Each run counted 600 successive intervals with hardware ray queries active on all 600. The opening and end of the move differ because the match clock continues to advance. The [previous run](WHITEOUT.md#live-field) used the same inspection.

| Player | Mean FPS | Median frame | 95th percentile |
| --- | ---: | ---: | ---: |
| Release 104 | 70.6 | 13.794 ms | 17.889 ms |
| Release 105 | 73.1 | 13.538 ms | 15.989 ms |
| Release 105 with trace | 73.9 | 13.405 ms | 15.496 ms |

The traced run had four intervals over 16.67 ms, including a 21.04 ms first interval. The slowest event block was 1.68 ms. In the untraced run the 95th percentile is below the 60 FPS target. These samples describe the recorded view and machine. They leave little margin for a faster camera, fighting, other overlays or a busier match.

### Cost of exhaust in a held view

These are median and 95th percentile draw intervals, in milliseconds, from the same player and GPU at native 4K. Each row compares the same instant with just the jet, roll and projected shadow draws hidden, then visible. These masks keep the fire illumination and other systems running. Each condition covers 84 measured frames split across four tours. The two quality levels are separate games, so cloud counts differ slightly between them.

| Scene | Tier | Hidden median | Visible median | Visible p95 | GPU p95 |
| --- | --- | ---: | ---: | ---: | ---: |
| Turbine, close | High | 7.842 | 8.352 | 8.868 | 8.776 |
| Turbine, close | Cinematic | 8.771 | 9.690 | 10.202 | 10.167 |
| Second hit, close | High | 9.965 | 12.342 | 12.882 | 12.817 |
| Second hit, close | Cinematic | 11.189 | 16.726 | 17.489 | 17.460 |
| Column, low | High | 9.196 | 9.386 | 10.115 | 10.061 |
| Column, low | Cinematic | 10.319 | 10.666 | 11.264 | 11.254 |
| Column, high | High | 6.618 | 6.826 | 7.323 | 7.297 |
| Column, high | Cinematic | 7.319 | 7.389 | 7.809 | 7.779 |

The close Cinematic hit overlaps 17 detailed rolls and ten shadow volumes. The median draw interval already exceeds 16.67 ms in that view. High is the safer choice for holding 60 FPS at this distance on this machine.

The four still sessions use the first four command names above. `exhaust-film` and `exhaust-frost-film` record the dry and cold takes. The two cost views are `exhaust-timing` and `exhaust-ultra`. Use `--name release105-<preset>` for each, with the corresponding preset name. Rebuild the viewer media with `pipeline/atmos/exhaust_proofs.py release105` and `pipeline/atmos/exhaust_reel.py release105`. The latter needs the Python dependencies used by [the field reel](../pipeline/atmos/field_reel.py).
