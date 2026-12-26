# Field margins

**[FICTIONAL]** These are game rules, visual approximations and authored landscape types. The [source log](../reference/field/SOURCES.txt) separates material and model credits from visual references. [Field recordings](atlas/fieldwork.html) brings together the five related studies. The [frame comparison](atlas/boundaries.html) and [short film](atlas/boundaries/through.mp4) show the Windows game.

## Using the ground

Select a single foot section and hover over a visible feature. The arrow shows where the section will stand. Right-click when the near side faces away from the threat. Walk round the feature first to choose the opposite side. One section can shelter behind the end of a fence while another passes through the gap. There is no occupancy slot. A nearby section can benefit without the explicit order.

The section gathers into staggered ranks, bends lower behind short cover, lifts the stock to fire, then settles again. A shot can expose the upper body. An obstacle near the squad only helps if it also lies between the squad and the incoming attack. A shot along an open lane or from behind bypasses that obstacle. [Trenches](REVETMENTS.md) have their own entry, exit and fortification orders.

In **F8 → Cover**, switch landscapes to compare the pieces on the same ground. **R** rotates a placement, **Shift** repeats it and **V** returns to selection. Try ordering a tank through two rows. **K** holds the scene and **.** advances one tick. Switch to **F** and click a remaining span to cut it. **Ctrl** aims at the ground. The Sandbox damage tool applies the selected amount to a unit directly. Use a normal match for combat modifiers.

| Landscape | Permanent obstacle | Vegetation | Breakable fence |
| --- | --- | --- | --- |
| Village | Fieldstone | Hawthorn | Pasture rail |
| Forest | Mossy rock | Undergrowth | Split rail |
| City | Concrete road block | Privet | Chain-link |
| Desert | Sandstone | Thorn scrub | Brush screen |
| Tundra | Glacial rock | Low willow | Snow fence |

## [FICTIONAL] Rules and editing

In [balance.json](../data/balance.json), change the following fields under `rules`. The [balance editor](BALANCE.md) exposes them on the Garrisons page. Old player overrides can omit them.

| Class | Incoming damage multiplier | Default reduction | Reach from the footprint |
| --- | --- | --- | --- |
| Rock or concrete | `rock_multiplier` = 0.52 | 48% | 4.43 m |
| Hedge | `hedge_multiplier` = 0.81 | 19% | 2.88 m |
| Fence | `fence_multiplier` = 0.92 | 8% | 2.53 m |

The lowest eligible multiplier wins. Values do not stack. A value of 1 removes the reduction. The HUD shows nearby protection. Combat recomputes the applicable value for each source and target, using the center of a blast for splash. Ordinary walls retain their assigned strengths. Standing garden spans, gates, gaps and large wild shrubs also participate in the direction test.

[Field cover](../code/sim/field_cover.gd) holds the footprint dimensions, reach, cursor picking, approach and segment tests. The damage test uses the section center and a finite ground-plane segment. Rounded outcrops have elliptical cores. A run of panels tests each surviving span separately. The game does not trace each projectile through individual leaves or wire. Proximity and cover do not make a unit invisible. Terrain, camera and actor poses can leave an individual figure exposed or place a carried item through a feature. The low-rail animation check exercises a particular sightline. A tall object can still intersect the displayed line of fire.

## Layout and contact

[Survey](../code/sim/field_layout.gd) samples the generated map after streets, parcels, clearings and spaceport positions are known. It uses its own seeded stream. Farm rows follow plough transitions, woodland stones favor breaks of slope, city barriers follow roads, and exposed windbreaks share a regional direction. The survey leaves space for entrances, roads, objectives, bases and the delivery route. The vegetation pass uses the resulting footprints.

The [movement grids](../code/sim/ground.gd) route around hard obstacles and check each cell crossed by a proposed shortcut. The [swept vehicle footprint](../code/sim/crossing.gd) includes motion around a pivot. It removes just the bays reached by the hull, discounts speed at contact and passes direction, location and speed to the visible response. Blast and construction changes use the same live records. A hidden hit reaches the renderer only on discovery.

[The visual solver](../code/field/fall.gd) releases wood and metal in the assembled pose. Parts rotate, bounce and settle at 60 Hz against points sampled from their meshes. The end of a post can remain embedded. Wire folds in its frame and stems rotate about roots. A second blast can toss loose material. Nearby craters and trench cuts update the affected supports, including bits thrown beyond their original positions. A piece at rest has no gameplay collision. Pieces can overlap each other or a vehicle, and slopes can leave a beam supported at just one end. Nearby ray queries use simpler shapes for moving debris and plants.

## Source art

The game ships ready-to-load resources. No scan library, internet connection, Python or Node is needed to play. The [source manifest](../pipeline/field/inputs.json) records the files used by the authoring tools. The five sets include 75 close variants with lower levels of detail. The sandstone uses a projected scan on closed rock volumes. The wire, rails, braces and posts have independent movement groups. Distant shrub silhouettes are rendered from the assembled plants. The shader uses 18 physical material layers with 2K color and 1K detail, filtered mipmaps, wind, wetness, frost and impact staining.

To regenerate the assets from the repository root, use Python with NumPy, SciPy, OpenCV, Pillow and ModernGL, a desktop OpenGL context, Node and the bundled Godot 4.8 console. The authoring cache is under `.work/cover98`. The fetcher checks the input hashes. The mesh reduction step uses the project's copy of meshoptimizer.

```powershell
$godot = '.\runtime\Godot_v4.8-stable_win64_console.exe'
python -B pipeline/field/fetch.py
python -B pipeline/field/plates.py
& $godot --headless --path . --script res://pipeline/field/plates.gd
python -B pipeline/field/rock.py
python -B pipeline/field/rail.py
python -B pipeline/field/brush.py
& $godot --headless --path . --script res://pipeline/field/pack.gd
& $godot --headless --path . --import
python -B pipeline/inspect_player.py boundary-cards --source --name field-cards
python -B pipeline/field/cards.py captures/field-cards
```

## Checks

```powershell
python -B tests/check.py --replay source --only field_cover field_art posture boundaries-camera boundaries-film
& .\runtime\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/field_cover.gd -- --short-field --long-detours
```

The long route check tests 4,080 approaches across five landscapes with several chassis, rotations and offsets from grid centers. It checks both the destination and hull overlap during motion. The camera checks exercise actual input and simulation. Headless runs provide no rendering evidence. With a new Windows build, run these one at a time on the capture host. Choose fresh names for each replay. The movie tool uses imageio-ffmpeg.

```powershell
python -B pipeline/inspect_player.py boundaries-2160 --name field-2160
python -B pipeline/atmos/boundaries_proofs.py field-2160
python -B pipeline/inspect_player.py boundaries-film --name field-motion
python -B pipeline/atmos/field_reel.py boundaries captures/field-motion
```
