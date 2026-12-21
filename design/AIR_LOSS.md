# Ground contact

[Open the eight aircraft studies](atlas/arrivals.html) · [Play the stereo recording](atlas/arrivals/breakup.mp4) · [See visual sources and recording credits](../reference/airloss/SOURCES.txt)

## Try a loss

In **F4** start at the rifle section. Press Right seven times for fixed wings or eight times for helicopters. Pick the force with **1–4**. Three presses of **D** mark the paint. The fourth releases the aircraft. Space holds the current pose. The normal half-speed button and free orbit work during the fall.

| Key after release | Effect |
| --- | --- |
| R | Rewind to the recorded pose. Play the same loss again. |
| V | Start from the same pose with a different loss of control. R now repeats this variation. |
| C | Change between following the aircraft and a fixed camera near the impact. Return from a part to the aircraft. |
| Y | Follow a loose section. Press again for the next one. The last returns to the aircraft. |
| D | Restore the intact model. |
| F3 | Hide or restore the viewer controls. |

Try **V** before a helicopter is damaged to run the start and landing circuit. Release it just above the pad, then compare a pass at speed. A gentle drop can leave the frame together. The field in this viewer belongs to the subsequent deployment. The viewer leaves the ground, foliage and structures intact.

In **Sandbox**, place a jet or helicopter and give it a move order. **K** holds the world. **F** opens the shot tool. Click the visible skin with Light or Heavy, then Ruin. **Period** advances one match tick. Step past the final airborne tick to make a crater. **K** resumes. The audio clock discounts the time already stepped. The Sandbox shots in the gallery use the same input actions.

## [FICTIONAL] What the game computes

These are editable game and presentation values. The eight releases are examples from the ordinary renderer. No frame-by-frame aircraft animation or video is played into the scene.

1. A destroyed jet or helicopter leaves the active roster immediately. [drop.gd](../code/sim/drop.gd) integrates horizontal travel, bounded drift and yaw from the last velocity and strike. The 30 Hz match moves the existing radius-three vehicle blast to the landing point and delays it until the arrival tick. The change affects ground damage and nearby scenery. It does not change unit prices, health or weapons. Smaller drones retain their earlier loss behavior.
2. [flight_path.gd](../code/flight/flight_path.gd) starts at the last displayed transform and carries turn rate into the new bank. The match uses the projected low point of the arriving body to align its approach to the ground mark. The first impulse and sound use the contact on unbroken ground. The next step lets the body settle against the changed height field. The viewer has no preassigned ground edit and starts the flash at the computed contact. Physics runs at 120 Hz. Each held match tick gives four steps. An unseen loss keeps only the arrival state and the appearance needed for a quiet wreck when that patch is discovered.
3. [arrival.gd](../code/flight/arrival.gd) compares the speed, clearance and previous mark at each joint. A hard secondary hit can tear off another part. [split.gd](../code/flight/split.gd) carries over the original material and wear coordinates. The cut exposes metal lips, ribs and cable ends. The two halves of a broken blade are cut at the same station on the original profile.
4. [impact_body.gd](../code/flight/impact_body.gd) handles gravity, local inertia, bounce, friction, low-point support and sleep. A long overhang keeps rotating until it has support. [barriers.gd](../code/flight/barriers.gd) uses nearby standing footprints and approximate roof heights. A sheet can fall again when its support is removed. Loose parts have individual motion and make visual and audible contacts. They do not fire additional damage events.
5. The impact plane folds the shell and the same local shape is used for ground contacts. Marks, heat and dirt stay in body space. A flash stays at the first contact and the subsequent burn follows the fuselage. A free panel retains the amount of heat it had at separation. The turbine, rotor and shaft wind down. The separated pieces and the ground contact have independent sound cues.
6. [drop_study.gd](../code/flight/drop_study.gd) retains the pose, speed, rotor phase and playback state. [field_lens.gd](../code/flight/field_lens.gd) scores sightlines before setting down the camera. It leaves the trees and buildings in place. A camera on a loose part tries a lower angle under the branches if the first view is obstructed. Free rotation can still take the viewer behind an obstruction.

The fracture seams are authored for these meshes. This is a game approximation with rigid sections and localized vertex deformation. Debris does not collide with every other piece, wire, tree or character. The low-point sampler can miss narrow edges. The camera can see a small gap or overlap at a complex corner. Roof support uses broad shapes and the ground mark can differ from the final contact on broken terrain, a roof or the very edge of the map. Late effects and small fragments can settle outside that area.

## Rebuild and inspect

Use Python with NumPy and SciPy. Recreating the sound cues also requires imageio-ffmpeg, the [three steel and blast masters](../reference/airloss/SOURCES.txt) and the [weather and impact recordings](../reference/atmos/SOURCES.txt). The shipped game reads the checked-in products.

```powershell
python -B pipeline/airloss/pieces.py
python -B pipeline/atmos/airloss.py
.\Build.cmd
python -B tests/check.py --replay player --only shaders air_loss arrivals airfield arrivals-film audio
```

After changing an intact GLB, run the first command with the stem as an optional argument, for example `python -B pipeline/airloss/pieces.py flanker`. [saw.py](../pipeline/airloss/saw.py) describes the joint profiles. [flanges.py](../pipeline/airloss/flanges.py) finishes each exposed edge. Inspect the new section cuts. The contact file stores the original GLB digest. The content audit checks each pairing.

The images here use the release 92b exterior artwork. The new [jet study](JETS.md) includes moving panels and the current paint. Its four breakup models were regenerated with those changes. The following capture names are for release 92b. Use an unused name for another run. The test host needs its normal idle secondary display and video memory reserve.

```powershell
python -B pipeline/inspect_player.py arrivals-2160 --name release92b-arrivals-2160 --reserve-mb 4608 --timeout 1800
python -B pipeline/inspect_player.py airfield-2160 --name release92b-airfield-2160 --reserve-mb 4608 --timeout 1800
python -B pipeline/inspect_player.py arrivals-film --name release92b-arrivals-film --reserve-mb 4608 --timeout 1800
python -B pipeline/atmos/arrival_proofs.py flight captures/release92b-arrivals-2160
python -B pipeline/atmos/arrival_proofs.py field captures/release92b-airfield-2160
python -B pipeline/atmos/field_reel.py arrivals captures/release92b-arrivals-film
```

The film on this page records the game viewport and the stereo engine mix. The aircraft motion comes from the game. For the human performances in the intact helicopters, see [Rotary wing](ROTARY.md).
