# After the hit

**[FICTIONAL]** These are game effects. The external appearance comes from the vehicle artwork, photographs, a scan and the renderer. The choices of motion and colour are artistic. No wreck is a reconstruction of an incident. The [balance file](BALANCE.md) still controls gameplay.

[Compare all eight vehicles](atlas/loss.html) · [Play the 24-second film](atlas/loss/separation.mp4) · [Source record](../reference/loss/SOURCES.txt)

The [track study](LINKS.md) uses the same release frame. Y follows the affected end, U changes the break on a wreck and R repeats both motions together. [Inspect the split runs](atlas/links.html).

## Try it

Open **F4** from deployment and choose a tank or artillery. Pick a force with **1–4**. Drag to orbit, use the wheel for distance and toggle **F3** for an unobstructed view. **V** starts the firing exercise. Stop midway through a turn to change the pose at breakup.

| Control | What to look for |
| --- | --- |
| **D** four times | The first three presses add marks. The fourth retires the vehicle from its current pose. Press again for a fresh vehicle. |
| **Space** | Freeze and resume. Applying the last hit while frozen shows the settled wreck straight away. |
| **H** | While wrecked, cycle through seated, caught and free. The same camera and initial pose help show the differences. Before loss, H follows the hinge. |
| **C** | Inspect the ring after the loss. C again restores the exterior. On a damaged vehicle still in service it follows a mark. |
| **Y** | Inspect a wheel. Switch back with Y. |
| **R** | Repeat the current loss. Press R while held, then Space to watch from the beginning. |

In [Sandbox](SANDBOX.md) try more than one vehicle on sloping ground. Select **Fire** and **Ruin**, then **Shift-click** the target. Step with **Period**. A live loss chooses a response from a repeatable seed that includes the unit, model and last marked surface. Selecting an outcome explicitly is a viewer control.

![A separated assembly above the hull](atlas/loss/20-air.webp)

## What moves

The body retains its suspension and responds to the ground. Loose baggage and sheets start at their existing attachment points. The main assembly retains its aim, recoil, paint, wounds, carrier and remaining fittings. The three outcomes share that pose.

- **Seated** rocks the assembly around the edge before it settles on the deck.
- **Caught** keeps one side against the edge and leaves the opposite side raised. The cast base and a damaged lining are visible through the opening.
- **Free** moves the entire assembly under gravity. A fixed 90 Hz step integrates rotation, contact impulses, sliding and rolling. The model supplies support points around its rim, corners and shoulders. The current gun contributes more contact points along its length. The height field and a simplified deck support the moving part. Where it settles depends on the slope, the pose and the off-centre impulse.

The solver checks the projected centre against the polygon formed by near-ground supports. A corner or the end of a tube can change the next rotation. If the centre is outside that polygon, gravity continues to tip the assembly. A later terrain cut updates the support height of a resting piece while preserving its horizontal placement. The late height adjustment is a visual approximation. There is a finite time limit, and detached parts can cross each other, buildings or another unit. Wrecks do not become new combatants or change pathfinding. Thin aerials and fabric are excluded from the rigid contacts.

## Surfaces and sound

The lower shell has an open deck. A stepped steel lip overlaps the lower sheet, with bolt heads, a dark return and an inner floor. The floor comes from a cropped and reworked portion of [3dtomchuk’s T-72B scan](https://sketchfab.com/3d-models/destroyed-russian-tank-t-72b-246100389e1f49fc9d325473abc04723) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The eight designs use the same recess with different orientations and four sets of broken lining and leads. It is a visual stand-in for the interior. The upper housing has its own base. Hardware ray queries see the separate surfaces as they move.

The surface blends a stripped coat, heat-darkened iron and warmer oxidised patches. Paint persists around cooler edges. The crack pattern and normal relief use three Poly Haven materials. The dust and position of the first ground contact come from the solver. The positional metal sounds use short edits of [Cpl. Marco Mancha’s field recording](https://www.dvidshub.net/video/114175/b-roll-tankers-replacing-track-pads-tank). The initial flash and short plume in the viewer are private to the study. The field keeps its own explosion and fire events. See the [adaptation details and archive checksums](../reference/loss/SOURCES.txt). The Windows build carries these in `credits/loss.txt`.

## Rebuilding and checking

The player uses the baked models, shader inputs and audio in the checkout. Authoring requires the separate originals listed in the credits.

1. Follow the [tank](FLEET.md) and [artillery](ARTILLERY.md) tool setup. Add `fast-simplification` for the scan. Put the source model at `reference/column/models/tomchuk.glb`, the twelve photographic maps in `reference/loss/materials` and the four reference clips and photographs in `reference/loss/video` and `reference/loss/photos` as recorded in the manifest.
2. `python -B pipeline/column/column.py 20 21 22 23 30 31 32 33` cuts all eight shells after their light bake. Run `seating.py`, `socket_mesh.py` and `tempered.py` from the same script directory. A complete unfiltered column build runs all three automatically. The first writes `code/column/sockets.gd`. Keep its anchor table, the authoring table in `collar.py` and the moving rig in `traverse.gd` aligned.
3. Run `python -B pipeline/atmos/land.py`. Import through Godot 4.8. Follow the [shaped mesh and archive steps](ARTILLERY.md) with all eight subjects in the filter. Include the matching picking stream and contact records in the update.
4. `python -B tests/check.py --replay source --only separation traverse wreckage shaders audio fire_mix catalogue loss loss-film` checks support, replay, shader inputs, audio, controls and capture timing. The slope batch includes 280 directed releases. A separate pass checks all eight decks, lower covers, ground signals, rigid queries, quiet skips, variable frame steps and a subsequent cut.
5. Use the [isolated capture setup](HANDOFF.md) with `loss-1080`, `loss-2160` or `loss-film`. `python -B pipeline/atmos/field_reel.py loss <folder> --quality 22` aligns each cut against the actual movie writer, extracts the stereo track and checks the encoded result. The gallery pairs seated and caught at the same viewpoint. The four full-resolution studies per vehicle include the exposed floor, a raised edge, the airborne assembly and its resting place.
