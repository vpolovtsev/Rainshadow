# Under the tracks

[Open the film and compression map](atlas/roll.html) · [Watch the stereo film](atlas/roll/crossings.mp4) · [View the reference list](../reference/rollover/SOURCES.txt)

In **F8 Sandbox**, choose a force and press **I**. The game finds an open stretch, lines up a tank and waits. Choose Artillery first to use a tracked gun. Press **K** to run, **K** again to hold, or **Period** for one step. Right-click beyond the car to take another pass from a different angle. A second press of **I** adds the next course. Earlier dents stay on the map until you reset.

| Course | What to watch | Windows player stills |
| --- | --- | --- |
| Saloon | Compare the strip between the tracks with the two tracks themselves. The wall opens in separate bays and the lamp folds. | [Intact](atlas/roll/saloon-original.webp) · [First pass](atlas/roll/saloon-scar.webp) · [Return](atlas/roll/saloon-return.webp) |
| Panel van | A track runs along one side. Follow the roof crease from the windscreen to the back doors. | [From above](atlas/roll/van-plan.webp) · [Far side](atlas/roll/van-flank.webp) · [Rail](atlas/roll/van-detail.webp) |
| Estate | Look past the car. Rolls from the bottom of the stack push out around the hull. | [Roof](atlas/roll/estate-heel.webp) · [Falling bales](atlas/roll/estate-drop.webp) · [Loose rolls](atlas/roll/estate-post.webp) |
| Verge | This tree was already growing on the map. Order a tank through a stand to try it. | [Approach](atlas/roll/grove-start.webp) · [Trunk](atlas/roll/grove-fall.webp) · [Crown](atlas/roll/grove-rest.webp) |

The three filmed runs last 5.6 seconds each. Choose a run and jump to first contact. Hover over the map and step through the film to see the change at one point. The map follows the car even as it moves and turns. The return pass and tree sequence are separate stills.

## What changes in the match

**[FICTIONAL]** Contact, deflection, friction, speed loss, material strength and dimensions are game approximations. A cell reading of 70% means that part of the game shell lost 70% of its original height. The heat map uses a 20% threshold for area. These values describe the in-game shape.

1. [Routing](../code/sim/ground.gd) gives tracked vehicles a route through street cars and yard stock. Lighter vehicles and pedestrians try to go around them. Buildings remain solid. [Contact](../code/sim/crossing.gd) checks the space swept through by the turning body, including the corners. It samples the actual gap between gateposts. The map updates after the step so several vehicles can change a street together.
2. [Sheet deformation](../code/sim/folding.gd) stores 13 × 29 samples of each damaged car. Each tread and the belly load different parts of the roof. Neighbouring heights limit a crease, drag pulls sheet sideways and a later contact can push it farther down. Road wheels sample the remaining surface. [Parking](../code/hamlet/parking.gd) switches the individual car to a denser mesh, updates paint and glazing from the same field and releases broken panes once. A small closed mesh follows the dent for ray queries.
3. [Street fixtures](../code/hamlet/bent.gd) bend near the point of contact. The lamp stops casting light, cable sags and glass falls. The wall loses support only where the body passes. [Loose rolls](../code/hamlet/rolls.gd) can settle and start moving again when another vehicle reaches them. [Trees](../code/growth/windfall.gd) pivot around their planted roots and lean away from the shoulder of the vehicle.
4. Sound, dust, shards and loose pieces follow the visible contact. If the street was hidden, returning to it shows the changed state without replaying an old crash.

The shell represents a single continuous surface. Repeated passes leave permanent folds, but doors and axles remain attached. The vehicle body drives most contacts. Fine fittings, loose pieces and branches may intersect. The loose roll solver uses simplified shapes. Unit collisions and building damage follow their own rules. Debris has a lifetime and a budget.

## Artist notes

We studied the onset of roof collapse, the flat trail behind a track and the surviving edges in [Sullivan Laramie’s M88A2 demonstration](https://www.dvidshub.net/video/333658/marines-crush-car-during-family-day), especially 00:17–00:22 and 00:57–01:02. The [bent barrier](https://commons.wikimedia.org/wiki/File:A_crashed_metal_barrier%2C_probably_from_a_vehicle_impact.jpg), [broken lamp](https://commons.wikimedia.org/wiki/File:Broken_lamppost_-_streetlight_collision_on_A899_Livingston_Road_-_geograph.org.uk_-_990599.jpg) and [pavement at a bollard](https://commons.wikimedia.org/wiki/File:Damaged_Bollard_%26_Pavement.jpg) informed the break positions.

[pipeline/atmos/collision.py](../pipeline/atmos/collision.py) builds six variations from CC0 recordings by craigsmith, Saladsounds, northern87, kyles and ianoboe. [Credits and source hashes](../reference/rollover/SOURCES.txt) ship with the player. The film uses the stereo game mix.

## Rebuild and review

1. Keep the original [parked vehicle](PARKED.md) source files and their compiled `.work/kerb/objects/*.coach` files together. Run `python -B pipeline/hamlet/pressure.py` and then the Godot console with `--headless --path . --script res://pipeline/hamlet/pack.gd -- pressure`. Long edges split at shared points, preserving the surface area and all material channels. Only damaged cars switch to the extra geometry.
2. Run `python -B pipeline/atmos/collision.py` with the five original MP3 files in the reference archive. Import assets and build normally.
3. Run `python -B tests/check.py --replay source --only rollover drive-lane drive-film yards parking woodland traverse sandbox-720 shaders`. The return pass uses the same right-click order as a player. The test also checks the earlier dents after the vehicle turns around.
4. Use the [isolated capture setup](HANDOFF.md) for `roll-2160` and `roll-film`. Export the named 4K frames as full-resolution WebP. Run `python -B pipeline/atmos/field_reel.py roll <film-folder> --quality 20`. Keep the video and `compression.js` from the same run. [The recorder](../code/inspection/rollover.gd) samples the grid and vehicle pose after each draw. The film writer checks the cuts, length and sound. The content check walks all 504 frames and verifies that no cell regains height.
