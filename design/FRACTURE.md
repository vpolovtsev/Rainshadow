# Where the wall gives way

[FICTIONAL] All force, motion, visibility, cover and material rules here are game choices. The recordings show the Windows renderer.

[Watch the three impacts with sound](atlas/fracture/corners.mp4) · 15 seconds · 1080p

| Left corner | Right corner | Roof |
| --- | --- | --- |
| ![The left end opens into the upstairs bedroom](atlas/fracture/left.webp) | ![A tall section of the opposite end collapses](atlas/fracture/right.webp) | ![An opening above the centre leaves most of the lower wall standing](atlas/fracture/ridge.webp) |

Each view uses the same building, camera and light. The stills come from a second run at 3840 × 2160. Open a still for a closer look.

## Try three hits

In **F8 → Scenery → Tundra**, place a Lodge. Turn it with **R** until you can see both front corners. Press **F**, choose **Heavy** and **Shift-click** low on the left corner. Orbit the frozen building and press **period** to advance by one tick. **K** runs the clock.

Repeat with a fresh lodge, this time on the other corner. Aim high at the roof of a third. An upstairs impact can expose a room while leaving the paving, cars and lower walls in place. Click through an opening to reach a surface behind it. Try a later hit while pieces are moving, then choose **Ruin** and click a surviving wall to clear the building. Ctrl-click targets the ground.

At deployment use **F4 → Tab → Motor pool → Damage** to loop the same system. Each loop changes the contact point. **Space** holds a pose, **C** moves closer and **R** restarts. The viewer keeps a private pile so it cannot change the next match.

## What changes on impact

- [Contacts](../code/sim/contacts.gd) associate visible triangles, neighbouring pieces and floor patches with local IDs. The [picker](../code/sandbox_pick.gd) tests the surviving triangles, including exposed upper rooms.
- [Structural wear](../code/sim/structure.gd) persists on the building. Removing a contact redistributes weight. Isolated pieces lose support. The simulation repeats the test when a neighbour fails. A seed derived from the plot, contact and edit keeps a replay repeatable.
- [The field](../code/sim/ground.gd) removes occupants on a breach and rebuilds the low blocking rectangles. The original roof extent still matters to the camera. A roof hole by itself does not open a route at street level.
- [The motion pass](../pipeline/grade/collapse.hpp) advances each released body in 20 ms steps for four seconds. Contacts use the neighbouring bodies, surviving storeys, earlier rubble and current ground. The [portable fallback](../code/hamlet/solver.gd) uses separate tumbling boxes and a ground sample. It omits the native inter-piece collision pass.
- [The deposit](../code/hamlet/deposit.gd) keeps one copy of each piece. If a slab underneath a fallen object gives way later, the next motion starts from its pose and estimated velocity. Torn edges use the same anchor, orientation and movement as their panel. Snow, loose glass, dust and light blockers follow the release.
- The fine layer reads old height, new height and time of arrival from the same 65 × 53 grid that supports walking and suspension. It leaves slab crests visible. Two [Poly Haven scans](../reference/fracture/SOURCES.txt) by Amal Kumar supply broken plaster, stone, surface normals, roughness, occlusion and relief.

## Limits

The pieces come from prepared seams in 17 street models and six structures. The cut chooses which of them break. Panels cannot subdivide indefinitely. Contact volumes simplify very thin and concave shapes, so loose sheets can intersect. Small chips and powder are visual. The ray pass approximates falling and settled geometry with a limited number of light blockers. The native motion and deposit are calculated at release, so a large building can still produce a frame hitch. Wire and compact obstacles use their own low-detail breakage.

## Validation and rebuilding

Build the extension with **Build.cmd**, which also imports and packages the game. The editable project uses Godot 4.8. With the source imported, the following checks use the game clock.

```powershell
python -B tests/check.py --replay source --only fracture street_rays scenery winter-720 workshops-720 fracture-720 fracture-film fracture-load
```

For an actual Vulkan capture, use the hidden host on a non-primary display. Use a fresh name for each run. The packaged player and its native library must match.

```powershell
python -B pipeline/inspect_player.py fracture-2160 --name lodge-comparison --reserve-mb 4608
python -B pipeline/inspect_player.py fracture-load --name estate-load --reserve-mb 4608
python -B pipeline/inspect_player.py fracture-film --name lodge-motion --reserve-mb 4608
python -B pipeline/atmos/field_reel.py fracture captures/lodge-motion
```

The stress case revisits one housing block, clears it in one hit, then tests a second hit during the first fall and after settlement. The log separates script input, three draws, ground sampling, solver, launch and deposit costs. The latter four occur inside the first two. These timings are diagnostic samples.

The checked-in resources work offline. For an art rebuild, use the panel files produced by the [hamlet pipeline](../pipeline/hamlet/bonds.py). Run `bonds.py`, `plates.py`, `tears.py` and `shadows.py`. After the glazing pass run `bonds.gd` and `fasten.gd` in headless Godot. For the small rubble mesh and textures run `aggregate.gd`. It reads the ten 2K JPEGs listed in [the source record](../reference/fracture/SOURCES.txt) from that folder. Use `-- --geometry` to rebuild only the mesh. Keep the original images and footage in the local reference archive.
