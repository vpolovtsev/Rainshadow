# Work crews

**[FICTIONAL]** The carpentry, clothing, tool movement, timing, sound and load paths are authored for Rainshadow. They have no effect on the cost or completion time of a building.

## See the work up close

Open **F4 → Structures** and select the motor pool. **J** opens the workbench. **B** follows the carrier over a full trip to the bench and back. Both views are available for the barracks, motor pool, flight deck and sector bunker. The viewer holds the building at 42.6% and lets the crew repeat its normal work.

Use **Space** to hold the pose, **Half speed** to study a turn, **C** to see the entire site, **R** to replay, and **F3** to hide the panel. The mouse still orbits a paused view. **Build** runs the construction sequence. **L** follows the ladder and hoist on the three larger sites. In Sandbox, choose **Structures → Watch build** to see a site in the field.

## Gloves, sleeves and transfer

In **J** or **B**, press **H** for the hands. Press it again to widen the view. The wheel adjusts distance, including down to 0.752 m. Drag up under the carried board, or over the shoulder at the bench. **Space** holds a pose for inspection. **O** cycles lenses. Clear is useful for seams. **F3** hides the panel. The camera follows the right hand after release, keeps the chosen orbit on replay and rises if the trestle would obstruct the view.

[Watch the crew reel](atlas/workwear/crew.mp4) or use **Watch the crew** in the gallery. The 24.6-second silent clip shows the workbench, transfer and hoist in order. All 738 frames come from the release 66 Windows player at 1920 × 1080.

[Compare four 4K scenes and eight close angles](atlas/workwear.html). Drag the divider or hold **B** in the gallery to see release 65. Select **Hands** or **Reverse** to inspect release 66 from another angle. **Z** shows the original pixels. The two walking poses use the same elapsed time. The new stride and board height change the subject's position in frame.

| [When the tool seats](atlas/workwear/settled.webp) | [Thumb and fingers](atlas/workwear/under.webp) | [Below the board](atlas/workwear/shelf.webp) |
| --- | --- | --- |
| ![Tool at the workbench](atlas/workwear/settled.webp) | ![Working glove](atlas/workwear/under.webp) | ![Timber over the fingers](atlas/workwear/shelf.webp) |

**[FICTIONAL]** The vest uses separate raised rows around the bindings and pockets. The stitch pitch follows the length of the seam. Garments keep a projection in the unposed mesh. The gloves use a second pattern on the extended hand with a separate surface for each side. The [spatial shader](https://docs.godotengine.org/en/4.8/tutorials/shaders/shader_reference/spatial_shader.html) reads the two extra UV sets through `CUSTOM0`. The visible triangle carries the height gradients through each bend. All eight costume meshes have the same channel layout.

Each of the four builder meshes has two [blend shapes](https://docs.godotengine.org/en/4.8/classes/class_meshinstance3d.html). **BenchGrip** affects 545 vertices on the right glove around the handle. **TimberGrip** closes both gloves. The carrier slides the fingers between the board and its supports, lifts and walks, sets down the load and reverses the motion. Rolling the lower arm preserves the cuff. The base scan retains the broad stains. A radial surface adds finer fibres, knots, short splits and relief within eight metres. This detail stays on the same board throughout the transfer.

### Visual studies for release 66

The [thirteen credited photographs](../reference/workwear/SOURCES.txt) include [cotton in close view](https://commons.wikimedia.org/wiki/File:Macro_image_of_Cotton_Fabric.jpg), [a leather edge](https://commons.wikimedia.org/wiki/File:Sewed_leather.jpg), [worn gloves](https://commons.wikimedia.org/wiki/File:Very-worn-leather-gloves-P1000066.jpg), [pressed pine](https://commons.wikimedia.org/wiki/File:Pressed_pine_wood_grain_and_texture_close_up.jpg) and [knots](https://commons.wikimedia.org/wiki/File:Knotty_Pine_Texture.jpg). Compare the flattened thread crossings, the bright side of the turned seam and the change of direction around knots. These photographs are visual studies. The new height, colour variation and roughness channels are generated in the project. The base plank scan is credited [here](../reference/hamlet/SOURCES.txt).

### Sampling the actual imported shapes

The test uses the imported pose weights, skin matrices and the same animation clock as the field. Over 4,008 steps at 60 Hz across eight sites it samples the following contacts. The gap column gives the largest distance to the nearest glove point in any sampled pose.

| Contact | Hand poses | Largest gap | Deepest overlap |
| --- | ---: | ---: | ---: |
| Carrying the board | 576 | 1.24 mm | 1.72 mm |
| Steadying the work | 296 | 0.69 mm | 2.14 mm |
| Holding the tool | 576 | 0.78 mm | 2.71 mm |

Checking the whole hand can miss a floating thumb. A second measurement splits the glove into four fingers and a thumb. The worst individual gaps were 2.36 mm on the board and 5.13 mm on the handle. The board test checks the underside for each finger and the top for each thumb. The transition test also samples 5,312 hand poses at pickup, release and the turns. The deepest overlap with timber was 1.73 mm, with no sampled overlap on the station boxes. The boxes approximate the worktops, stacked plank and supports. They omit small fittings and the space between samples.

## Earlier motion study

[Open the local comparison](atlas/joinery.html). Scrub past a handoff, move one frame with comma and period, or use **K** to play. Hold **B** in the comparison to see the earlier build. A sample button plays the individual effects separately from the silent video. The 4K frames below record release 64.

| [Viewer controls](atlas/joinery/bench-controls.webp) | [Contact](atlas/joinery/seat.webp) | [Return stroke](atlas/joinery/stroke.webp) |
| --- | --- | --- |
| ![Workbench controls](atlas/joinery/bench-controls.webp) | ![Nail seated in the plank](atlas/joinery/seat.webp) | ![Raised hammer](atlas/joinery/stroke.webp) |
| [At the rack](atlas/joinery/pickup.webp) | [Carrying](atlas/joinery/walk.webp) | [At the bench](atlas/joinery/place.webp) |
| ![Hands meet the board](atlas/joinery/pickup.webp) | ![The carrier mid-stride](atlas/joinery/walk.webp) | ![Both workers at the bench](atlas/joinery/place.webp) |

## What changed

The carrier puts both hands on a board before lifting it. The same mesh, end checks and knot pattern remain in place when it changes hands. There are two working surfaces at the destination. The near edge of the bench holds the piece being worked on. The other side stays clear for the arriving timber. Each group of three taps seats one of four nail heads. Their motion shares the crew clock. A change to the hammer path also moves the hand, elbow and gaze.

Four lighter clothing cuts keep the original cast and performance joints. The workwear leaves space for a hard hat and bound vest with shoulder returns, sewn pockets and reflective bands. The deck hand has a separate harness. The ladder keeps the existing rung spacing. Screw feet, nuts and collars share the erection times of their supports. Tie points restrain the mesh while the middle moves with the wind.

Each contact has a 3D position. Nine short takes cover the tap, timber landing and steel cradle. The mixer selects a different recording on consecutive cues, uses six dedicated voices and respects the field pause and volume. Seeking over a whole burst skips the missed sounds.

## Visual and sound sources

| Subject | Study | What to look for |
| --- | --- | --- |
| Movement | [DVIDS construction footage](https://www.dvidshub.net/video/757652/set-hut-hut-9th-engineer-support-battalion-constructs-south-west-asia-hut) around 0:24 and 0:45 | How the free hand steadies timber and the wrist recovers between taps |
| Grip and surface | [Timber work](https://commons.wikimedia.org/wiki/File:Timber_work.jpg) and [workshop](https://commons.wikimedia.org/wiki/File:Skilled_Carpenter_Working_on_Wood_in_a_Workshop_02.jpg) | A shirt sleeve gathering at a bent elbow and loose shavings along the edge |
| Tools | [Hammer](https://commons.wikimedia.org/wiki/File:Framing_hammer.jpg) and [tape on timber](https://commons.wikimedia.org/wiki/File:Woodworking_hand_tools_on_timber_planks_01.jpg) | A worn metal rim against wood and a loose wrist loop |
| Clothing | [Lifting sequence](https://commons.wikimedia.org/wiki/File:HighVisibilityClothing_gobeirne.jpg), [side](https://commons.wikimedia.org/wiki/File:02018_0165_Stra%C3%9Fenarbeiter.jpg), [front](https://commons.wikimedia.org/wiki/File:Chip_seal_operation_members_%2852260675302%29.jpg) and [back](https://commons.wikimedia.org/wiki/File:Construction_workers.JPG) | Movement of the shoulders, changes of fold across a bright stripe, pocket placement and the bands on the back |
| Helmet | [Surface wear](https://commons.wikimedia.org/wiki/File:Construction_helmet.jpg) and [brim from behind](https://commons.wikimedia.org/wiki/File:Worker_at_the_construction_site.jpg) | Shallow fluting, brighter scuffs and the darker band above the neck |

The [photo register](../reference/joinery/SOURCES.txt) records authors, rights, source URLs and checksums. The ten photographs were used for observation. The [footage register](../reference/aftermath/SOURCES.txt), [cast and motion credits](../reference/people/SOURCES.txt), [building materials](../reference/hamlet/SOURCES.txt) and [sound credits](../reference/atmos/SOURCES.txt) cover the other inputs. The sound edit combines TinyWorlds’ wood takes, Brian MacIntosh’s metal recordings and bart’s chain sounds with synthesized decay.

## Reproduce the review

Run the source checks after the normal Godot import. Rebuilding the authoring assets requires the archived character data, sound masters and tools listed in the [handoff](HANDOFF.md).

```powershell
$blender = ".\.work\tools\Blender\blender.exe"
& $blender --background --factory-startup --threads 8 --python-exit-code 1 --python pipeline/people/tailor.py
& $blender --background --factory-startup --threads 8 --python-exit-code 1 --python pipeline/people/tailor.py -- workwear
python -B pipeline/people/yarn.py
python -B pipeline/sawn.py
python -B pipeline/fieldwork.py --joinery
python -B pipeline/raised.py
$env:PYTHONPATH = "$PWD/.work/video19"
python -B pipeline/atmos/mix.py --joinery
& .\runtime\Godot_v4.8-stable_win64_console.exe --headless --path . --import
python -B tests/check.py --only textiles joinery loading sites delivery audio catalogue joiners tailoring --replay source
```

With the release 66 player captures from `joiners-film`, `lenses-2160` and `tailoring-2160`, run `python -B pipeline/hamlet/workwear_atlas.py release66` to recreate the new stills and reel.

The releases 63 and 64 comparison uses the same City field, seed 17091 and three fixed cameras. Both Windows players ran at 1920 × 1080. The three sequences run for 126, 246 and 366 frames at 30 Hz. Each video joins two 1280 × 720 views on one timeline. Separate 1920 × 1080 stills come from the two players. The new cameras also ran at 3840 × 2160. With both capture sets available, run `python -B pipeline/hamlet/joinery_atlas.py --before release63 --after release64` to rebuild the pairs. The capture script requires the secondary display setup in the handoff.

## Limits of the check

The original release 64 test preceded the separate glove poses. Its eight scripted work sites cover four clothing cuts, different body scales, headings and slopes. The test reads weighted glove vertices, the exported hammer and the four nail caps. It samples 4,008 poses at 60 Hz. The largest measured nearest-point gap was 1.80 mm. The deepest sampled overlap was 8.79 mm at the steadying glove. A simplified torso envelope kept a 32.5 mm minimum margin from the working hand and hammer. At the change of ownership the largest checked corner displacement was below 0.04 mm.

The crew uses a repeating 8.35-second performance. Boards are replenished between deliveries. Cloth, fingers and small fasteners can still intersect at extreme viewing angles. These checks cover the sampled poses and a simplified torso shape. The bright clothing and temporary structure are visible in the game at normal distances, with the finest details intended for close review.
