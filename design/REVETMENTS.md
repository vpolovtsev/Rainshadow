# [FICTIONAL] Open field trenches

**T** starts a trench in a match. **R** turns the blueprint. In **F8 Sandbox**, choose **Structures** and **Field trench**. Place a rifle section near either end. Switch to select with **V** in Sandbox. Right-click the completed trench with a single foot section selected, or press **G** and click it. **U** pays for fortification. **G** again orders the section out. The improvements wait for the next section.

[See the eight moving views and compare native 4K frames](atlas/revetments.html) · [Open the short film](atlas/revetments/bank.mp4) · [Visual reference and asset credits](../reference/revetments/SOURCES.txt)

## Ground and timber

Five increments enter the same terrain edit bins as impacts. The landform lowers a drainage channel between an observation step and a broken lip, fading at the ramps. The corresponding records have a negative third component. The absolute value minus one is a rotation. The fourth component is the additional fraction excavated. The combined trench term has separate limits from shell craters. Rebuilding over a cut has a depth limit, and shell impacts can still deepen or disfigure it.

The authoritative visual samples are in `code/terrain/trench.gd`. Keep the portable sampler, `pipeline/grade/surface.hpp` and `code/terrain/relief.gdshaderinc` together. Dense contact cells, the ray-query ground and the visible mesh all see the cuts. The frame of the lining follows the slope before excavation. It can bridge a subsequent crater until it breaks. The steps are part of the model. Feet sample the earth below each tread.

The open structure has 33 independently releasable groups. Each release samples the ground on a finer grid than a building. The broken boards keep their own finish under the dirt and settle in the channel. Removing the supports clears the fortification and leaves a permanent cut. It no longer accepts a garrison.

## People and protection

The closest reachable entrance receives the order. The group takes the farthest posts first. A visible hit can leave a casualty among the boards. The same individual rifle sockets and shoulder animations used outside the trench provide the flashes. Each of 29 scanned sacks rests on a local soil sample or a lower course. The two instanced meshes and the ray scene read the same positions and work order.

A finished trench holds one friendly foot section. The default damage reduction is 60% on entry and 76% at full fortification. See [Balance](BALANCE.md) for the two multipliers. A nearby section can still benefit from the less effective passive earthwork. House commanders can build one when they hold the nearby objective, assign infantry and pay for fortification.

The simulation grants occupancy when the section reaches the ramp. Individuals finish filing in on the animation clock. When leaving, command control is immediate. The last person may still be clearing the exit. Shoulders, loose equipment and adjacent fallen bodies can intersect. The simulation treats cover as a group benefit and does not trace a shot through every board or sack.

## Reproduce

1. Run `python -B pipeline/hamlet/revetment.py` at the repository root. The script updates the shadow record for this structure. Run the three Godot scripts listed at the top of the file to package the original, loose geometry and support graph.
2. To refresh the UI, use the project engine headless with `--script res://pipeline/cards/extract.gd -- site-5`, then `python -B pipeline/cards/prepare.py site-5`. Render with Blender in background mode using `--python pipeline/cards/studio.py -- site-5`. The UI render adds a soil sample taken from the same profile. Save the full image in the local `design/studies` directory and rebuild `assets/cards.bin` with `pipeline/cards/atlas.py` from all 73 current stills.
3. Run `Build.cmd`. For headless coverage use `python -B tests/check.py --replay player --release --only trenches grade fracture rubble revetments revetments-film`. The first test checks the actual visible weapon socket on each house's rifle section. The replays use player controls to exercise assignment, fortification, departure, return and demolition.
4. For images use `python -B pipeline/inspect_player.py trenches-2160 --name NAME`, then `python -B pipeline/atmos/revetments_proofs.py NAME`. The moving preset is `trenches-film`. The reel key is `revetments`. Use a separate name for each inspection.
