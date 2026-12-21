# Rotary wing

[Flight film and 4K comparisons](atlas/rotors.html) · [Play the film directly](atlas/rotors/flight.mp4) · [Source record](../reference/rotary/SOURCES.txt)

**[FICTIONAL]** These aircraft are visual interpretations. Several references show different variants. All dimensions, poses, marks, display readings, rotational rates, environmental effects, timings and sounds here describe the game. They do not measure the performance of real aircraft. Keep data edits in the [balance system](BALANCE.md).

## Ride along

From the first infantry unit in **F4**, press **Right** eight times and choose a force with **1–4**. **V** puts the aircraft on the ground. Listen for the turbine, look for the weight leaving the tyres or skids, and follow the ship through a climbing turn and back onto the same patch of field. The whole sequence takes 46 seconds. Press **V** again for a continuous fly-past.

| Input | View | What to look for |
| --- | --- | --- |
| C, then R | Ground and tower | The tripod stays in place. A wing or tail can pass in front of the sunlit cabin. Try both positions during the same landing. |
| W, then R | Through the canopy | The two people turn independently behind the glazing. Watch reflections go over the face and the gasket around the edge. |
| L, then R | Both faces, then both sets of controls | The panels wake up as the rotor gathers speed. The gloves stay with the levers through a bank. |
| Y, then R | Main and tail heads | Compare the slowly moving blade roots with the fast tips. The Apache carries a stationary dome above the head. |
| Space, F3 | Pause, clean view | Hold a pose, then orbit and zoom. Press the active station key again to return to the previous exterior view. |
| D | Surface wear | Inspect successive surface strikes. In build 91 the fourth press restores a clean aircraft. |

The moving blades, paint and glass, crew, mixed sound and disturbance of ground cover are shared with the match. The close cameras and takeoff circuit are presentation tools in the viewer. They do not change match altitude, readiness or weapon ratings.

## What changed

| Key | Subject | Airframe triangles | Main / tail blades | Visible changes |
| --- | --- | ---: | ---: | --- |
| 80 | AH-64D Apache | 163,238 | 4 / 4 | Stepped canopies, wipers, nose optics, fixed dome and paired tail blades |
| 81 | Changhe Z-10 | 71,730 | 5 / 4 | Narrow faceted body, tandem windows, angled controls and separate engine intakes |
| 82 | Mi-24 Hind | 145,033 | 5 / 3 | Two bubble frames, engine outlets, canted wings and landing gear |
| 83 | AH-1J International Cobra | 166,960 | 2 / 2 | Slim nose, two engine covers, skids, exposed linkages and worn sand finish |

Triangle counts are for the seven source surfaces of each airframe. People, controls and the moving blade sections are separate. Three hulls use **manilov.ap**'s CC BY 4.0 work. The Cobra is an adaptation of a later model. The Z-10 is a new mesh built against photographs. The paint uses a 4096-square colour, normal and material set per aircraft, a separate glazing pair and a shared 2048 × 1280 instrument atlas. The twelve large images use mipmaps and high-quality GPU compression. The purchase portraits use the same parked blades and canopy shapes.

### Motion and sound

[Aircrew preparation](../pipeline/people/aircrew.py) extracts and blends four passages of upper-body movement from Carnegie Mellon Graphics Lab subjects 86 and 13. The two 60 Hz performances retain their own head and shoulder motion. The actors were recorded outside a cockpit. [Aviator](../code/flight/aviator.gd) supplies the seated fit, inverse kinematics, helmet limits and lever contact. The two crew appear inside 52 game metres and remain until 63. This gap avoids constantly creating and removing people when the camera crosses the threshold.

[Flight](../code/flight.gd) separates the suspended fuselage, rotor tilt and blade phase. [Lift](../code/flight/lift.gd) integrates one speed curve across startup, flight and shutdown. The game keeps the last angle between cycles. [Rotor](../code/flight/rotor.gd) builds closed airfoil sections with separate shadow geometry. The [exposure shader](../code/flight/shutter.gdshader) follows the angular sweep, and the [bend function](../code/flight/cone.gdshaderinc) is shared with the shadow. Watch the blade tips droop at rest and rise under load. Two nearby downwash sources can press grass and small plants. The ground recovers as the aircraft leaves. Dust and foliage need a surface close enough to the disc.

[The sound bake](../pipeline/atmos/rotors.py) separates turbine and air pulses for five mono sources. The player positions them separately in stereo and changes pitch and level with the pose and listener. DVIDS supplied Apache and AH-1W recordings. LEJ.approach/dvldi's Hind pass at ILA Berlin is used under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The Z-10 is a blend of two other aircraft. The shared turbine and related Cobra recording are approximations. Source times, hashes and transformations are in the [credits](../reference/rotary/SOURCES.txt).

## Rebuild

The game runs offline with the assets already in the checkout. Rebuilding the art needs the original files named in the source record, including the shared paint, photographs and motion masters. In a Python 3.11 environment use NumPy, SciPy, Pillow, OpenCV, Embreex, manifold3d and the shared column and audio pipeline dependencies. The local environment lives under `.work/tools`. Run from the project root.

```powershell
python -B pipeline/rotary/welds.py --pitch .022
python -B pipeline/rotary/shell.py apache storm hind cobra
python -B pipeline/people/aircrew.py
python -B pipeline/atmos/rotors.py
```

The shell command also writes the tandem contact table, consoles and four headgear and controller models. For an experiment supply `--out` pointing to a scratch directory. Use `--quick` only there. The bulk flight exporter routes rotary subjects to the same script. Import serially with the bundled Godot. For the atlas use the [scene extractor](../pipeline/cards/extract.gd) and [studio](../pipeline/cards/studio.py) on `unit-0-8`, `unit-1-8`, `unit-2-8` and `unit-3-8`. Run [atlas.py](../pipeline/cards/atlas.py) with all 73 portrait PNGs present. `Build.cmd` exports the player and copies the credits.

## Check the result

The [rotor check](../tests/rotors.gd) covers 22,088 samples including the frozen pose, takeoff, separate phase integration at 30 and 90 Hz, repeated loops and the lowest support vertices. The flat-pad contact test allowed 8 to 12 mm of visual compression on these meshes. The [aircrew check](../tests/aircrew.gd) runs 9,688 pose samples, verifies both grips, separate performances, pause, removal, re-entry and retirement. These are art-space checks. Uneven ground away from the viewer, dense vegetation and different camera distances need visual inspection as well.

```powershell
python -B tests/check.py --replay player --only rotors aircrew audio shaders rotors-pair rotors-seats rotors-lift rotors-film
```

For GPU review use the project's hidden secondary-display host in [inspect_player.py](../pipeline/inspect_player.py). Run one player at a time. The inputs to [rotor_proofs.py](../pipeline/atmos/rotor_proofs.py) are the earlier `before91-rotors-pair` as `prior`, followed by `release91-rotors-pair`, `release91-rotors-cabin` and `release91-rotors-rise` as `current`, `seats` and `lift`. Each set retains the native 3840 × 2160 grid. There are 20 matching pairs, 32 detail frames and 45 takeoff views including the controls.

The `rotors-film` run records 13 shots at 1920 × 1080 with the game sound. Assemble with `python -B pipeline/atmos/field_reel.py rotors captures/release91-rotors-film`. The encoder locates each take on the continuous sound timeline, verifies the frame counter, trims the intervening setup, and checks 1,267 frames and the stereo stream. The player supplies all imagery and sound.
