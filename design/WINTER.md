# Roofs in winter

**[FICTIONAL]** The depth, scouring, thaw, colour, movement and powder in this study are art direction. Weather affects presentation. The profile carries no value for cover, collision, occupation, damage or income.

[Compare the 4K views](atlas/winter.html) or [watch the field replay with sound](atlas/winter/fall.mp4). Open the HTML from a local checkout.

## Try it

At deployment pick **Tundra** and **Clear**, open **F8** and look across the front of a lodge. Bring the camera down until the line of the roof is against the sky. Turn the light with **F9** and watch the thin lines on the ice. **Regional** gives Tundra fresh snowfall. **Rain** leaves a thinner, darker shelf. Try **Snow** over a village church or a city block for different roof shapes.

Use **F** and **Heavy** on an intact house. **Shift-click** holds the first edit. Use **period** to step and **K** to resume. Surviving sections still carry snow. Try **Ruin** on the remaining shell. In **F4**, open Structures with **Tab** and compare a construction cycle with the damage cycle on **D**. **Space** holds a pose and **R** restarts.

## Visual references

The [source record](../reference/frost/SOURCES.txt) gives the file pages, credits, licensing notes and checksums. Nine photos and two moving clips are kept for local observation. Only the notes and original artwork go to the repository.

| Files | What to look for | In the scene |
| --- | --- | --- |
| boards, farm | A full winter gable still has a dark underside and thin exposed courses along the eaves. | Uneven returns on the lip, narrow gaps in pitched roofs. |
| bank, curl, roll | Wind rounds a shelf over the edge. The underside turns inward. A thin end can roll clear of the roof. | The survey follows a closed profile around the exposed edges. Shallow ridges and hollows vary with orientation and location. |
| stack, roof | Lee Snook's two views at Mount Rainier show the main mass and the separate, rounded caps on the smaller fixtures. | Secondary surfaces sit above the main plane. The scale here is deliberately smaller than the deep drifts in the park. |
| tips, plaster | Ribs catch sunlight on an uneven taper. The ice gathers in groups below the edge. Dormers break up an otherwise continuous surface. | Unequal strands, a slender neck and long tips. Snow thins near the glass. |
| flurry | Check the fence and dark foliage at 0, 8.34, 16.68, 25.01, 33.35 and 41.69 seconds. Small bursts cross the field at different rates. | Vary the release points and carry powder away from the falling edge. |
| drift | Check the roofs against the sky each second from 0 through 5 seconds. Dark chimneys keep the long bright line legible. | Keep the installed profile continuous across joints and leave the openings visible. |

The [loose snow record](../reference/drift/SOURCES.txt) adds seven photographs and two clips. Look at the hanging edge in *shoulder* and the much thinner line stopped by the rail in *guard*. Compare broken patches in *blocks* and *slabs* with the rounded, uneven pile in *plow*. *Floe* shows how little remains visible on a dark road. In *slush*, grit lies in pockets in a brighter surface.

In the [Mount Rainier footage](https://commons.wikimedia.org/wiki/File:Avalanche_on_Mount_Rainier.webm) the larger pieces in the foreground are visible around 16.68–27.78 seconds. Watch the separate, lighter veil move above the tree line at 33.37–44.46 seconds and billow over the darker foreground at 55.56–61.14 seconds. The scale and pace of a mountain avalanche do not transfer to this building. The useful detail is the contrast between clumps and an expanding cloud. In [Cody Logan’s snowfall](https://commons.wikimedia.org/wiki/File:Snowfall-240fps.webm), compare near and distant flakes at one-second intervals through 5 seconds against dark trees. A few near pieces dominate the image.

## [FICTIONAL] Where the snow goes

The [baker](../pipeline/hamlet/snow.py) reads the same loose-panel survey as the [building pieces](../code/hamlet/pieces.gd). It projects upper faces onto a plan grid, checks glass and raised surfaces, rounds edges and stores every vertex with its parent panel's pivot, animation row, installation stage and side. The rim also has a return underneath so it can be seen from below.

The [runtime](../code/hamlet/winter.gd) loads one mesh per eligible model in a cold field. A warm landscape skips the material and the additional draws. The [shader](../code/hamlet/snowcap.gdshader) uses the same movement texture as the loose panels. Each [local loss](FRACTURE.md) owns a movement texture and an independent clock. A later edit can release another section while the first piece is still falling. A reset clears the clocks. The roof below still supplies the solid shape for ray queries. The thin cover receives and casts raster shadows. The ice is opaque with a view-dependent highlight. It does not trace refraction.

Extra dust starts from a small set of points distributed over that mesh. The turning points sample the rotation and displacement on the actual panel film. The lower bursts use that film's landing frame and the height of the current ground. Warm dust and snow have separate colour ranges. Their animation uses the existing effect clock, including hold, frame step and replay.

### Crust and the underlying pile

At the start of the fall, an irregular patch of the snow coating recedes on the moving panel. Separate [loose pieces](../code/atmos/drift.gd) start at surveyed points. A group samples the panel orientation and its motion on either side of the release frame. Some clumps separate a few frames later. They turn in the air, skip on first contact and come to rest along the local slope. A separate random stream keeps the smoke unchanged.

[Deposits](../code/hamlet/rubble.gd) grow beneath the pieces. The survey checks their height at the estimated arrival time. After a second cut, the supported pieces settle again during the transition. The workshop viewer keeps its own pile index and clears its snow on both manual and automatic restart. A long hold costs no additional flight calculations. Each group shares one mesh with a cap of 144 instances. Eight groups can overlap. They age out on the field clock after 92 seconds. A warm field skips all eight draws. Fast hides this detail and the fine powder.

Like the visible rubble, loose snow is an approximation. The clumps use the height field. They can overlap each other, pass through a small plank or disappear into a crevice. Their arcs use field time, so a held frame gives the same result from either side. Only the main roof and debris contribute solid shapes to the ray scene. The snow has no gameplay value.

### Geometry budget

The 21 surveys contain 260,842 shared vertices, 54 caps on upper fixtures and 1,378 strands of ice. The closest draw has 297,026 triangles across the library, the middle draw 201,654 and the distant draw 163,800. These totals sum one of each asset. The number in a frame depends on the layout and the lens. [Godot mesh levels](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html#class-arraymesh-method-add-surface-from-arrays) reuse the original vertices with shorter index lists. The baker keeps every boundary between moving parts. Interior points are eligible for removal only when the four incident cells share the same owner. It also checks the changed surface under different packing and scouring levels. No separate paint mask is needed at distance.

### Rebuilding

The checked-in `assets/structures/winter/*.bin` files go straight into the export. To change the shapes, prepare the matching `.work/cards/loose/*.panel` source from [the panel builder](../pipeline/hamlet/pieces.py) and run `python -B pipeline/hamlet/snow.py` with NumPy and SciPy. A model key selects a single roof. The header contains the ICE2 signature, vertex count, three index counts and uncompressed payload size. Each vertex uses 88 bytes across the position, normal, UV, side, kind, colour, pivot and offset streams. Zlib compresses the streams and three index lists together.

Run the winter, shader and billow checks after any bake. Use the 720p and moving replays to check the clocks. Use the 4K comparison for edges in motion. Headless tests can verify ownership and timing but cannot verify reflections, colour, shadows or level transitions.

## Repeating the review

Use [the capture host](../pipeline/inspect_player.py) with a built player and an available secondary display. Give each run a new prefix. Here it is `review`. Keep a large memory margin for 4K. Run each command after the previous one has exited.

```powershell
python -B tests/check.py --only winter shaders billows rubble sites audio winter-720 winter-film --replay player
python -B pipeline/inspect_player.py winter-2160 --name review-winter-2160 --reserve-mb 4608
python -B pipeline/inspect_player.py winter-film --name review-winter-film --reserve-mb 4608
python -B pipeline/hamlet/winter_atlas.py review --verify-only
python -B pipeline/hamlet/winter_atlas.py review
python -B pipeline/atmos/field_reel.py winter captures/review-winter-film --quality 20.4
```

[The still check](../pipeline/hamlet/winter_atlas.py) needs Pillow and NumPy. It compares seven disabled layers with their restored versions. The last two steps replace the published artwork. Both accept `--encoder` with the path to FFmpeg. The [film assembler](../pipeline/atmos/field_reel.py) takes 13 measurements per shot to match the captured audio clock to the in-game images. It rejects ambiguous cuts, silent channels, clipping, incomplete frame sets and channel drift on decode. `--audio-only` writes the selected 48 kHz stereo timeline in the capture folder without encoding a film.

For a quick review open the [offline comparison](atlas/winter.html) in your checkout. **B** holds the left image, **Z** opens the native crop and **1–9** change scenes. In the film, jump to **Front** or **Rear**. Use **,** and **.** with playback paused to follow the snow one frame at a time. Closing the film stops playback.


The release 77a comparison uses a fixed 3840 × 2160 High field. Seven layers returned to their starting views within 0.014 mean display levels after box filtering to 960 × 540. Switching a layer off changed 16,169 to 117,924 samples by more than 14 in at least one channel. The moving survey has 536 frames at 30 fps and 857,600 stereo sample pairs. The lowest correlation between a source channel and its decoded counterpart in any shot was 0.99696.
