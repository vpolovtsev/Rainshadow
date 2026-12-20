# When a track lets go

**[FICTIONAL]** The release patterns, forces, surface colours and game camera are artistic choices. The hit and movement rules in the [balance file](BALANCE.md) stay the same.

[Play and compare](atlas/links.html) · [22 seconds of stereo gameplay](atlas/links/run.mp4) · [Photographs and sound](../reference/loss/SOURCES.txt)

## At the wheel

In **F4**, select a tank or artillery and choose the force with **1–4**. **Y** follows the first end wheel. **R** moves along the wheels and across to the opposite side. **D** marks the selected wheel. Change wheels between hits to see the marks turn on different hubs. The fourth press retires the vehicle and opens the track by the selected end. When watching a middle wheel, look for the opening at the front or rear on its side.

If you start with a full view and use **D** four times, **Y** goes straight to the affected end. Use **U** on the wreck to choose the next result. **R** rewinds, **Space** holds the motion and **D** returns to a fresh vehicle. **H** and **C** still give access to the [turret study](LOSS.md).

| Closed | Split | Shed |
| --- | --- | --- |
| ![The front run still supported by the guide](atlas/links/22-old.webp) | ![The lower tail lies on the road](atlas/links/22-new.webp) | ![A third length lies across the verge](atlas/links/22-shed.webp) |
| The loop stays on the wheels. | The two tails turn independently around the surviving pins. | A second break frees the length in the middle. |

## On a road

In **F8**, place a tank or gun and orbit close to an end wheel. Use **F** for Fire. Try **Light** on the wheel centre, **Heavy** on a shoe and **Ruin** on the same run. **Shift-click** holds a hit. **Period** advances the scene and **K** resumes it. Use **Ctrl+Shift-click** to cut the ground under a settled length. [Inspect two streets and all six stages](atlas/links.html#road).

| At the hub | At the shoe |
| --- | --- |
| ![Scuff on the rear drive](atlas/links/rear-hub.webp) | ![A second scar on the track](atlas/links/rear-chip.webp) |

The close click tests the visible wheels and shoes in their own coordinates. A painted mark stays with the same casting, even where a wheel turns behind the skirt or the track comes off. Each batch can carry up to six marked instances. An additional hit on one piece refreshes its mark. Direct track edits bias the loss toward that side and end. The last wheel or shoe selection is retained through later hull edits. At long distance the Sandbox still offers its normal whole-vehicle selection.

## How the metal moves

- `code/column/band.gd` reads the same 1,024-sample loop and left and right phase as the moving shader. The CPU query uses wheel and shoe triangles with the centre height of each shoe. The renderer also adjusts the corners for local grade. The ray scene uses adaptive chords for the belts within 52 metres and one chord per displaced shoe within 108 metres. Close raster shadows switch on below 33 metres and stay on to 43 metres.
- `broken.gd` records the moving slot numbers, scar indices, texture variants and pivots. It takes only the affected end off the closed contour. The loose batch reuses its shoe mesh. Rewinding restores the original transforms. Switching to closed restores the old instance data. The camera holds one position for the closed and split comparison and follows the middle length when it separates.
- `chain.gd` runs up to 174 steps at 72 Hz. The pins share position, bend limits and angular motion. The upper tail runs inside the side channel. The lower pins can bed into the soil under a loaded wheel. On a loose shoe the contact changes between the pad and inward tooth as it overturns. The floor samples the centre and both sides of the run. A second excavation refits the loose length while the surviving ends follow the carriage.
- The study repeats the same release without rolling the whole scene forward. Silent jumps settle the parts without replaying the contacts. Short contacts during motion produce dust and up to three distinct metal cues. The trigger is the moving link touching the ground.
- `pipeline/column/breakup.gd` samples the projected silhouette of angled metal pieces to find a broad resting surface. Five panels on the PLZ-05, 2S19 and Raad-2 changed orientation. Their 3D art and vertex attributes are unchanged. Debris destinations reserve space beyond the selected wheel.

The simulation covers the two terminal wheels and the adjacent length of one track. The rest of the belt stays on its contour. The break is a visual effect at vehicle loss. The game does not slow or disable a moving tank after a nonterminal hit. The collision approximation includes the supporting wheel, end wheel, guard, ground and partial contact with the lower tail. Links can still pass through a fine fitting, building, passing vehicle or other falling piece. The debris clearance is a placement preference. Some spacing error remains where a loaded shoe meets uneven ground.

## Reference and checks

The [track repair recording](https://www.dvidshub.net/video/114175/b-roll-tankers-replacing-track-pads-tank), [outer joint close-up](https://www.dvidshub.net/image/6763955/xctc-21-03) and [two track patterns](https://commons.wikimedia.org/wiki/File:T-72_tracks.jpg) informed the visible finish, joint edges and contact sounds. The motion is original. The three Poly Haven sets credited in [the archive](../reference/loss/SOURCES.txt) supply the pitted metal, worn plate and oxide detail. See [tanks](FLEET.md) and [artillery](ARTILLERY.md) for model sources.

1. Run `python -B pipeline/atmos/land.py` with the source recording and the existing atmosphere archive to recreate the six field effects. Import with Godot 4.8. To re-bake angled panel support, follow the column build in [the artillery notes](ARTILLERY.md) and include `30 31 32 33` after the separator for `pipeline/column/breakup.gd`. Rebuild the metal stream after changing any geometry or group order.
2. Run `python -B tests/check.py --replay source --only links links-view links-film tyres-shoes wreckage separation traverse shaders catalogue`. The 833 link checks exercise both sides, both ends, the same 64 moving releases at irregular intervals, quiet skips and a later cut. In the slope run the worst final pin spacing deviation was 3.45% or less. The highest minimum ground clearance on a free strip was under 2 mm. Repeating the new grade produced no further displacement.
3. Capture `links-2160`, `shoes-2160` and `links-film` in the [secondary test host](HANDOFF.md). Use `python -B pipeline/column/links_review.py VIEWER ROADS` with the two corresponding packaged run folders. The script verifies every source size before replacing any comparison.
4. Run `python -B pipeline/atmos/field_reel.py links MOVIE --quality 22` on the movie folder. The encoder aligns the seven takes with the stereo recording and checks the output clock. The Type 99A and Raad-2 play at half speed. The gallery has 660 game frames, eight pairs and 44 native-resolution detail images.
