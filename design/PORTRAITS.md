# In a blink · Faces at walking distance

**[FICTIONAL]** [Play the 10 second study](atlas/faces/gaze.mp4) or open the [interactive comparison](atlas/faces.html) locally. The opening frame holds for a second. The rest follows three members of the original game cast. Each frame comes from the Windows player. The recording is silent.

![A glance under the brim](atlas/faces/glance-new.webp)

## In the viewer

At deployment press **F4**, pick a foot unit and press **C**. Scroll in to move the camera toward eye height. The closest front view is 0.323 m from the focus point. Drag around to the back and the camera eases away from the pack. The lens returns as you come round to the front. **R** changes the person and **M** changes pace. **Space** holds the person in place while you orbit. **G** switches to the pack. **F3** removes the controls.

| Clip time | Detail |
| --- | --- |
| 0.0–3.6 s | Watch for the upper lashes to turn down and the crease to open up. The eye shifts across the frame as the lids lift. |
| 3.6–6.0 s | A second person walks. Check how the reflected point crosses the eye as the head moves. |
| 6.0–7.8 s | At a run the head and chest move through different arcs. The skin texture stays with the face. |
| 7.8–10.0 s | A third performer stands in profile. The near lashes project past the lid. |

| Earlier game source | Windows player · 70 |
| --- | --- |
| ![Earlier eye](atlas/faces/lashes-old.webp) | ![Current eye](atlas/faces/lashes-new.webp) |
| ![Earlier blink](atlas/faces/lower-old.webp) | ![Closing](atlas/faces/lower-new.webp) |
| ![Earlier closed eye](atlas/faces/seal-old.webp) | ![Closed eye](atlas/faces/seal-new.webp) |
| ![Earlier stubble](atlas/faces/cast12-old.webp) | ![Current beard](atlas/faces/cast12-new.webp) |

## What changed

Each eye has a 529 point curved surface. Sixteen rings of skin roll over it, with 78 upper and 39 lower lashes. The two moving edges share a curve at closure. The head turn carries the displacement and the surface frame. A side view shows the lash tips turning as the lids meet. A separate shader path shades the visible portion of the globe and the wet lower edge.

There are twenty sets of iris fibres, vessels, brows and stubble. The fine skin field travels with the portrait and fades with distance. The cast still shares one base head and four wardrobe shapes. The corneal glints are an artistic approximation, and very thin lashes can break into dots at subpixel width. The tiny studio portraits on the production cards use a simplified steady gaze. The iris color comes from the same actor.

## Visual references

The [credit record](../reference/gaze/SOURCES.txt) gives all fifteen photographs and three clips, artists, direct links, license terms, file hashes and observations. No reference face or photographic texture was transferred into the game.

- The [front of an iris](https://commons.wikimedia.org/wiki/File:Human_eye_close_up,_anterior_view.jpg) shows gaps and dark forks between the lighter spokes. Compare the [broken reflection below the iris](https://commons.wikimedia.org/wiki/File:Lightbrowneye.JPG) and [overlapping closed lashes](https://commons.wikimedia.org/wiki/File:Closed_human_eye,_superior_view.jpg).
- In the [blink](https://commons.wikimedia.org/wiki/File:20140529_-_Blinking.webm) at 1.73–2.17 s, the upper fold changes shape as the edges meet. At 0.75–1.15 s in the [eye roll](https://commons.wikimedia.org/wiki/File:Eyeroll.webm) the upper margin follows the gaze. In the [free viewing clip](https://commons.wikimedia.org/wiki/File:This_shows_a_recording_of_the_eye_movements_of_a_participant_looking_freely_at_a_picture.webm) at 5.46–6.04 s the pupil briefly shifts twice.
- Compare the directions of the [short hairs](https://commons.wikimedia.org/wiki/File:Stubble_closeup.jpg) and the change in density across the [cheek and chin](https://commons.wikimedia.org/wiki/File:A_week%27s_stubble.jpg).
- Further reading includes [High-Quality Capture of Eyes](https://cgl.ethz.ch/publications/papers/paperPas14a.php), [eyelid deformation](https://cgl.ethz.ch/publications/papers/paperber15a.php) and [EyeNeRF](https://research.google/pubs/eyenerf-a-hybrid-representation-for-photorealistic-synthesis-animation-and-relighting-of-human-eyes/). The game uses its own procedural meshes and shading.

## Verification and reproduction

The source baseline used the release 69a actors with the same inspection cameras and phases. Both sides use seed 17091, High at 3840 × 2160 with the Clear lens. The footage uses a fixed 30 Hz sequence at 1920 × 1080. Each chapter starts at a deliberate cut. These captures measure appearance and continuity.

- `tests/eyes.gd` reads the eight imported crew and worker meshes. It checks 4,531 triangles per model across the whole blink by testing signed area at both endpoints and any intervening extremum. For each model 70 pairs meet within 0.000002 m in the resting chart, with four shared corners. This test covers the geometry before skin displacement.
- A separate color pass on the main character compared the visible eye surface and reverse skin triangles. The older open view had 1,903 reverse pixels in the sample. The new one had zero. Closed views straight on and from the side showed zero exposed eye and reverse skin pixels in the samples. Keep checking other angles and light levels in play.
- Use `python -B tests/check.py --only eyes portraits textiles actors carriage shaders catalogue faces faces-film`. Keep the original baseline in `captures/prior70-faces-2160`. The packaged stills and motion use the `faces-2160` and `faces-film` scenes. Rebuild the comparison with `python -B pipeline/hamlet/portrait_atlas.py prior70 release70`.
