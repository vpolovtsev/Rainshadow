# Ground disturbance

**[FICTIONAL]** Visual study for Rainshadow. The distances, forces, colors, wind and timing are artistic settings for this game. Read [the reference record](../reference/wakes/SOURCES.txt), [watch the recording](atlas/wakes/ground.mp4) or [compare the 4K views](atlas/wakes.html#comparison).

## Try it

- At deployment choose Desert and Clear. Open **F8**, press **V** and select a tank. Right-click a distant patch across the edge of the road. Follow the two loaded sides as they cross from pavement to soft ground.
- Use **K** to hold the Sandbox. Orbit the camera and press the period key to advance one tick. **F9** changes the time of day while the dust remains at the same instant. Look toward a low sun to see how the upper folds catch the light.
- Try **Fire** and a Heavy impact beside a passing vehicle. The strike raises new material and pushes the loose clouds already in the air. During a retreat the leading edge of a track can change ends. Try **Shift + Z** for smoke and withdrawal or **Z** for smoke alone. See [Breaking contact](SMOKE.md).
- Compare a patrol car, a foot section and a helicopter. Pick Rain for wet grit and standing water, or Snow for powder. In **F4** open the helicopter and press **V** for the start, lift and landing sequence. The normal field hover sits higher.

The two selectors in [the viewer](atlas/wakes.html#comparison) can pair any two captured frames. **Dust off / on**, **High view** and **Six vehicles** isolate the added layers in one held scene. Exhaust, track marks and the existing particles are still present in the first view. **Afternoon / dusk** holds the vehicles and dust fixed while changing the light. **Rotor lift** also keeps a fixed view across the two instants. **First / Second** and **Packed snow** compare two drivers on the same route after the first trail has cleared. The other comparisons use independent runs and may show different terrain or positions. Use the **4K** links to inspect the native frames.

## How it works

`code/atmos/weather.gd` reads only observed actors. `code/atmos/ground_wake.gd` takes the signed advance of each track or wheel line and the loaded contact points from the suspended chassis. It interpolates both position and birth time across a long frame. The inner and outer sides can advance different distances. Reversals exchange the entry and exit points on each side. A camera cut, missing actor or large movement gap starts a new observation.

The dense rolls close to the hull and the slower, higher trail accumulate distance independently. Snow settles earlier. The last published rut page tells the next driver which strip is pressed down and where loose soil has piled up along an edge. Digging or building over the tracks removes that history. This is a local effect backed by the rolling page cache. A dry road, rain and standing water suppress billows of loose soil. The existing prints, rain ripples and thrown grains keep their own emitters. Individual boot contacts issue much smaller puffs. Rotor wash sweeps through unevenly spaced sectors that travel outward from below the hub. The open middle and delayed outer folds are intentional.

- `wake.gdshader` integrates density up to the visible surface. `wake.gdshaderinc` shares the warped 3D field with `wake_shadow.gdshader`. Both close and distant clouds use the same world coordinates and field. The shadow shader reconstructs the receiving surface from camera depth, including the sides of a rut.
- `dust_light.gdshaderinc` uses the current solar direction and color for the directional part of the light. Close dust, distant volumes and the gun blast all respond to the light. This approximation does not trace multiple scattering.
- `pulse.gd` applies an impulse to existing loose clouds. The displacement is bounded, the material expands and its opacity falls. Moving the camera during a held tick cannot apply the impulse again. The feed at the motor stays attached to its mesh.
- The game grants concealment only through its own sight rules. A vehicle trail never becomes a simulated smoke charge. The hanging dust, pressure and rotor wash have no effect on damage, targeting, income or orders. Change balance values separately using [the balance guide](BALANCE.md).

Both repetitions use one driver after another in the Sandbox. The lead vehicle clears the measured section and its visible trail disperses. The second tank follows the lead vehicle’s tread. Use **First / Second** to compare the two passes at the same point. The inspection log adds the initial opacity of every live short roll. It is a visual check on material pickup. It does not measure airborne mass or light reaching the camera.

In the exported build the tanks each travel 14.074 m and reach 6 m/s at the marker. The dry sum fell from 31.886 to 12.021 (62% less) and snow fell from 18.621 to 1.548 (92% less). These game values describe the pickup from one particular patch of ground.

## Controls for artists

| Setting | Location | Purpose |
|---|---|---|
| Soil tint and release | `LOAM`, `RELEASE`, `release` | Region order is Village, Forest, City, Desert, Tundra |
| Short rolls | `wheel`, `_shoulder` | Distance between releases and the loaded corner |
| Tail | `_tail`, `_place` | Lift, horizontal slip, expansion, drift and life |
| Weather | `release`, `_emit`, `weather._wake` | Snow, ground wetness and suppression |
| Air disturbance | `rotor`, `weather._push`, `pulse.gd` | Rotor sweep, marks already airborne and near-ground gusts |
| Cost | `LIMIT`, `DEEP`, `SHADOW`, `level` | Overall population, close draws, shadow draws and integration steps |

Fast graphics use the inexpensive underlying particles and marks. High and Cinematic add a bounded pool of 268 clouds. The respective limits are 14 and 28 close volumes and 18 and 40 contact shadows. Nearby clouds take up to 13 or 22 depth samples. Distant clouds use four or six. During a change of detail, the two draws share the optical depth of a single cloud. Neither draw turns to face the camera. Airborne material outside the view keeps aging. The trajectory has no fluid grid. Impulses, wind and lift are local visual approximations. In a crowded scene the faint remnants can retire early.

## Reproduction

After import, run `python -B tests/check.py --replay source --only shaders wakes ruts footfalls rainwater shot_dust smoke wakes-camera wakes-cold wakes-city wakes-wet wakes-convoy wakes-rotor wakes-repeat wakes-repeat-cold`. The draw checks cover holds, reversals, independent left and right contact, grade changes, different update frequencies, camera movement, local impulses and load limits. Use `--replay player` for the export. Only one engine process should run at a time.

Use `python -B pipeline/inspect_player.py PRESET --name release103-PRESET` on the secondary inspection display. Use a new prefix if a capture already exists.

| Purpose | Presets |
|---|---|
| Native 4K | `wakes-2160`, `wakes-city-2160`, `wakes-wet-2160`, `wakes-cold-2160`, `wakes-rotor-2160`, `wakes-convoy-2160`, `wakes-repeat-2160`, `wakes-repeat-cold-2160` |
| Layer timing | `wakes-timing`, `wakes-ultra`, `wakes-traffic` |
| Film | `wakes-film`, `wakes-cold-film`, `wakes-wet-film`, `wakes-rotor-film`, `wakes-convoy-film` |

Build the gallery frames with `python -B pipeline/atmos/wakes_proofs.py release103` and the stereo movie with `python -B pipeline/atmos/wakes_reel.py release103`. These tools check the packaged render, link each cut to its recorded draw counter and match its audio to the recording. The movie shows selected camera passes. It uses the in-game clock controls, including slow motion. Playback at 30 fps does not measure real-time performance.

For timings use only the uncapped rendering presets. They keep the same field, paused game clock and other effects throughout. Mask 0 hides the three additional layers. Mask 1 shows the distant volumes, mask 3 adds the close volumes and mask 7 includes their shadows. Each configuration gets 84 measured frames after settling, with sampling order varied across four rounds. The Windows timing table gives the cost of the entire viewport. CPU simulation, image export, frame queues and display refresh can also affect the perceived frame rate.

### Native 3840 × 2160 GPU time in milliseconds

GeForce RTX 5090, Windows export, TAA and hardware ray queries. The mask columns give separate medians. The close view uses a 17.79 m orbit and the command view uses 47.251 m. The convoy views use 65.641 m and 102.477 m respectively. The change is mask 7 minus mask 0. The last column is the 95th percentile with all three passes. The six-vehicle pair fills the pool. A zero or slightly negative change between adjacent masks can fall within measurement variation.

| View | Mask 0 | Mask 1 | Mask 3 | Mask 7 | Change | Full p95 |
|---|---:|---:|---:|---:|---:|---:|
| High, close | 8.718 | 8.919 | 9.434 | 9.798 | 1.080 | 10.129 |
| High, command | 5.671 | 5.820 | 5.809 | 5.950 | 0.279 | 6.016 |
| Cinematic, close | 9.551 | 9.724 | 10.965 | 11.574 | 2.023 | 11.886 |
| Cinematic, command | 6.212 | 6.352 | 6.848 | 7.045 | 0.833 | 7.191 |
| High, six vehicles | 8.022 | 8.366 | 8.501 | 8.707 | 0.685 | 9.341 |
| High, wide overhead | 5.689 | 5.814 | 5.787 | 5.825 | 0.136 | 6.110 |
