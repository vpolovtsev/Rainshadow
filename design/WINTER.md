# Roofs in winter

**[FICTIONAL]** The depth, scouring, thaw, colour, movement and powder in this study are art direction. Weather affects presentation. The profile carries no value for cover, collision, occupation, damage or income.

## Try it

At deployment pick **Tundra** and **Clear**, open **F8** and look across the front of a lodge. Bring the camera down until the line of the roof is against the sky. Turn the light with **F9** and watch the thin lines on the ice. **Regional** gives Tundra fresh snowfall. **Rain** leaves a thinner, darker shelf. Try **Snow** over a village church or a city block for different roof shapes.

Use **F** and **Heavy** on an intact house. **Shift-click** holds the first edit. Use **period** to step and **K** to resume. The far side still carries snow after the near roof drops. Repeat on the remainder. In **F4**, open Structures with **Tab** and compare a construction cycle with the damage cycle on **D**. **Space** holds a pose and **R** restarts.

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

## [FICTIONAL] Where the snow goes

The [baker](../pipeline/hamlet/snow.py) reads the same loose-panel survey as the [building pieces](../code/hamlet/pieces.gd). It projects upper faces onto a plan grid, checks glass and raised surfaces, rounds edges and stores every vertex with its parent panel's pivot, animation row, installation stage and side. The rim also has a return underneath so it can be seen from below.

The [runtime](../code/hamlet/winter.gd) loads one mesh per eligible model in a cold field. A warm landscape skips the material and the additional draws. The [shader](../code/hamlet/snowcap.gdshader) uses the same movement texture as the loose panels. The two halves have independent start times. A later edit can release the rear while the first piece is still falling. A reset clears both clocks. The roof below still supplies the solid shape for ray queries. The thin cover receives and casts raster shadows. The ice is opaque with a view-dependent highlight. It does not trace refraction.

Extra dust starts from a small set of points distributed over that mesh. The turning points sample the rotation and displacement on the actual panel film. The lower bursts use that film's landing frame and the height of the current ground. Warm dust and snow have separate colour ranges. Their animation uses the existing effect clock, including hold, frame step and replay.

### Geometry budget

The 21 surveys contain 260,842 shared vertices, 54 caps on upper fixtures and 1,378 strands of ice. The closest draw has 297,026 triangles across the library, the middle draw 201,654 and the distant draw 163,800. These totals sum one of each asset. The number in a frame depends on the layout and the lens. [Godot mesh levels](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html#class-arraymesh-method-add-surface-from-arrays) reuse the original vertices with shorter index lists. The baker keeps every boundary between moving parts. Interior points are eligible for removal only when the four incident cells share the same owner. It also checks the changed surface under different packing and scouring levels. No separate paint mask is needed at distance.

### Rebuilding

The checked-in `assets/structures/winter/*.bin` files go straight into the export. To change the shapes, prepare the matching `.work/cards/loose/*.panel` source from [the panel builder](../pipeline/hamlet/pieces.py) and run `python -B pipeline/hamlet/snow.py` with NumPy and SciPy. A model key selects a single roof. The header contains the ICE2 signature, vertex count, three index counts and uncompressed payload size. Each vertex uses 88 bytes across the position, normal, UV, side, kind, colour, pivot and offset streams. Zlib compresses the streams and three index lists together.

Run the winter, shader and billow checks after any bake. Use the 720p and moving replays to check the clocks. Use the 4K comparison for edges in motion. Headless tests can verify ownership and timing but cannot verify reflections, colour, shadows or level transitions.
