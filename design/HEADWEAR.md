# A closer fit

**[FICTIONAL]** Open the [4K comparison](atlas/fittings.html) locally or [watch the 10.5 second movement study](atlas/fittings/fit.mp4). The film has a one second lead still and four cuts. It was recorded in the Windows player at 30 frames per second. The track is silent.

![Woven strap, ear cup and microphone on a member of the field cast](atlas/fittings/fitted-new.webp)

## Try it

Press **F4** at deployment and choose a group on foot. Press **C** for a face or **G** for the load. Scroll to change the distance. Drag to orbit. With the right button held, drag the subject to a different part of the frame. A right click centres it again. **R** brings the next member into this crop. Changing views gives a fresh framing. **Space** freezes the pose, **M** changes the pace and **F3** hides the controls.

| Film | What to watch |
| --- | --- |
| 0–3.5 s | A held view, then a walk. Follow the end of the microphone across the cheek. |
| 3.5–5.9 s | Running makes the head move farther in each stride. Look at the short span of cable below the boom. |
| 5.9–8.6 s | A side view at rest. The flexible parts settle as the head slows. |
| 8.6–10.5 s | The olive wardrobe. The different shapes share the same animation. |

| Earlier game source | Windows player · 71 |
| --- | --- |
| ![Earlier ear cup](atlas/fittings/left-old.webp) | ![Cushion and wire yoke](atlas/fittings/left-new.webp) |
| ![Earlier straps](atlas/fittings/jaw-old.webp) | ![Fitted chin strap](atlas/fittings/jaw-new.webp) |
| ![Earlier cover](atlas/fittings/nape-old.webp) | ![Back loops and binding](atlas/fittings/nape-new.webp) |

## How the pieces fit

The top of each cover has a radial texture chart. The stitching follows the length of each separate panel or band. The narrow lower binding closes at the back. A different pattern, volume and surface finish distinguish each wardrobe. Underneath it, a second texture projection wraps around the back of the head and temples. There are four different hairlines across the twenty cast members. Site workers share this projection.

The straps take their shape from a set of cross sections sampled against each sculpted face. The front and lower strips meet near the corners of the jaw. The folded tab returns over a central bar. The two ear cups have soft inner cushions, a thin gasket around each shell, a moulded inset, metal yokes and short wrapped leads. A separate wire follows the curved boom. Its tip bends with head movement. In a held pose the displacement stays fixed. A new placement resets the flex.

The movement is an approximation. The webbing follows the head as one piece. It does not simulate cloth collisions against moving skin. The material work uses the existing body shader and a new set of fourteen finish tags. The small training pictures use the same meshes with studio lighting and simplified surface finishes.

## Visual references

The [source record](../reference/headwear/SOURCES.txt) gives twenty photographs and two videos with titles, creator credits, terms, source links, hashes and observations. The references guided shape, light and motion. The fitted accessories and hair fields were made for Rainshadow.

* Compare [the deep pad and thin rim](https://commons.wikimedia.org/wiki/File:Communication_Headset.jpg), [the loop of the frame](https://commons.wikimedia.org/wiki/File:Peltor_earmuffs.jpg) and [the rounded end of the foam](https://commons.wikimedia.org/wiki/File:Mic_boom_with_light_foam_windshield.jpg).
* The [rolled edge](https://commons.wikimedia.org/wiki/File:USMC_PASGT_helmet_in_MARPAT_at_MMH.jpg), [open slider](https://commons.wikimedia.org/wiki/File:Plastic_cam_buckle_PB070444.jpg) and [short hairs above the neck](https://commons.wikimedia.org/wiki/File:Young_man_with_short_hair_from_behind_(cropped).jpg) help judge the rear and side views.
* In the [headset footage](https://www.dvidshub.net/video/881456/757th-amxs-airmen-test-wireless-headset), compare the pad and frame at 20.31–22.13 s with the head turn at 25.83–27.68 s. In the [tower footage](https://www.dvidshub.net/video/474056/adrenaline-tower), watch the different arcs of the foam tip and cable at 31.82–33.45 s.

## Reproducing the comparison

* The left side uses the release 70a source actors with the same cameras. The right side uses the packaged player. Both runs use seed 17091 on High with Clear optics. There are nine pairs at 3840 × 2160 and eleven more angles. The movie uses a separate 1920 × 1080 run.
* `tests/headwear.gd` checks the four imported crew meshes, finish tags, triangle areas, binding to the head, shared linear hair field and the flex at 30, 60 and 120 Hz. `code/inspection/wardrobe.gd` exercises the live controls and records the fixed cameras. The lens tests include switching people while held, panning both ways and recentring on a click.
* Run `python -B tests/check.py --only headwear eyes textiles portraits carriage shaders actors catalogue fittings fittings-film tailoring`. The packaged capture names are `fittings-2160` and `fittings-film`. Keep the baseline under `captures/prior71-fittings-2160`. Rebuild the comparison with `python -B pipeline/hamlet/headwear_atlas.py prior71 release71`.
