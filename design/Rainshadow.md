# RAINSHADOW
## Design book · The valley seen from above

A single-player real-time strategy game for Windows. Look into a living landscape through an observation camera. Follow people, not counters. Step back far enough to command a team, take a junction, bring a second formation up the road, turn control of the valley into another production site and cut the other team's command network. The last team with a command house wins. No account, service, purchase, ads or network connection in play.

This is the design target, not a list of tests passed. The acceptance condition is actual play in a moving camera, not a cinematic or a compressed still. A credible camera must survive a player reversing a move in mid-stride, following a vehicle around a bend, zooming into a face and then pulling back to read the whole field. Where the reference does not support a particular variant, distinguish a family resemblance from a verified match. Don't turn a utility van into a tracked vehicle by painting it green.

**[FICTIONAL] Engine heat and panel smoke.** At a low angle behind the turbine tank, the background trembles above the road. On a cold day the cloud turns pale a short distance behind the opening. A badly damaged vehicle can trail a darker plume from a moving panel while its ordinary exhaust continues. [Watch a vehicle pull out under smoke](atlas/exhaust.html) or [trace the sources on the model](EXHAUST.md).

**[FICTIONAL] Smoke in sunlight and at night.** A tank lays three trails. The rolls absorb light from each other as they meet. Shoot into the outer edge in Sandbox and watch the flash spread through them. [Compare a single throw with a six-tank release](atlas/whiteout.html). [Through the smoke](WHITEOUT.md) covers the moving air, depth, lighting and frame costs. The [six smoke controls](SMOKE.md) still govern visibility and withdrawals.

**[FICTIONAL] Ground disturbance.** A loose shoulder roll follows the moving edge of a track or wheel. A suspended trail outlives the turn. Try stopping, firing beside the trail and reversing under a smoke screen. [The recordings](atlas/wakes.html) compare a foot patrol, a moving column and two helicopter approaches. The [technical note](WAKES.md) covers weather, light, surface response and performance.

**[FICTIONAL] Deployment and field reports.** [Inspect the roster](atlas/command.html#compare) before play with **C**. The comparison and Sandbox portraits share the same ratings as a match. Choose a landscape from the strip of in-engine views. Test smoke in **F8**. Open **P** during a skirmish to see when your connected front expanded, how much that paid and which formations remain. The [walkthrough](DEPLOYMENT.md) covers controls and recording.

**[FICTIONAL] Command deck.** [Explore the interface](atlas/command.html) at native sizes from 720p through 4K. **V** toggles clickable field labels. The roster selects off-camera units, shows members, occupied posts, work, smoke readiness and recent damage. **Tab** opens the north-up map and a directory of current and last-seen sector reports. The directory never reads unobserved changes. Both charts take movement, rally, advance and ground orders. [Controls and authoring notes](COMMAND.md).

**[FICTIONAL] Smoke and dust.** [Breaking contact](atlas/screens.html) follows the path from muzzle to ground, then from motor to trail. Compare a small puff near a boot with a cloud rolling across both tracks. **Z** keeps the order in place. **Shift + Z** adds a withdrawal. Smoke breaks observation and direct target tracking until a clear line opens. A point on the ground remains a valid target. Exhaust, kicked soil and powder have no sight rule. [Controls, six editable defaults and rendering notes](SMOKE.md).

**[FICTIONAL] Field cover.** [Compare five landscapes](atlas/boundaries.html). Select one section and right-click visible cover to line up on its near side. Incoming damage depends on which part still stands between the section and the source. Tanks leave an open trail through a hedge or a fence and route around boulders and concrete blocks. Try the 15 models under **F8 → Cover**. [Field guide, art pipeline and test notes](FIELD.md).

**[FICTIONAL] Field trenches.** [Follow a section down the ramp](atlas/revetments.html). Press **T** to build, **R** to turn, then right-click the finished earthwork with a foot section selected. **U** adds sandbags. The default reduction to incoming damage grows from 60% to 76%. **G** orders everyone out. Losing the timber leaves the ground cut in place. See [open field trenches](REVETMENTS.md) for the artwork, movement, partial progress and tests.

**[FICTIONAL] New starts.** The map and the starting positions have separate seeds. Keep the map and roll the bases. Use the same region, player count, teams and two seeds for a repeat match, or enter 0 for the original deployment. The terrain, spaceport and main roads stay put on a new draw. The local approaches to the bases, vegetation and the settlement plan adapt to the new clearings.

**[FICTIONAL] Survey flight.** [Out of the bay](atlas/spaceport.html) follows an orbital delivery along the new service lane. The works stand 123 to 151 game metres from the pad. A covered load rides on a four-axle transporter. A player holding the port orders the service, dispatches the carrier and repairs the broken crossing. In Sandbox press **Y** to follow the uninterrupted route and **Shift + Y** to rehearse just the launch. Panning releases the camera. The rehearsal has no team or credit effect.

**[FICTIONAL] Gunfire.** A visible shoulder or mount reaches its mark before the light appears. Hold playback in **F4** and press **K** on a rifle section or **V** on an armed ground vehicle. Use **Space** to play. The [light and smoke study](atlas/reports.html) pairs the close camera with shots down one stretch of road. A thin line crosses the road for a rifle, a tank lights the ground and stirs a sheet of dust, and a high gun sends two pale clouds sideways. Tune the appearance in `code/atmos/signatures.gd`. These settings have no effect on the match ratings.

[**F5 reflection comparison**](atlas/lighting.html) · [Engine decision and native runs](ENGINE.md). Hybrid is opt-in on High and Cinematic. It augments screen reflections with hardware rays for nearby surfaces the screen cannot resolve. Press F7 for the night vision setting. Grain is confined to active night vision.

### On the ground

**[FICTIONAL]** A patrol that returns to the site of an unseen loss can find the same section members there. Exterior steps retain the actual walker after the door closes. See [Returning to the field](DISCOVERY.md) for ten native views, occupancy rules and the limits of the pose fit.

**[FICTIONAL]** A visible outdoor loss keeps the actual member, stride, kit and sleeve mesh. The shoulders, pack and boots settle against the ground, and a fresh crater wakes only nearby poses. The section loses its normal share of strength. The fallen person stays in the field until the match closes, without contributing to targeting, garrisons or territory. A surviving hit can prompt a step or an upper-body recovery during a run. Open [the study](atlas/falls.html) or see [performance credits](../reference/groundfall/SOURCES.txt).

Close views use the original uniform. Two smaller skinned meshes retain the material masks and pack as the camera pulls back. At most 36 resting or falling figures use the full skin at once. The rest retain their world locations even past the draw distance. Hidden losses never reveal an enemy through the fog. The landing uses retargeted clips and contact constraints. Characters can overlap on a crowded patch.

### Low pass

**[FICTIONAL]** The F-16, J-10, Su-27 and Phantom have new skins, occupied cockpits, movable controls, illuminated engine interiors, wing condensation and heat distortion. The two crew in the Phantom move independently. Their breathing hoses follow the masks. A hit on a moving panel follows the hinge and carries across to the matching wreck.

In F4, press **Right** seven times, then **V**. **W** looks through the canopy. **L** takes you inside, **Y** looks aft and **C** sets down a camera. **R** cycles the selected group. Press the group key again to return. **D** four times starts an aircraft loss.

[113 full-size 4K frames](atlas/jets.html) · [Low pass with stereo sound](atlas/jets/pass.mp4) · [Models and controls](JETS.md) · [Credits](../reference/jets/SOURCES.txt)

### Aircraft losses

**[FICTIONAL]** A lost jet or helicopter keeps moving after removal from the roster. The ground event happens at the end of that flight. Panels and blade sections can break away from a moving or rolling aircraft. Detached pieces have their own spin, sound and contact with the terrain. The shell takes a local crease and the burn stays on the sliding fuselage.

In F4 go Right seven or eight times. Use D four times for a loss, R to repeat, V to vary the outcome and Y to follow a separated part. In Sandbox use K to hold a moving aircraft, F to click its visible body and Period to step through impact.

[4K impact views and stereo film](atlas/arrivals.html) · [Controls, limitations and rebuild](AIR_LOSS.md) · [Sources](../reference/airloss/SOURCES.txt)

### Rotary wing

**[FICTIONAL]** Follow the Apache, Z-10, Hind and Iranian Cobra from the pad. In F4 use Right eight times from the first infantry section, then V to start the engines. C gives a fixed vantage point. R raises it. Look for the lift of the blade tips, the wheel and skid shadows separating from the aircraft, and the grass bending before the dust clears the field. W, L and Y follow the crew, interior and hubs. Space holds the aircraft and its sound. F3 hides the controls.

The two people aboard each helicopter run separate upper-body motion captures, fitted to its seats, levers and canopy. The new models, crew, downwash, sound and blade rendering also appear in play. The startup and landing circuit belongs to the viewer. It adds no runway, fuel, rearm or balance rules.

[117 native 4K views](atlas/rotors.html) · [42-second flight film](atlas/rotors/flight.mp4) · [Modelling and reproduction](ROTARY.md) · [Attribution](../reference/rotary/SOURCES.txt)

### Patrol cars

[FICTIONAL] Role 13 has four bodies with their own seats, windows, roof assemblies and wheels. Try **F4 → Left × 3 → V → H**. The M-ATV, GAZ Tigr and Toofan carry a second crew member in the ring. The CSK-181 has a remote head. The live driver follows the wheel as the suspension moves. A wheel hit can soften one tyre. When a car is lost, the roof swings down with the momentum from its last turn. The impact point, the road and the load can all change where the pieces settle. The existing patrol ratings and prices still come from the balance file.

[Matched 4K views](atlas/patrols.html) · [Stereo pass](atlas/patrols/round.mp4) · [Crew, sound and damage](PATROLS.md)

### From the wall to the door

[FICTIONAL] When infantry fortifies a building, two people bring the last bags into place. Watch one shift weight on the approach, lower the load, pull free and walk around the corner to the entrance. **F4**, **Tab**, **P** follows a worker. **N** changes sides, **H** brings the hands close and **R** replays the job. [Inspect four entrances](atlas/porters.html) or see [how the two motion captures fit the scanned bag](FORTIFY.md).

### Wheeled rocket trucks

[FICTIONAL] On the road, the M142 HIMARS, PHL-03, BM-21 Grad and Fajr-5 each have a different silhouette, cab and steering gear. A raised bed can drift down to a jam after a hit. In **F4** choose the rocket group, press **V**, then use **H** and **R** for the close views. **D** four times releases the damaged vehicle. Watch the [32-second film](atlas/carriers/rise.mp4) or [compare a truck on a wet street](atlas/carriers.html). The [source and fitting notes](CARRIERS.md) include the free models, photographs and recordings.

### Infantry in cover

[FICTIONAL] A section can enter cover between steps. A strong nearby disturbance also leads into a lower stance after the initial duck. As people turn, the front hands travel along their grips and neighbours keep clear of one another. [Two recorded walks](POSTURE.md) provide the weight shifts and foot timing. **F4** and **U** start the study. In **F8**, use **F** with a rifle section selected. [Compare all four sections](atlas/posture.html).

### Tracked vehicles

[FICTIONAL] A wreck retains its current aim. The [separation study](LOSS.md) follows the moving weight onto the vehicle deck and the local ground. **F4**, then **D** four times, **H** to change the result and **C** to inspect the torn lining. [Compare the eight vehicles](atlas/loss.html).

[FICTIONAL] [Suspended and loose tracks](LINKS.md) come from the same individual links that run around each moving vehicle. In F4 use Y to see the end and U to change the break on a wreck. In F8 a click can mark a specific wheel or shoe. [Inspect the six stages on two roads](atlas/links.html#road).

[FICTIONAL] Four [self-propelled guns](ARTILLERY.md) have individual bodies, travelling supports, recoil and a high, divided cloud. In **F4** choose artillery and use **V** for a two-shot pass. **H** follows the hinge on tanks and artillery. The [seven-shot study](atlas/guns.html) opens on the Paladin and compares each model with the earlier build.

[FICTIONAL] The [drive test](ROLLOVER.md) uses ordinary Sandbox orders and a persistent grid for each crushed car. Open **F8**, choose a force, then press **I** and **K**. A tracked chassis can open a passage through kerbside cars and stacked goods. Buildings still block it. Trucks and wheeled carriers route around the larger piles. The [film and deformation map](atlas/roll.html) play together one frame at a time.

[FICTIONAL] The [tank study](FLEET.md) separates the running gear, deck, turret and barrel on four faction models. Select a tank under **F4**, use **V** to fire and **Y** to follow the running gear. Pause and orbit the rising dust. In Sandbox a selected tank follows the Fire cursor. Press **D** in F4 while the turret is moving to check how each damage mark travels with its own plate. [Compare all four shapes and review the stereo capture](atlas/fleet.html).

### Footwork and reactions

[FICTIONAL] The [movement study](MOVEMENT.md) adds ten captured transitions and two short reactions to the field rig. Select a foot unit under **F4** and choose **Drill** or press **V**. Watch the outside stride, pause at the turn and follow the kit with **H**. In **F8** a nearby impact can interrupt a glance, a map reading or a run. [Step through the films](atlas/movement.html) to compare timing across the group.

### Kit in motion

[FICTIONAL] In **F4**, pick a group on foot and use **H** to move in on a person's equipment. **R** moves through the group without changing the lens. Four [costume studies](COSTUME.md) use CC0 exterior models with fitted gloves, a woven strap over the shoulder and different paint and wear. **C** shows the face and **G** follows the pack. The case and map have their own poses.

### Snow over the eaves

[FICTIONAL] [Roofs in winter](WINTER.md) adds a visible layer over the actual roof panels and their raised fixtures. Follow the edge from below in Tundra. In **F8**, damage one end of a house and step through the fall. The ice first travels with the panels. Clumps come loose, turn and skip onto the growing pile. The standing end retains its own cap. The wind carries the finer powder. Holding an edit keeps the contact sound until the clock advances. Weather changes the surface and the profile. Occupation, cover and income keep their existing rules.

### Under the smoke

[FICTIONAL] [Wind through the fire](CINDERS.md) adds sparks that bend into the smoke, folded flakes that land on the local slope and a fire with two audible ranges. **K** holds the release and the sound. The visual and audio clocks follow the same fire. Neither effect changes the outcome of a contact.

[FICTIONAL] In **F8**, **C** frames the last edit. The next press widens the view to include the street and the smoke above a burning vehicle. A third press returns to the previous lens. **K** holds the entire column while **F9** changes its lighting. The lower glow reaches nearby surfaces. An overhead view shows the cloud and its shadow moving in different directions. [Compare nine views](atlas/plumes.html), [watch the moving and held shots](atlas/plumes/lift.mp4) or [read about the volume and references](PLUMES.md).

### Off the rim

[FICTIONAL] All sixteen wheeled subjects have individually rotating wheels with raised tread blocks, open metalwork and a deformable contact patch. In **F4 → Tyres**, watch the hub descend as the casing spreads. On the fourth damage step the camera follows the wheel past the body, across the changing surface and into its resting pose. In the Sandbox a click on the hub can scrape the paint without flattening the rubber. [Compare nine views](atlas/tyres.html), [watch the motion](atlas/tyres/roll.mp4) or [see how the wheel and strip are made](TYRES.md).

### Behind the houses

[FICTIONAL] A house faces the street. What happens behind it depends on the neighbourhood. Village gardens follow the planks of the raised beds. Timber stacks sit in clearings in Forest. City parking rows and deliveries share the edges of blocks. Desert courtyards turn away from the street. In Tundra, split logs sit under cover near the sheds. [Compare the five landscapes](atlas/yards.html).

[FICTIONAL] **F8 → Yards** places any of twelve [yard objects](YARDS.md). Eight have solid footprints. The last standing section keeps the space occupied until the ground simulation clears it. A collision with a wall, a stack and a car can change all three in one edit. Watch cloth settle into a new hollow or follow a roll downhill by stepping the frozen clock. [Play the cuts](atlas/yards/release.mp4).

### The changing sky

[FICTIONAL] In **F4** or **F8**, open **F9** to move the light while keeping the field still. The sun and stars follow the chosen hour. Cloud banks and drifting fog follow the scene clock. The same low cloud shapes cast shade over the roads. At the edge of the map the forest climbs the surrounding ridges, giving way to bare rock and snow. See [Over the ridge](SKY.md), the [4K comparison](atlas/skyline.html) and the [time-lapse](atlas/skyline/day.mp4).

### On foot

[FICTIONAL] In the **F4** portrait and pack views, right-drag to pan and right-click to centre. **R** keeps the crop while switching people. The [fitted headgear](HEADWEAR.md) uses woven bindings, shaped cushions, a flexible microphone and a separate hairline around the neck. Compare the [nine 4K pairs](atlas/fittings.html) or [watch the changes in pace](atlas/fittings/fit.mp4).

[FICTIONAL] **F4 → Units → Face** brings the camera in toward eye level. Drag to one side while a person blinks to see the lashes turn with the lid. The [portraits](PORTRAITS.md) use moving lids, a curved eye surface, individual iris and hair patterns and a fine skin texture. [Compare nine poses](atlas/faces.html) or [watch the movement](atlas/faces/gaze.mp4).

[FICTIONAL] **F4 → Units → Pack** follows the load as a person walks, runs or stops. Use **G** for the rear view, **C** for a portrait, **R** for the next person and **M** to change pace. The [three pack sizes](PACKS.md) use the regular field actors. The loose ends settle independently. All twenty training cards for groups on foot now show the current gear. [Watch the movement](atlas/packs/load.mp4) or [compare the frames](atlas/packs.html).

### Broken pavement

[FICTIONAL] The City layout gives each full or three-way crossing its own lowered approaches. Look down the road for worn bars of paint and along the sidewalk for joint lines, inset grates and access covers. A cut can separate the concrete, dislodge the iron and expose a ragged sheet of asphalt across the lip. A second impact can remove that support. Paths and garden edges follow the disturbed terrain in all five landscapes. [Compare the crossing](atlas/corners.html), [watch two impacts](atlas/corners/crossing.mp4) or [read the implementation notes](CORNERS.md).

[FICTIONAL] The Windows player can sample the same terrain in native code. Each hit updates nearby street shadows, including the next resting place of a loose stone. The [4K impact test](ENGINE.md#fictional-live-ground-edits) measures six pairs of clicks and checks that the two sampling paths agree.

### Street lights and overhead lines

[FICTIONAL] The five landscapes carry different combinations of lights, hanging wires and markers. The first blow can darken a post or set one end of a span in motion. A later terrain edit changes how the pieces rest. **F8 → Streets** provides twelve pictures. The fixtures leave movement, territory and income unchanged. [Watch the sequence](atlas/streets/release.mp4) and [see the references](STREETS.md).

### At the workbench

[FICTIONAL] The two ground workers share a workbench. One carries timber between trestles. The other drives four nail heads in short groups of three taps. New protective clothing, tools, ties, boards and site sounds follow their motions. **F4 → Structures → Motor pool** gives a close view with **J**, a travelling view with **B** and a view of the ladder and hoist with **L**. **Space** holds the pose, **R** replays it, and **C** returns to the wide view. **H** in the workbench and carrier views follows the gloved hands. The two grips, rolled sleeves, stitch lines and timber get [four 4K comparisons and eight close angles](atlas/workwear.html). [Watch the paired cameras](atlas/joinery.html) or [open the new 4K frames](JOINERY.md).

### Building collapse

[FICTIONAL] [Local structural damage](FRACTURE.md) follows the point of impact, the remaining supports and previous wear. A local cut can expose part of the room, bring down a corner or cascade across floors. The same pieces turn, land and form a persistent pile. Breaking a floor can release pieces that were resting on it. Hinges, snow, torn edges and light blockers follow the geometry. Both **F8** and the **F4** structure viewer use the live solver. Vehicle suspension and foot placement read the deposit.

### Roadside plants

[FICTIONAL] A mown verge opens into pale seed sprays in Village. Forest has low branches under the trees, City has runners reaching the pavement, Desert has loose dry bunches, and Tundra has bent copper sedge. A tyre path can cross a tuft and press a few leaves at a time. [Compare the five maps](atlas/verges.html) or [read the plant notes](VERGES.md).

### Five landscapes

[FICTIONAL] On the same seed, Village groups farmyards along a bending main street. Forest splits into clearings, City uses blocks with service lanes, Desert turns around courts, and Tundra branches from a causeway. Each uses different frontage spacing, surface finishes and roof or entry details. See [the atlas](atlas/index.html) for interactive comparisons or [the landscape guide](REGIONS.md) for source photography and a Sandbox walkthrough.

### A match

1. **Observe.** The title and deployment interface look out onto the playable world. Choose one of four forces, landscape, weather, time of day, seed and opponents. 1v1 to 5v5 or 2/4/6/8/10 free-for-all; computer commanders start with the same rules. Allow a fast deploy. Remember the graphic and sound choices independently of a match.
2. **Establish.** Start with a command house, infantry access, ground transport and mobile units. Scout the nearest neutral sector. Drag across units, add to a group, issue a contextual order, see its destination and follow a person from the formation. The first income change must be understandable without a tutorial.
3. **Contest.** Local vision, control of the ground, links to command, cover, terrain and surviving members matter. Unknown land retains its survey, never live enemy tracks. Break contact, redirect and reinforce. No omniscient opponent orders. Opponents expand, contest ground, replace losses and threaten a headquarters, not just move straight down the middle.
4. **Build.** Spend territory income on production, improvements and fieldworks. Show a valid or invalid blueprint in the world before charging. A blocked exit holds finished production. A moving production queue and partial construction are physical changes, not just timers. Orders, production, link changes, contest and defeat must be visible and audible.
5. **Escalate.** Contest the central spaceport. Commission either a survey or a relay benefit for the team. Fabrication, dispatch, transit, obstruction, interruption, capture and the resulting strategic advantage are distinct, legible states. These are abstract game powers, not technical simulations. Resolve defeat, victory, return to deployment and play another field without a restart.

### Unit ledger

**[FICTIONAL]** The player has 16 orders per faction and 64 combinations. [Balance guide](BALANCE.md) covers every rating, field limit and override. Open **Edit Balance.cmd** for the roster editor or edit [player/balance.json](../player/balance.json) directly. Use **Check Balance.cmd** and restart the game to apply changes. [data/balance.json](../data/balance.json) supplies the built-in defaults. A rebuild preserves the installed override. Use **Full roster** to pin all game ratings or **Changes only** to inherit updated defaults in unedited fields. The editor retains underscore-prefixed annotations and backs up the previous file. Press **F2** or choose **Compare forces** in the editor to see four portraits and edit one class across all forces. Each **Base** button restores one field. Mint dots mark changed entries and tabs. In the editor, use **F3** to step through saved and pending differences from the built-in data. Keep **[FICTIONAL]** in code comments and configuration metadata, including new simulations, authored effects and offline approximations. In JSON use the file’s top-level `_notice`. Preserve raw source measurements and credits separately. Keep it out of the HUD, player handbook, unit names, warnings and menus. `python -B tests/content.py` checks these boundaries.

The design uses asymmetric game values. NATO spends more on its tank and gains better view and contact scores. China fields cheaper reconnaissance and communications. Russia has durable heavy formations. Iran has lower-cost rockets, loitering units and light sections. These are design choices for match variety. The inherited names and the visual references do not establish hardware performance or an exact model match.

| Order | Key | Members | Producer | Play role |
| ---: | --- | ---: | --- | --- |
| 0 | section | 5 | Barracks | Hold ground and occupy buildings |
| 1 | support | 3 | Barracks | Loaded support section |
| 2 | tank | 1 | Motor pool | Durable mobile ground presence |
| 3 | artillery | 1 | Motor pool | Area pressure |
| 4 | recon | 1 | Flight deck | Extended view and contact progress |
| 5 | loiter | 1 | Flight deck | Single-use flying unit |
| 6 | fpv | 1 | Flight deck | Fast single-use flying unit |
| 7 | wing | 1 | Flight deck | Banking passes |
| 8 | helicopter | 1 | Flight deck | Hover and close support |
| 9 | signals | 1 | Motor pool | Local command link |
| 10 | scouts | 3 | Barracks | Wider territorial presence |
| 11 | engineers | 4 | Barracks | Accelerate nearby construction and fortification |
| 12 | medics | 3 | Barracks | Restore health up to the surviving headcount |
| 13 | patrol | 1 | Motor pool | Fast ground presence |
| 14 | rockets | 1 | Motor pool | Wheeled area pressure |
| 15 | recovery | 1 | Motor pool | Restore nearby ground vehicles |

|ID|NATO|China|Russia|Iran|
|---:|---|---|---|---|
|0|Rifle section|Rifle section|Rifle section|Rifle section|
|1|Anti-armor section|Anti-armor section|Anti-armor section|Anti-armor section|
|2|M1A2 SEP|Type 99A|T-90A|Karrar|
|3|M109A7 Paladin|PLZ-05|2S19 Msta|Raad-2|
|4|Recon UAV|Recon UAV|Recon UAV|Recon UAV|
|5|Switchblade 600|CH-901|Lancet-3|Meraj-521|
|6|FPV flight|FPV flight|FPV flight|FPV flight|
|7|F-16 Falcon|J-10|Flanker|F-4 Phantom|
|8|AH-64 Apache|Z-10|Mi-24 Hind|AH-1 Cobra|
|9|Signal carrier|Signal carrier|R-330Zh Zhitel|Signal carrier|
|10|Cavalry scouts|Recon section|Recon patrol|Light scouts|
|11|Field engineers|Bridge crew|Sappers|Field pioneers|
|12|Aid team|Medical section|Aid section|Relief team|
|13|M-ATV|CSK-181 Mengshi|GAZ Tigr|Toofan|
|14|Rocket battery|Rocket company|Rocket artillery|Rocket group|
|15|Recovery team|Field workshop|Recovery truck|Supply convoy|

The balance editor provides 910 numeric fields in 80 entries. Match settings include the area rate, expansion rules, field support, upgrade prices, bonuses and spaceport project timing. F4 shows the resolved cost, time, HP, view, three armor scores, penetration, damage, movement, reach, cooldown and contact gain. Damage can remove individual members. In the field, hover over a new amber contact for its progress. A confirmed contact becomes visible to all teammates. Selected vehicles report their last damage result and health change.

### Structures and territory

**[FICTIONAL]** The table gives the shipped defaults. Costs, completion times, health and view are shared across factions and editable under `sites`. Sizes are full world-space footprints.

| ID | Structure | Cr | Seconds | HP | Width × depth | Role |
| ---: | --- | ---: | ---: | ---: | --- | --- |
| 0 | Command house | — | — | 410 | 14.4 × 12.6 | Starting anchor and defeat condition |
| 1 | Barracks | 92 | 7 | 192 | 11.4 × 9 | Orders 0, 1, 10, 11, 12 |
| 2 | Motor pool | 145 | 10 | 235 | 12.6 × 10.8 | Orders 2, 3, 9, 13, 14, 15 |
| 3 | Flight deck | 165 | 12 | 218 | 15 × 12 | Orders 4–8 |
| 4 | Sector bunker | 65 | 5 | 144 | 7.8 × 6.3 | Ground claim and shelter |
| 5 | Field trench | 32 | 3 | 85 | 9.9 × 3.9 | Excavation and shelter |
| 6 | Mine cluster | 22 | 1 | 12 | 2.1 × 2.1 | Single-use game hazard |
| 7 | Wire belt | 18 | 2 | 28 | 7.8 × 1.8 | Soft obstacle |
| 8 | Tank trap | 29 | 3 | 50 | 4.5 × 3.3 | Hard obstacle |

**Front and income.** Command houses establish a front. Ground units and finished bunkers extend it. Aircraft have no claim. Overlapping friendly cells count once. The 96 × 96 ledger refreshes every 12 simulation ticks and on elimination. Stronger presence wins each cell. Narrow ties are contested. Only cells connected to a surviving command house pay. The green contour and north-up chart share that ledger. Total connected team hectares × 1.6 credits per second, divided among surviving teammates, is the default income. The wallet updates every tick. A retreat can reduce it. Sectors confer observation, links and staging access. The central objective still controls the orbital project.

**Garrisons.** Select a single foot section. Right-click an intact visible civilian house, friendly command house, barracks, motor pool, flight deck, bunker or completed trench. Alternatively press G and click the desired position. Only one section can reserve a position. The section walks to a clear entrance. Select its marker or the building’s garrison button. Fortify with U. It costs 35 credits by default and takes six occupied seconds, or three for engineers. Leaving with G pauses incomplete work. Finished improvements stay with the building. A breach or demolition removes the room and evacuates survivors.

**[FICTIONAL] Crossing a threshold.** Near the camera, members of a section form a line and climb the steps or pass through a shuttered bay. The door closes behind the last person. The section accepts orders throughout the animation. Turning around early brings the same people back outside. If the front is blocked, the section can use another clear approach and skip the animation. Lost visibility, distant views and emergency evacuation also skip the walk. Review the [12-second study](../captures/field-review/Entry-study.mp4) or select Entry in F4.

**Construction and destruction.** Temporary platforms, ladders, supply pallets and working crews accompany construction. Fieldworks use a small crew. Nearby engineers accelerate building work. The menu, production queue and identity panel use portraits rendered from the current game meshes. Visible damage adds surface scars, changed silhouettes, smoke, fragments, collapsing sections and persistent wrecks. Terrain changes affect movement and near-field lighting. A lost piece of cover loses its gameplay benefit. An impact out of sight changes gameplay immediately. Discovery reveals settled damage without replaying the event. A ground wreck settles onto its wheel or track contacts again when the ground underneath changes. Each vehicle carries four local marks. The first two persist while the most recent two change. Recovery reduces burn shading and preserves small scuffs. Up to 34 wrecks can remain in the scene.

**[FICTIONAL] Working hands.** Near a visible, occupied job, one or two members carry the same cloth meshes that will appear on the structure. Each lowers a bag into its place, releases it and walks away. A lone member carries one. Other pieces settle as the job advances. The workers share the section’s progress and disappear when it leaves or drops out of sight. They add no units, upkeep or territory. The [close-up study](Art%20review.html#bags) shows a motor pool.

**[FICTIONAL] Vehicle surfaces.** A shared wear texture uses the roughness and flaking paint of two [credited Poly Haven materials](../reference/column/SOURCES.txt). Cracks, chipped edges and soot follow the body as it moves. On a wreck the shell buckles and tyres flatten where they touch the ground. Roof cargo, folded canvas and side trim tumble free. Each loose piece comes from that particular vehicle. Its pose follows the ground if a later cut reaches it. Loose canvas folds as it lands. The sixteen wheeled models lose their windows, exposing broken edges, worn seats and charred springs. The rims show through the ruined tyres. Wrecks newly revealed in an explored area are already settled. Use the [vehicle comparison](Art%20review.html#wear) to inspect five poses beside photographs, then check actual lighting and smoke in the player.

**[FICTIONAL] Parked cars.** A saloon, a long-roof wagon and a high van occupy the roadside plots. Both ends of each vehicle have their own lamps and glazing. The body rests across four tire samples. A hit buckles the shell, releases window fragments and lets the weight settle onto the reshaped ground. Later changes to that surface reposition the remains. An event revealed after the fact starts at rest. See [Street vehicles](PARKED.md).

**[FICTIONAL] Moving on foot.** In F4 select a foot unit and press **M** to go from Auto to Walk, Run and Rest. With the camera behind the group, watch the lower edge of each pack as a foot lands. In front, look for the shoulders to move around the two hand contacts as the pace changes. Space freezes the pose. You can choose the next speed while paused. The same motion runs in play. The speed selector is confined to the viewer. See the [4K frame](atlas/stride.webp), [local player footage](../captures/release55-stride/stride.mp4) and [motion references](REFERENCES.md).

**[FICTIONAL] Cab drivers.** In F4 choose a fresh Recovery vehicle. W frames the windscreen. Press C to follow the driver, then R for a second angle. R again puts the camera beside the driver. Drag within the cab or roll the wheel to zoom in on the moving gauges. R returns to the front. C restores your window framing and W returns to the whole vehicle. Under Rain you can watch the blade pass across the face. For a look at the steering and gauges from the passenger seat, [play the last four seconds](../captures/field-review/Drivers-study.mp4#t=16). [Compare the study and references](Art%20review.html#driving).

All 16 wheeled orders use seated crew at close range. Each uses an existing wardrobe and one of twenty original faces. The steering wheel follows the front wheels. The wrists stay on the rim while the arms bend, shoulders move, eyes blink and the head turns into the curve. The four gauge faces and their motion are decorative. Glazing, posture and damage never grant extra vision or change any crew statistic. No identifying face or gesture was copied from a reference.

**[FICTIONAL] Driving lights.** In F4 choose Recovery, then L for the front lamps and R for the rear. Watch the stop lights brighten before the truck halts and the clear lamps come on as it backs up. Freeze with Space, then use the wheel to move from a pair to one lens. D damages the end under the lens. A second mark on that end selects the opposite corner. L returns to the vehicle. W switches to the windscreen. The Lights view turns on the headlights even in sun and restores the previous lighting on exit. In a match they come on in rain and near dusk. Braking, glass damage, projected pools and turn signals are visual. They do not change contacts or sight.

The [night road study](../captures/field-review/Headlights-study.mp4) compares bright glass, wet reflections, braking and a broken front corner. Use [Driving lights](Art%20review.html#lamplight) to compare those frames with the [nine reference photographs](../reference/lamplight/SOURCES.txt) and two rain clips. The software studio uses a separate reflection camera and its own lighting. The game uses projected lights and, when enabled, screen reflections and volumetric fog.

**[FICTIONAL] Rain on glass.** Choose Rain in deployment, open F4 and choose Recovery. W follows the front glass, R moves to the other pane, Space freezes the drops and W returns to the previous framing. The glass follows the cab as it rolls. A high level of wear parks the wipers. The two plain cabs still collect water. On structures, check the same opening with and without a person inside, then step through window damage. A missing patch loses its film. The [16-second study](../captures/field-review/Showers-study.mp4) uses the game shaders and imported mesh under a software studio light. The final shot places the room glass over a soft interior. [Rain on glass](Art%20review.html#weathering) pairs the take with nine stills and three short clips.

**[FICTIONAL] Fallen trees.** A strike inside a stand can now split a tree. Watch the trunk swing away from the rooted stump, smaller branches fold, chips and leaves fall, and dust spread under the crown. Later ground changes can leave the wood bridging the hole or settle it again. Disturbed hedges and stones move independently. These pieces stay on the map as scenery until a new building occupies the space. See the [woodland study](Art%20review.html#woodland).

**[FICTIONAL] Faces in motion.** Each squad member gets one of twenty face designs. Moving eyes and lids, an uneven brow lift, the lower lip and the breath cycle stay with the head as the body moves. The map reader looks down and then ahead. Running warms the cheeks and leaves small highlights along the temple. Rest lets them fade. The [portrait comparison](Art%20review.html#faces) shows four close views of the game rig.

**[FICTIONAL] Building crews.** When a Barracks, Motor pool or Flight deck goes up, follow the worker on the ladder. The two workers on the ground move boards between trestles. The third steps onto the platform and guides a bundle onto its supports. The clamps open and the worker climbs back down. Construction progress drives the sequence, so a faster build finishes the work sooner. The crews belong to the animation and have no upkeep, sight or effect on the front line. The [upper deck study](../captures/field-review/Lift-study.mp4) shows the handoff at 8.6 s.

**[FICTIONAL] Occupied windows.** Zoom in after a section arrives. On 17 street buildings and four facilities a member of that same group walks behind a real window frame. You can see a binder shelf, curled notices and a desk or loft beyond them. A practical lamp takes over as the day fades. Cracks and missing panes keep their place. The two people carrying fortification supplies stay outside the room until they finish. If nobody else is available the window stays quiet. This adds no people, vision, protection or income. See the [room film](../captures/field-review/Room-study.mp4) and the [six reference photographs](Art%20review.html#inhabited).

**[FICTIONAL] Folded bodywork.** The 24 moving ground vehicles use a closer mesh once they show wear. Each crease displaces the underlying surface. A raised edge, flakes of paint and a strip of primer break up the reflection. The marks stay anchored to the painted panels as the body rolls. The 16 wheeled designs have 132 separate panes between them. Individual windows can fracture before the cab opens. On a wreck the upper panels distort around the marks while the long lower rails keep their shape. The [four photo references](../reference/panels/SOURCES.txt) and [moving comparison](Art%20review.html#panelwork) show what to look for. All these changes affect appearance only.

**[FICTIONAL] Dust and smoke.** On High and Cinematic, a falling wall sheds a thin veil as it goes. Low clouds form under individual pieces as they reach the pile. The last fall pushes more dust across the first heap. A ground cut throws up separate curls at different heights along the lip. A damaged vehicle leaves a darker trail. Flames close to the wreck die down before the smoke disperses. These effects follow the scene clock and have no effect on unit decisions. Fast uses the simpler particles. In the [building study](Art%20review.html#breach), pause at 2.6 s or 5.3 s and use **Show dust** to compare the same instant.

**[FICTIONAL] Wall finishes.** A building can lose part of its facing before a whole wall comes down. Broken brick reveals a second course. Plaster exposes brickwork, poured walls expose aggregate, metal tears away from its supports and timber splinters along the grain. Look for separate cracks, moving chips, dust and shadows inside the opening. Pieces can land on a low ledge or settle at the slope beyond a crater. A revealed building retains its losses. Repairs to facilities restore sections of the surface. Only the separate structural and cover rules change occupancy and movement.

In F4 choose Structures, select one of the first four facilities and press **K** for Wall finish. **N** visits the seventeen street designs in turn. **C** switches framing, **Space** freezes motion, **R** restarts and **K** restores the selected facility. View the [five finishes](../captures/field-review/Walls-study.mp4) or [compare them with the photographs](Art%20review.html#facades). The [source ledger](../reference/hamlet/SOURCES.txt) distinguishes the CC0 material scans from the review pictures.

**[FICTIONAL] Window damage.** The 17 civilian designs and four major facilities divide 568 frames into 2,074 panes. The cracks stop at the crossbars. A surviving pane catches the sky and nearby trees. Missing glass exposes the room. A nearby disturbance can break windows on one side of a house without displacing the occupants. Later structural damage keeps those missing pieces gone. Small chips turn in the air and settle briefly on the ground, sills or cargo. The close view pairs a sharp break with the quieter sound of the landing. These changes are cosmetic. In the [window comparison](Art%20review.html#glass), follow one chip down to the crate at about 6 seconds. The [photo notes](../reference/structures/SOURCES.txt) credit the original photographers.

**[FICTIONAL] Street cover.** A small gap can open in a wall or hedge while the undamaged ends still give cover. The empty walk between garden gates gives none. Each leaf can fall separately, down to its two posts, two rails and thirteen boards. Stone breaks into staggered courses. Cut shrubs fall with their branches. The last 112 large pieces can remain and settle again as the terrain changes. A new foundation clears its own footprint. The gap stays open when older debris leaves the scene. The [cover study](Art%20review.html#cover) follows all three breaks.

**[FICTIONAL] Through a broken wall.** Open a building once to reveal living rooms, shops, workplaces or sleeping quarters. The 17 civilian models and four larger facilities have [108 fitted spaces](INTERIORS.md). Another loss takes the contents with the remaining structure. [Compare each street model](atlas/rooms.html) and try the Light tab to inspect the spatial filter on a quiet wall. The room design has no effect on the occupation or income rules.

**[FICTIONAL] Bodywork and road surfaces.** In Sandbox, a click on a vehicle’s main body leaves a mark at that position on the original mesh. The first two marks stay while later scuffs alternate between two more positions. When a unit is lost, large plates tip away, cloth gathers in folds and the road breaks into thin flakes. Nearby pieces disturb the dust as they settle. See [the frame comparisons and limits](SCATTER.md).

**[FICTIONAL] How the damage persists.** A lost wall exposes the rooms behind it in all seventeen civilian designs and four large facilities. Look along the broken roof for split joists and hanging strips. Furnished rooms can keep shelves and damaged cupboards. The uneven cut follows the wall into the building and leaves the passage clear. Only that surviving section falls in the next stage. The [storm-damage reference](../reference/aftermath/toledo-bend.jpg) helped shape the loose timbers and cabinet detail. A pile of broken roofing, bricks and beams follows the ground under it. Walkers sample the pile height and a new foundation clears the plot. The small pieces have baked motion and resting poses. They do not become separate obstacles. Moving shadows use approximate shapes on the same clock. The [building damage comparison](Art%20review.html#breach) includes the current studio sequence and earlier field captures.

### The field and the lens

**[FICTIONAL] Broken ground.** [Ground studies](EARTH.md) and the [before and after views](atlas/earth.html) compare the street spray and a cut in a field. Heavy sheets peel from the shoulder first. Fine grains leave a trail and a separate puff follows the landing. Curve the camera under a supported edge in **F4 → T → C** to see the dangling roots. Another cut can break away the undercut. A close-up of the earlier surface remains in the original art review.

**[FICTIONAL] Torn turf.** In Single or Overlap choose Soil to follow a clump at the edge of the cut. On soft ground the grass bends over a ball of dirt. Broken stalks, smaller crumbs and roots turn with it when it lands. Feet and wheels can shift it again. High and Cinematic show extra relief between grains when the camera approaches the bank. A scanned surface wraps down the steep faces and small stones catch light on flatter shelves. The [close film](../captures/field-review/Bank-study.mp4) and [six references](Art%20review.html#bank) show what to look for.

**[FICTIONAL] Wheel marks.** On High and Cinematic, nearby wheels and tracks press shallow grooves and push soil up along the edges. Each side follows the actual rear axle through a turn. Wet fields, gravel and snow take different impressions. Warm pavement keeps a short-lived surface mark. The nearest grass bends one blade at a time. A later cut or a building footprint clears the ground it covers. Feet and suspension follow the grooves. These shallow marks do not affect territory, travel speed, health or income. Fast uses temporary marks. The oldest local patches are recycled as the field fills.

**[FICTIONAL] Footprints.** On High and Cinematic, a nearby walker leaves a separate impression at each heel strike. Weight shows at the toe and heel, with a shallower arch between them. Wet soil and snow show the most relief. On bare pavement the sound changes but the ground stays firm. The same pressure pages hold vehicle marks. A shoe can break a raised edge without filling a deeper wheel rut. A passing foot or tire can also dislodge loose soil along a crater. Once it settles, a later cut can move it again. The [walking study](Art%20review.html#footsteps) shows a walk in wet soil and a jog in snow. The live player adds small sprays at the heels.

**[FICTIONAL] Rainwater.** In rain on High and Cinematic, recent depressions can fill with water. Low outlets drain them. A later cut can join a pair of pools, lower the level or remove the water. Banks break the reflection. Walking through leaves rings on the water and a dark wet line on each leg that fades as it dries. Shallow steps sound different from deep ones. Wheels and tracks lift spray where the moving contact actually meets water. A raised wheel can clear a pool. The water is visual and audible. Movement and control still use the ground beneath it. F5 controls local reflections. [Compare the crossing with the reference footage](Art%20review.html#pools).

**[FICTIONAL] Dirt and spray.** Each side collects its own layer of material as the vehicle moves. The finish builds up around the wheels, follows the turning tread and rubs away on firm ground. Dry dust, wet clay, snow and road spray have different colors and movement. Compare the [wheel study](Art%20review.html#tracks) with the [washout and material credits](../reference/terrain/SOURCES.txt). Use the live study to check airborne droplets, weather and the changing finish. The offline render covers the ground, motion and contact.

**[FICTIONAL] Ground and surface response.** The CPU selects adaptive terrain patches, each divided into 64 × 64 cells and the vertex shader displaces the surface. There is no hardware tessellation stage. Intact ground uses 25 cm, 6.25 cm and 3.125 cm spacing on Fast, High and Cinematic. Close to a cut, High splits to 3.125 cm and Cinematic to 1.5625 cm. Fast stays at 25 cm. The cuts use sixteen reshaped elevation samples from the [Cinder Lake survey](https://www.usgs.gov/data/cinder-lake-crater-field-uncrewed-aerial-system-derived-digital-elevation-models-2023-and-2024) in eight orientations each. The asymmetric lip breaks through grass and worn road surfaces. Larger clods tilt with the slope and settle again when a later cut moves the ground. The [crater study](Art%20review.html#earth) compares an offline camera pass across a game height grid with the source imagery and earlier live captures. A repeating height map raises individual clods. A second layer of scanned surface detail perturbs the shading at two smaller scales. Actors and the local ray scene sample the new terrain. Overlapping cuts can deepen to 1.85 m and the highest rim is capped at 0.58 m. Reference families, sources and limitations are tracked in [Visual references](REFERENCES.md).

- 800 / 920 / 1040 / 1160 / 1280 metre fields for 2 / 4 / 6 / 8 / 10 players. Render in metres. A section has five real people, not a single enlarged mascot. Five landscape families: village, wooded, urban, dry and cold. Seed controls roads, civilian clusters, field boundaries and distribution of sectors. Place props in relation to people: signs face a road, access doors open onto paths, growth collects along a ditch. Do not evenly sprinkle a set of primitives.
- Perspective camera with variable stand-off, bearing and elevation. Tactical framing is stable and immediate. The inspection camera is a stabilized long lens with damped follow and near-ground clearance. No forced wobble, fish-eye, random zoom, fake timecode burned onto the field or heavy color filter. Allow a completely clean picture.
- Vary scale from field to leaf. Blend aerial land use and survey-based ground materials through actual ruts, elevation and drainage; break straight borders with erosion and vegetation. Dense grass in the near field, not stippled green noise at distance. Real surface roughness and normals. Distant atmosphere, neutral midtones, soft toe and protected sky highlights. Feet and tires need contact shadows even under overcast. Sun and sky agree; vary light through dawn, day, dusk, night and weather. [FICTIONAL] By default, a full day takes 48 minutes of match time. Deployment also offers 24 minutes, 96 minutes or Fixed. Fixed holds the chosen sun angle while rain, clouds and animations continue. F7 switches automatic night vision on or off. Only the intensified view adds grain.
- Work from credited, real photographs of clothed adult soldiers, tracked vehicles, airplanes and drones. Use proportion, finish and wear evidence; no generated picture as a stand-in for a real camera reference. Keep source images separate from licensed production textures. Never carry over the previous models, precomputed pose curves, renderer or generated art. Original third-party raw source is admissible with attribution and independently rebuilt rendering, rigs and motion.
- Motion is a **performance**, not periodic sine rotations on a rigid mannequin. Use deforming human skeletons and human movement recordings; retarget, trim sliding, bind pace to ground distance, transition into a turn, support the bodies and settle to independent rest. Loaded movement has a distinct weight and cadence. At the same camera speed watch different people doing different things. Vehicles move on wheels and belts, not sideways on ice. Suspension, steering and inertial lean respond to changes of velocity and terrain. Fixed wings fly ongoing arcs; rotorcraft settle into a hover. The airframe, carriage and moving parts must read as separate masses. Pausing freezes the pose.

### Controls and displays

**Territory income.** Press **I** or click the credit balance during a match. The report shows how the team splits the income from connected land. Switch between **Income** and **Land**, then point at the graph for earlier rates or hectares. Receipts count actual deposits for the last minute of game time. Opening money, spending and refunds are excluded. Amber cells on the chart show friendly ground cut off from headquarters while the report is open. **Locate on chart** centers the camera on an unpaid cell. Reconnect the pocket and check that its area returns to the total. Press **I**, **Escape** or **×** to close.
**Field studies.** Press F4 at deployment. Tab cycles through Units, Structures and Terrain. T opens Terrain directly. The 73 production portraits use the game models. Sixteen relief thumbnails show the terrain shapes. Choose a picture or use Left and Right. Keys 1–4 select a force. Drag to orbit and use the wheel to zoom. Space freezes the action or resumes it at full speed. F3 hides the panel. F4 or Escape returns to deployment. The previews have no effect on construction, money, terrain or territory.

| Subject | Controls and behavior |
| --- | --- |
| Units | On foot, choose Portrait with C or Pack with G. R or Next follows another person. Repeat the active lens key to see the group. Press M to cycle Auto, Walk, Run and Rest. A scout pauses to open a map and then starts walking. Air displays use a flypast pace. D cycles vehicle wear. After the first mark, C follows a ground vehicle’s newest fold. R cycles the existing marks. C again restores the lens. At a ground wreck, R replays the breakup. C zooms in on a wheeled cab and returns to the previous angle. D restores a fresh vehicle. Aircraft reset after their third wear stage. |
| Structures | Choose Build, Ready, Fortify, Damage or Entry. On Barracks, Motor pool and Flight deck press L or choose Lift to follow the third worker. C toggles the whole site. On the four glazed facilities, Room or U follows someone inside. Windows or V shows a close view before the wall breaks. C pulls back. D starts Damage. R restarts the selected stage. C toggles detail during entry, construction, fortification or damage to the four largest structures. R keeps your framing. The starting command house has no Build stage. Only occupiable structures have Fortify and Entry. On Entry, watch the group leave at 6 s. |
| Terrain | Pick one of sixteen shapes and a 2, 4 or 6 m radius. D advances from Intact to Single, Overlap and Patrol. In Patrol it advances wear, then resets. R replays the selected scene. C cycles Orbit, Rim and Plan. Single and Overlap add Soil for a close view of grass and roots, or the exposed bank on bare ground. The readout samples the current center cut and surviving rim. Overlap shows how the ground and loose pieces resettle. |
| Terrain → Cover | Choose Cover to see an intact boundary and the break. D switches between a stone wall, hedge and garden gate. R replays. Pause before changing the type to go straight to the settled view. C changes the angle. |
| Terrain → Tracks | D alternates wheels and tracks. R replays the turn with clean ground. C cycles Orbit, Rim and Plan. Pause before switching vehicles to see the completed marks. The readout shows both paths and their width. |
| Terrain → Boots | D alternates walking and jogging. C cycles Orbit, Rim and Plan. R repeats the pass. Watch the counter as each sole touches down. Press Space before switching pace to inspect the completed trail. |
| Wheeled units → Driver | W then C follows the driver in a fresh cab. R cycles the front, a second exterior angle and the passenger seat. C goes back to the glass. |
| Wheeled units → Lights | L follows the lamps or restores the exterior. R changes ends and D damages the selected end. Zoom for a single lens. |
| Wheeled units → Tyres | Y follows one tyre. R selects the next wheel. D adds wear. After release, R starts the replay and D replaces the vehicle. Space holds the view in motion. |
| Wheeled units → Glass | W follows the glass or restores the exterior. R changes sides in this view. D adds wear. Choose Rain in deployment for the moving water. |
| Terrain → Trees | D cycles through lime, fir, oak, alder, spruce, hedge and stone. R replays the movement. C switches between Orbit, Break, Plan and Crown. For rocks and hedges try Near and Follow. |
| Terrain → Pools | Available in any weather. D cycles through Filling, Overlap, Wading, Wheels and Tracks. The readout measures depth at the center. Try C for a low view. Press Space before selecting a case to inspect the settled result. Resume and press R to see it in motion. |
| Close detail | Use half speed to review the board transfer between the rack, worker and bench or the arrival of new bags. Pause to inspect a pose. The Studies page of F1 lists the controls. |

**[FICTIONAL] Camera lens.** [Compare the three settings](atlas/optics.html) and [inspect the measurements](OPTICS.md). F5 stores the choice. O cycles it in a match or F4 study. Clear removes focus and shutter blur. Field keeps streets legible and shortens the exposure on moving hands. Cinema softens the background and leaves longer streaks. Still disables drift and motion blur while keeping the depth of field setting. A frozen pose retains focus. Fast always uses Clear.

**[FICTIONAL] Sandbox.** Choose Sandbox or F8 at deployment. The starting team keeps a command house, a production building and two formations. All placed formations belong to the player. Scenery offers 17 civilian shells, three parked cars and three kinds of breakable cover with their own pictures. Change the catalog without changing the map. Pick a card, use R to turn the translucent preview and Shift to repeat. Aircraft are projected near the ground. Select infantry, press G and click a vacant house. Use U to fortify for free in Sandbox. G again leaves. Watch build starts the normal construction animation. V returns to selection, right-click moves, Space follows. F enables repeated test shots. Light, Heavy and Ruin use authored effects in `code/sim/sandbox.gd`. Select a vehicle for a brief visible streak. Ctrl-click forces a ground impact through the object under the cursor. F8 folds the tools. The sun controls move in one-hour steps and can hold light without stopping the simulation. In Fire mode, Shift-click holds the first impact and Ctrl+Shift-click holds a ground impact. Use K to freeze or play, period to advance one game tick and J / L to change rate. The camera still moves. The clock shows game time and the number of ticks since the last shot. See [Sandbox](SANDBOX.md). P lets you reset or leave. There is no opponent, automated engagement, income or command-house defeat. The next match receives a new field.

Left click / box, Shift-add and double-click a class. Right click moves, engages, enters a building or sets a rally. G enters or exits a garrison. A for advance, F for a location order, X for stop. Ctrl+1–9 / 1–9 stores and recalls groups. Scroll to zoom, arrows or middle drag to pan, Q/E for bearing, Page Up/Down for tilt; Ctrl+middle drag to orbit. Space frames/follows, H returns to the command house. North-up clickable field chart. R rotates construction, Shift repeats, T/B for trench and bunker, L for orbital operations. Escape backs out before pausing. P pauses. F1 manual, F2 audio choice, F3 clean camera, F5 settings, F6 VSync, F7 automatic night vision, F11 fullscreen. Speeds 0.5×, 0.8×, 1×, 2× and 4×. Camera input is independent of game rate.

Keep the center clear. Use a restrained console, precise labels, a topographic chart and feedback near the cursor, not floating health bars. Sound conveys distance, surface and scale. In F5, High and Cinematic default to native TAA. Try FSR 2 for a sharper temporal image or MSAA for instantaneous samples. Fast uses FXAA. [Anti-aliasing](SAMPLING.md) explains the settings and the motion test. On compatible GPUs, tune local ray-traced bounce and sun shadows separately. Reflections and mist have their own switches. Fast suspends all four effects without forgetting the choices.

### Production and review

Open [Art review](Art%20review.html) to compare the models, sites, terrain and effects with the [source library](Reference%20viewer.html). Use comma and period for single frames in the game clips and click a still to zoom. The [review clips](../captures/field-review/README.md) separate studio animation from prior in-engine views. The [handoff](HANDOFF.md) lists the reproduction steps and pending live checks.

Native Windows desktop, Godot Forward+ with local Blender authoring and offline asset import. No dependency on VoxelGame or its executable. Prefer direct native rendering on the development RTX 5090; compare frame times at the same resolution, camera and unit count. Keep clocks separate for simulation, display and cinematography. Spend texture, geometry and animation budgets on what the camera can see, not hidden troops. No model downloads at launch.

Review the actual start screen, a full match, a formation changing direction, a passing column, overflight, field boundary, streets at ground level, hour and weather changes, production, paused/resumed poses and victory/defeat. Include a HUD-free shot at eye level and a command-height shot with real input. Compare angular silhouettes and skin, fabric, painted metal, foliage, tire and glass response with real photographic references. Compare step contacts through a full turn, not a single good frame. A polished interface, a high average frame rate, a working game and a convincing photograph are four independent gates. Do not declare the last one passed because the first three passed.
