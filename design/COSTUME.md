# The equipment camera

**[FICTIONAL]** Rainshadow uses four costume studies for the infantry. Open **F4**, select a group on foot and press **H** or click **Kit**. The view follows the object in the selected person's hands. Use **R** to change person, **1–4** to change force, **M** to change pace, **Space** to freeze and the wheel to zoom. Left-drag to orbit, right-drag to pan and right-click to centre. **C** moves to the face, **G** moves to the pack and a second press of the current lens key restores the group view.

[Compare the nine matched 4K views](atlas/costume.html) or [watch the four moving views](atlas/costume/carried.mp4). Both halves of the slider use the same kit camera, weather, pose clock and light. The left side uses the earlier prop, body and clothing code from commit `abd9fe7`. The right side comes from the Windows player. The 30 fps film contains four 76-frame takes. It is silent.

[The low walk](POSTURE.md) adds a travelling support hand and an individual shoulder point for each of these meshes. The [moving-grip study](atlas/posture.html) shows each rifle both at rest and in the raised pose. In the infantry viewer, use **U**, then **H**.

## What changed

[Tabasco](https://opengameart.org/content/various-small-arms-assault-rifles-sniper-pistol) and [loafbrr_1](https://opengameart.org/content/ak) published their game artwork under [CC0](https://creativecommons.org/publicdomain/zero/1.0/). The [credit record](../reference/costume/SOURCES.txt) lists both archives and checksums. The player includes a copy in `credits/costume.txt`. The original photographs of [a loaded pack](../reference/people/091215-F-2405V-399.jpg) and [shoulder straps](../reference/people/130812-A-ZR192-086.jpg) informed the spacing and the line the fabric takes over the clothing.

The early models used extruded outlines. The new meshes preserve the artists’ shapes on all sides. Near the camera, a small bevel catches the sun. Farther out, the engine can drop these extra triangles. Both draws include the same cloth strip. The import fixes inward surfaces on older meshes before baking occlusion. The unpainted models share a relief sheet with surface impressions, worn paint and small fictional transfer marks. The textured model keeps the source UVs and uses its own colour, occlusion, roughness, metallic and normal channels.

| Viewer key | Artwork | Near triangles | Distant triangles |
| --- | --- | ---: | ---: |
| 1 | Tabasco | 9,466 | 2,506 |
| 2 | Tabasco | 8,700 | 2,388 |
| 3 | loafbrr_1 | 4,605 | 3,065 |
| 4 | Tabasco | 5,444 | 1,802 |

These are static exterior meshes used as character art. Numbers in the table count the actual triangles including webbing. There are no moving mechanisms or new combat calculations. The artwork and [game balance](BALANCE.md) vary independently. The existing case, first aid bag, field book and tools keep their original gestures.

## Motion and checks

[The costume bake](../pipeline/people/gloves.py) reshapes a private copy of each figure's gloves, with a local and global as-rigid-as-possible fit to reduce distortion near the thumb. The original seams, body weights and lower detail draws stay attached. Several people share the same fitted resource. The arm animation follows the moving chest and the load settling after a run. The [cloth shader](../code/people/costume.gdshader) draws a rounded ribbon with sewn edges. Its two ends belong to the mesh. The middle passes over the shoulder and pouches. The curve is an approximation to the clothing, so check the shoulder at new poses and sizes.

Run `python -B tests/check.py --replay source --only shaders carriage actors gestures catalogue costume costume-film`. [Carriage](../tests/carriage.gd) reads actual skin weights and both prop index buffers. It removes the cloth from the surface check and finds nearby triangle points at the start. It then measures the same witnesses through 640 hand poses across 20 performers. The test also checks wrist error, glove drift, finger coverage, secondary motion and the frozen pose. The [viewer replay](../code/inspection/costume.gd) covers posing, switching lens and person, camera restoration and a return to deployment.

## Rebuilding the art

The checked-in game runs without any further downloads. For an art rebuild, place the two archives under `reference/costume` using the names in the [credit record](../reference/costume/SOURCES.txt). Keep the archives local. The importer checks SHA-256 before opening either one.

Use Blender 4.5 in background mode with auto-execution disabled, Python with NumPy, SciPy and Pillow, and the same Godot 4.8 editor used to import the game. These commands assume a prepared project and a PowerShell prompt at its root.

```powershell
$engine = '.\runtime\Godot_v4.8-stable_win64_console.exe'
$work = Join-Path $PWD '.work\wardrobe'
& .\.work\tools\Blender\blender.exe --background --factory-startup --disable-autoexec --threads 4 --python-exit-code 1 --python pipeline/people/costume_import.py
python -B pipeline/fieldwork.py --carried
& $engine --headless --path . --script res://pipeline/people/draper.gd -- $work
python -B pipeline/people/gloves.py
& $engine --headless --path . --script res://pipeline/people/draper.gd -- $work --bake
```

[Geometry and palette](../pipeline/costume.py), [surface relief](../pipeline/costume_marks.py) and [body export](../pipeline/people/draper.gd) write only the four shared props, three texture streams and four fitted bodies for this option. Keep the [handoff display rule](HANDOFF.md) in force during visual checks. Use the guarded inspector with `costume-2160` and `costume-film` to see 4K details and moving 1080p views.
