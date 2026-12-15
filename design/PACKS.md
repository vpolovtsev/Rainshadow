# On foot · Canvas, straps and movement

**[FICTIONAL]** [Watch the 10.8 second clip](atlas/packs/load.mp4) or open the [4K comparison](atlas/packs.html) locally. Drag across the walker to compare the two packs. **Short → Zip** brings the front pocket close. **See detail** or a double-click reveals individual image pixels. The clip uses recorded game frames and has no audio.

![Front pocket with a pair of buckles](atlas/packs/stitch.webp)

## Follow the same person

1. At deployment press **F4**, choose a foot unit and press **G** for **Pack**. Drag to orbit or use the wheel to close in. Press **M** to step through Auto, Walk, Run and Rest.
2. **Space** freezes the body and the loose tabs together. **C** follows the same person's face. **G** returns to their pack. **R** moves to the next person and preserves the current orbit. Press the active lens key again to restore the group camera.
3. On the second foot unit use **G**, then **R**, to see the longest load. Compare the position of the roll on the four wardrobes with **1–4**. Changing the unit or house returns to the group. **F3** hides the controls.

| Earlier source | Windows player |
| --- | --- |
| ![Earlier short pack](atlas/packs/day-old.webp) | ![Current short pack](atlas/packs/day-new.webp) |
| ![Earlier rolled cover](atlas/packs/roll-old.webp) | ![Current rolled cover](atlas/packs/roll-new.webp) |
| ![Earlier long pack](atlas/packs/long2-old.webp) | ![Current side roll](atlas/packs/long2-new.webp) |
| ![Earlier group](atlas/packs/group-old.webp) | ![Current group](atlas/packs/group-new.webp) |

## What to look for

| Clip time | Movement |
| --- | --- |
| 0.0–3.4 s | The opening frame holds for one second. Watch the bottom of the bag rise as the shoulder turns. |
| 3.4–5.8 s | As the step quickens, look at the loose ends below the two front buckles. |
| 5.8–7.8 s | The feet come to rest. The two straps settle at different rates. |
| 7.8–10.8 s | The longer bag has a side roll with the buckles rotated around it. |

**[FICTIONAL]** The pack is the same skinned mesh in a match and in the viewer. Three cuts share a fabric field and the actor's shoulder joint. The two rows of zipper teeth, slider, compression bands, pocket welts and visible turns of the roll are geometry. Woven relief and running stitches are shaded. The fabric responds to light and rain. Twenty infantry cards were rendered again from the new meshes.

A damped oscillator follows each loose end. The vertex color stores the distance along the free part of the tab. The shader uses a curved bend and rotates the surface normal with it. The roll and the closed compartments follow the load joint. Loose ends can cross other cloth in an extreme pose because the model has no cloth collision solve.

## Observations and sources

The [reference register](../reference/luggage/SOURCES.txt) has source pages, creators, license links, local hashes and an observation for each of the nineteen photographs and the clip. [Performer credits](../reference/people/SOURCES.txt) cover the existing cast and movement. The models and the canvas field are original game art.

- **Fabric and pockets.** The [Auckland Museum collection](https://commons.wikimedia.org/wiki/File:Backpack_(AM_2014.66.1-1).jpg) shows a rounded pocket base and a mouth pulled in by the strap. The [drawstring bag](https://commons.wikimedia.org/wiki/File:Ditty_bag_P6190009.jpg) shows the change from a broad curve to narrow folds.
- **Roll and straps.** The [compressed roll](https://commons.wikimedia.org/wiki/File:Compactsleepingbag.jpg) narrows at the bands. [An oblique view of a hiking pack](https://commons.wikimedia.org/wiki/File:22-06-10_Rucksack_105.jpg) shows where the outer material turns under the edging.
- **Closures.** Compare the raised teeth in [three types of zipper](https://commons.wikimedia.org/wiki/File:Coil_plastic_and_metal_zippers.jpg) with the gap visible through the [slider pull](https://commons.wikimedia.org/wiki/File:Clip_zipper.jpg).
- **Movement.** In Spc. Matthew Williams’ [Red Card training footage](https://www.dvidshub.net/video/930489/montana-national-guard-red-card-training), look at 0:08.60–0:09.45. The bag follows the shoulders. The two loose ends move separately. The animation timings are authored for the game.

The appearance of U.S. Department of Defense (DoD) visual information does not imply or constitute DoD endorsement.

## Reproduce the captures

The earlier run used release 68b artwork and the new inspection cameras. The second run used the release 69 Windows player. Both used seed 17091 and the Clear lens for the pack views. The pictures come from complete 3840 × 2160 game frames. The four chapters use 1920 × 1080 at 30 Hz. Each still in the comparison has its own full-size link.

```powershell
python -B tests/check.py --only luggage textiles carriage catalogue shaders packs packs-film --replay source
python -B pipeline/inspect_player.py packs-2160 --name release69-packs-2160
python -B pipeline/inspect_player.py packs-film --name release69-packs-film
python -B pipeline/hamlet/pack_atlas.py prior69 release69
```

The last step needs both sets of original captures. Keep the earlier side of the comparison. Use a different output name when recording a later release. The [handoff](HANDOFF.md) describes the local authoring files required to change the cast. Playing or exporting the game uses the committed meshes and fields directly.
