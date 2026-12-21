# Low pass

[Compare the four jets in 4K](atlas/jets.html) · [Play the film with sound](atlas/jets/pass.mp4) · [Source credits and original records](../reference/jets/SOURCES.txt)

Start in the **F4** unit viewer. From the rifle section press **Right** seven times. Choose **1–4** for the F-16, J-10, Su-27 or Phantom. Try the last one, press **V**, then **L** and **R**. Watch the rear crew member look across the turn while the front pilot follows the horizon.

| Key | What to look for |
| --- | --- |
| V | Switch between the ordinary circuit and two crossing passes at different heights. |
| C | Place an observer on the ground. R gives a higher view. Listen as the intake passes the microphone. |
| W | Look in from outside. R changes side or, on the Phantom, looks into the other seat. |
| L | Ride inside. R steps through the pilot or observer, controls and glass display. |
| Y | Look into the exhaust. R moves to the tail and trailing edge. |
| Space, F3 | Freeze the motion or hide the controls. Repeat the active lens key to return outside. |
| D | Step through damage. At the fourth step the [aircraft loss controls](AIR_LOSS.md) take over. |

The same models and effects run in matches and Sandbox. The figure eight, special lenses and repeatable passes belong to the viewer. Changing the camera never steers a match unit.

## [FICTIONAL] What moves

| Aircraft | Source and changes | Moving panels | Airframe triangles |
| --- | --- | ---: | ---: |
| F-16 | New [romel2021 exterior](https://sketchfab.com/3d-models/f16-cred-4b53e9a27fb542ddaf44f14f04979fcf). Side stick, centre display, two tanks and split brake panels beside the exhaust. | 9 | 115,502 |
| J-10 | Retained [mgg8’s delta](https://sketchfab.com/3d-models/chengdu-j-10-65357-6060d4d53f2c4e80abdf4059b912db3a). Working canards and trailing edges, refitted doors, cockpit and engine. | 7 | 79,277 |
| Su-27 | New [manilov.ap exterior](https://sketchfab.com/3d-models/su27-1e4d5f1551a94e75b407bb5119fca8c2). Paired rudders, independent control surfaces, discoloured nacelles and a pale nose. | 6 | 98,802 |
| F-4E | New [ilikeboeings.snk.123 exterior](https://sketchfab.com/3d-models/f-4e-phantom-ii-f1a700d3b7bd4b18b2740d6843bf3bc2). Canted tailplanes, two occupied stations, shielded exhausts and a desert finish. | 7 | 117,447 |

Counts include the cabin and glazing and exclude the people. The [linkage table](../assets/units/flight/linkage.tres) holds a point and axis on each hinge plus four coefficients for pitch, roll, yaw and brake movement. [Surfaces](../code/flight/surfaces.gd) applies rigid rotations around those axes. The [viewer course](../code/flight/flyby.gd) uses terrain heights sampled ahead and behind the aircraft, anticipates a turn with the pilot’s head and eases the fuselage into the bank. [Observer placement](../code/flight/jet_lenses.gd) scores candidate positions against roofs and nearby tree crowns once per station. A few branches can still enter a shot, especially with a manual orbit.

The [pilot](../code/flight/aviator.gd) uses two upper-body passages from the Carnegie Mellon motion capture database, 86_09 and 13_05, retargeted for [the earlier helicopter crew](ROTARY.md). Those clips capture movement outside an aircraft. The turns, wrists, grip, feet and breathing hose are animated in the game. The side stick has much less travel than the central handle. The head turns independently of the visor reflection. Seat and headgear offsets are in [cockpit.py](../pipeline/jets/cockpit.py) and [mask.py](../pipeline/jets/mask.py). Distant aircraft release the pilots. The wing panels remain active.

The [4K paint](../pipeline/jets/livery.py) includes new markings, surface seams and uneven wear. Two CC0 Poly Haven metal scans and paint detail from a public-domain F-16 photograph supply texture variation. The instruments use the shared [rotary-wing sources](../reference/rotary/SOURCES.txt). Horizon marks respond to the displayed attitude. The panel and green glass are visual props.

[Exhaust](../code/flight/efflux.gdshader) bends a sample of the opaque background behind each engine. A geometry-depth check keeps nearer objects clear. [Wing mist](../code/flight/condensation.gdshader) integrates a short volume over the actual swept region of each wing. It responds to the turn, speed, bank, region and wetness. Both effects use the game clock and stop on pause. These are visual approximations. No fluid or aerodynamic solver runs here. Heat distortion depends on the background visible to the current camera.

In Sandbox, placing a mark on the moving face of a panel stores the contact in its own coordinates. [The transfer](../code/flight/split.gd) hides the hinges and switches to four matching [loss sections](AIR_LOSS.md) before the break. The controls settle on the way down. Marks transfer to the fragment that holds them. The panels do not individually simulate structural failure.

## [FICTIONAL] Sound at the lens

The [audio edit](../pipeline/atmos/jet_sound.py) bakes eight independent mono tracks using seven public-domain DVIDS videos. [The mixer](../code/atmos/jet_voice.gd) positions the engine and intake on opposite parts of the airframe. It measures the change in range at the active lens, ignores abrupt camera changes and fades to a separate interior recording near a pilot. The intake and cabin tracks are shared. The J-10 has a designed blend of the other jets. The QF-4, Ukrainian Su-27 and F-16 recordings are listed with edit points and authors in the [source record](../reference/jets/SOURCES.txt).

The shapes, colours and liveries draw on several variants. No flight or weapon performance was extracted. Match balance, armour, penetration and sensor values remain editable game parameters in [the balance guide](BALANCE.md).

## Rebuild and review

Use the committed assets for ordinary builds. Only rebaking needs the local archives and Python dependencies listed in the [credits](../reference/jets/SOURCES.txt), the geometry and paint tools described in [Rotary wing](ROTARY.md), and Blender for the portraits. Keep the original GLBs, publisher records and sound sources outside the player. The single-airframe exporters accept an optional stem from `falcon chengdu flanker phantom`.

```powershell
python -B pipeline/jets/sortie.py
python -B pipeline/airloss/pieces.py falcon chengdu flanker phantom
python -B pipeline/atmos/jet_sound.py
```

Run one headless import with the bundled engine. Check the skin, normal and roughness maps for high quality block compression and mipmaps. Rebuild the four production portraits with [extract.gd](../pipeline/cards/extract.gd), [prepare.py](../pipeline/cards/prepare.py) and [studio.py](../pipeline/cards/studio.py) for `unit-0-7 unit-1-7 unit-2-7 unit-3-7`. Run [atlas.py](../pipeline/cards/atlas.py) with all 73 inputs present. The [bulk flight command](../pipeline/flight/bake.py) delegates to the same model builders. Rebuild the breakup sections and portraits whenever the shape changes.

Use `Build.cmd` to export and `python -B tests/check.py --release --replay player` for the complete check on the original workstation. [Jet tests](../tests/jets.gd) cover 6,030 seated poses, all 29 hinged surfaces, impacts on moving geometry, transfer across a break, pause, pilot streaming and two sample frequencies. Across the 30 and 90 Hz comparison the largest difference between attitude vectors was 0.00643 radians or less. Sampled glove contacts stayed within 1.6 mm of the grips in model space. [Audio checks](../tests/audio.gd) test tracking, crossing, cabin perspective, pause and loss. These are repeatability tests of the game.

The [gallery](atlas/jets.html) includes 20 earlier and 20 current matched views, 40 seat and detail views, 32 frames from passes and the controls. The earlier views use the source checkout before the new artwork. All current views and the film use the Windows player. The [capture host](../pipeline/inspect_player.py) records the ordinary Vulkan viewport on the hidden secondary display. Use fresh capture names. Only run one render at a time. Preserve the old checkout for the comparison baseline.

| Capture | Output | Gallery command |
| --- | --- | --- |
| jets-pairs with the prior source | 20 views | `python -B pipeline/atmos/jet_proofs.py prior captures/before93-jets-pairs` |
| jets-pairs | 20 views | `python -B pipeline/atmos/jet_proofs.py current captures/release93-jets-pairs` |
| jets-cabin | 40 views | `python -B pipeline/atmos/jet_proofs.py seats captures/release93-jets-cabin` |
| jets-crossing | 33 views | `python -B pipeline/atmos/jet_proofs.py crossing captures/release93-jets-crossing` |
| jets-film | 16 takes | `python -B pipeline/atmos/field_reel.py jets captures/release93-jets-film` |

The film is 1,456 frames at 1920 × 1080, 30 fps, with 2,329,600 stereo samples per channel at 48 kHz. The edit takes each interval from the engine recording using 13 picture anchors. The lowest decoded channel correlation across the cuts was 0.99909. No music or replacement soundtrack was added. The capture uses a fixed simulation rate and gives no real-time frame-rate measurement.
