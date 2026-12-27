# Through the smoke

**[FICTIONAL]** The game uses invented trajectories, concentrations, illumination, response times and sight rules. [See the reference notes](../reference/whiteout/SOURCES.txt) for the imagery that informed these choices.

[Watch the Windows player](atlas/whiteout.html) · [Compare two of 68 native frames](atlas/whiteout.html#comparison) · [Open the stereo film](atlas/whiteout/light.mp4)

## Try it in Sandbox

1. Choose Desert and clear skies. Press **F8**, place a tank and a foot section, then use **V** to select one of them. A standing infantryman throws one canister. A tank launches three.
2. Press **Z**. Hold time with **K** and use the period key to step through the release. Look for the different arcs from the turret and the short scuff as each charge lands. On water, look for rings. Pan or turn the lens while paused.
3. Change the time of day with **F9**. At night use **F7** to compare the natural light with the intensifier. Use a Heavy ground strike at the near edge. The first few ticks show a warm flash, followed by a longer disturbance in the air. The blast leaves a dark break in the earth once the screen clears.
4. Try **Shift + Z** on a fresh tank. Give it clear ground behind the hull so it can reverse. Watch the ground dust and smoke part as they move in different directions. The thinner dust from the running gear gives no concealment.

The [withdrawal and visibility rules](SMOKE.md) apply in normal matches. The game tests the footprint, age and opacity of active charges independently of graphics quality. A hot flash has no effect on detection. The six smoke fields are editable in [the balance editor](BALANCE.md).

## How a bank gets its light

**[FICTIONAL]** A field tick updates a charge in [smoke.gd](../code/sim/smoke.gd). The renderer receives observed charges only. A launch seen from the beginning can leave an arc from the actual hand or moving turret. First sight of an existing bank never reconstructs a hidden throw. [Streamers](../code/atmos/streamers.gd) sample the path and give each segment a birth time, curl and fade. Up to 774 segments can draw at a time. When the pool fills, it keeps complete visible paths.

[Screen pack](../code/atmos/screen_pack.gd) fits one box around the observed banks from each volley. The lower edge follows the local slope. [The first compute pass](../code/atmos/screen_kernel.gd) combines density, lift, wind and the latest two local disturbances. The second samples back toward the sun and upward to the sky. Near a shell or gun flash it also samples toward the strongest nearby light. This preserves the darker interior when the bright upper rolls meet. [The camera pass](../code/atmos/screen_volume.gdshader) integrates through the box until it hits scene depth. [The shadow pass](../code/atmos/screen_depth.gdshader) starts at the visible surface and looks back through the same density. Both use the held clock, including when the eye is inside the smoke.

The [GPU allocation](../code/atmos/screen_volume.gd) holds four 144 × 88 × 120 grids and eight 72 × 44 × 60 grids. Both density and light fit in about 72.5 MiB before driver overhead. The larger grids go to the launches with the largest apparent size, with a small preference for keeping the current choice near a tie. A paused camera can reuse a grid until its data, selection or light changes. The game never reads it back. Material travels in world space without adding grain to the regular camera.

### Limits

Separate volleys still blend in draw order. They do not exchange light. The field approximates a local slope and uses a short integral. The air can overlap an obstacle even though depth hides the portion behind the obstacle. A blast only moves visible material already present. It does not move the canisters or carve a new path through the sight test.

Fast, devices without the required GPU image formats, startup before the first dispatch, and volleys beyond the twelve grids use independent clouds. The simpler shader keeps the scene depth test. It loses the shared light and pressure response. Fast also omits the short turret trails and extra contact shadows. Switch quality during a held release to see the difference.

## Recording and checks

Use one engine process at a time. Run `python -B tests/check.py --only shaders whiteout whiteout-camera whiteout-night whiteout-line whiteout-line-film whiteout-film smoke smoke-camera` for the shader, logic and replay checks. For the rendered study use [inspect_player.py](../pipeline/inspect_player.py) on a suitable second display. With the Windows build installed, pass each preset below and `--name release104-<preset>`.

| Study | Presets |
|---|---|
| Native 4K | `whiteout-2160`, `whiteout-night-2160` |
| Native 4K and timing | `whiteout-timing`, `whiteout-ultra`, `whiteout-line` |
| Picture and stereo sound | `whiteout-film`, `whiteout-night-film`, `whiteout-line-film` |

Run `python -B pipeline/atmos/whiteout_proofs.py release104` and `python -B pipeline/atmos/whiteout_reel.py release104` to rebuild the review. [Pixel checks](../tests/whiteout_pixels.py) compare the light on all six volleys, the warm pulse and the night-vision exposure. They also check how much of the image changes with smoke disabled. The film contains 1,333 recorded draws in 15 shots at 30 fps. The game uses slower clock settings for the launch and impact and a faster one for dispersal. The encoder checks the first, middle and last frames of each shot against the source capture. Across those 45 checks, the mean shift in brightness was +0.098 on a scale from 0 to 255. The lowest stereo channel correlation was 0.99818.

## Native 4K timing

The timing presets use a held field with uncapped rendering. Each mode gets four rounds in different orders, with ten settling draws and 21 measured draws per round. Off hides the banks and their shadows. Separate uses the earlier independent lighting. Held reuses a computed field. Rebuild forces an update every rendered frame, even while paused. High and Cinematic change other graphics settings too. The device and scene remain the same within each row.

The frame interval measures time between completed render callbacks. It includes work outside the viewport timer, buffering and scheduling. The log records the GPU viewport time separately. Neither a held field nor a 30 fps recording measures a live, populated match.

Windows export, GeForce RTX 5090, 3840 × 2160, native TAA with ray queries. Each row uses 84 draws per mode. All times are in milliseconds. The first four times are median frame intervals. Both GPU columns measure only the viewport under Rebuild.

| Camera | Off | Separate | Held | Rebuild | Rebuild p95 | GPU | GPU p95 |
|---|---:|---:|---:|---:|---:|---:|---:|
| High, tank | 11.370 | 14.157 | 12.121 | 12.382 | 13.484 | 12.206 | 13.311 |
| High, tank overhead | 8.234 | 9.139 | 8.387 | 8.559 | 13.785 | 8.512 | 9.820 |
| Cinematic, tank | 14.009 | 18.755 | 15.827 | 15.919 | 16.613 | 15.713 | 16.539 |
| Cinematic, tank overhead | 10.410 | 11.921 | 11.742 | 11.926 | 13.377 | 11.698 | 12.808 |
| High, six overhead | 5.644 | 6.501 | 7.740 | 6.703 | 11.781 | 7.862 | 11.103 |
| High, six at road level | 11.548 | 15.195 | 13.195 | 14.124 | 15.624 | 12.857 | 14.626 |
| High, fourteen overhead | 8.607 | 9.079 | 9.107 | 10.181 | 12.026 | 9.161 | 10.359 |

The 33.441 m close view and the 63.48 m overhead view use the same single release. The six-vehicle views use 104.52 m and 67.28 m. The 167.04 m overview has fourteen vehicles after a second wave. Their 42 active charges fill all twelve grids and exercise the fallback for the last six canisters. Small changes between modes can fall within normal run-to-run variation.

## Live field

**[FICTIONAL]** Moving Sandbox and match fixtures use authored game units and motion. The times below are measurements on the exported player with High, hardware ray queries, native 3840 × 2160 and no frame cap. The first three views use 96 draws each. The fourth follows 60 extra formations moving across the field for 600 draws. The simulation and camera remain live during each interval. There is no extra screen launch in this run. Browse `captures/baseline104-*` locally or repeat with `pipeline/inspect_player.py` and the named presets.

| Preset | View | Entities | Mean FPS | Median ms | p95 ms |
|---|---|---:|---:|---:|---:|
| `native-rt` | Command | 4 | 159.6 | 6.206 | 6.584 |
| | On foot | 4 | 86.2 | 11.705 | 12.007 |
| | Vehicle | 4 | 90.5 | 11.067 | 11.522 |
| `native-edges` | Command | 4 | 141.4 | 7.088 | 7.478 |
| | On foot | 4 | 79.6 | 12.541 | 12.792 |
| | Vehicle | 4 | 82.8 | 12.039 | 12.518 |
| `crowd` | Populated | 64 | 70.6 | 13.794 | 17.889 |

TAA was active in `native-rt` and `crowd`. The `native-edges` run changed sampling to 2× MSAA in Options before starting the timer. All measured draws used ray queries. The mean rate clears 60 FPS, while the crowded view exceeds the 16.67 ms frame budget at p95. Keep that case in future motion checks.
