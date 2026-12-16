# Wind through the fire

**[FICTIONAL]** The fire, drifting particles, contact with the soil, light and sound in this study are authored effects. Their timing and intensity are game settings. The references below describe appearance and motion.

## Try it in the game

At deployment choose **City**, **Clear** and **F8**. Place a truck beside a crossing, press **F** and choose **Ruin**. Shift-click it to hold on the change. **C** takes the camera to the last edit. Press **K** to run the clock and listen close to the bed. Wheel out above the block. The higher crackle drops away before the low note. Press **K** again, orbit a drifting flake and use **period** to advance one frame at a time. The next two presses of **C** show the full column and restore the earlier camera.

Look downwind once the smoke has gone. Small curled pieces collect on the paving and follow a later change in the ground. Use **Ctrl+Shift-click** with Fire selected to make another depression. The same flakes should remain at their original horizontal positions. Use **F4** and a wheeled unit for a shorter view of the effect. **D** advances wear and **R** repeats the wreck.

## Where the motion comes from

| Observation | What to look for in play |
| --- | --- |
| [Arie M. den Toom’s slow-motion fire](https://commons.wikimedia.org/wiki/File:Houtvuur,_slow-motion.webm) at 2.13, 6.38, 10.64, 14.89 and 19.15 seconds | Small bright trails bend together as the flame curls over. A second group escapes on a slightly different arc. |
| [Virginia State Parks’ campfire](https://commons.wikimedia.org/wiki/File:Campfire_video_2.webm) at 0, 1.32, 3.95, 5.26 and 7.89 seconds | A few flecks stay hot beyond the bright centre. Orange turns to deep red as the wake darkens. |
| [Thin curved trails](https://commons.wikimedia.org/wiki/File:Sparks_of_fire.jpg), [a cloud of embers](https://commons.wikimedia.org/wiki/File:Bonfire_Embers.jpg), [cooling streaks](https://commons.wikimedia.org/wiki/File:Fire_sparks.jpg) and [fire at night](https://commons.wikimedia.org/wiki/File:Campfire_at_night.jpg) | Narrow heads and trailing points move in groups. The longest trail is short compared to the visible path of a single fleck over several frames. |
| [Fallen ash](https://commons.wikimedia.org/wiki/File:Fallen_ash.jpg), [folded paper](https://commons.wikimedia.org/wiki/File:Paper_ash,_Burnt_paper,_Rostov-on-Don,_Russia.jpg) and [material against smoke](https://commons.wikimedia.org/wiki/File:Out_of_Controls.jpg) | Pale edges turn against a much darker fold. The shape remains on the ground when it stops turning. |
| [Dma62’s Fire Crackle](https://commons.wikimedia.org/wiki/File:Fire_Crackle.wav) | Distinct snaps separated by quieter, irregular rustling. The low rolling layer fades more slowly with camera distance. |

[Source register](../reference/cinders/SOURCES.txt) includes authors, files, terms and SHA-256 hashes. Only the CC0 audio in that list contributes samples to the shipped game. The wind and wildlife beds use the separate [ambient recording credits](../reference/atmos/SOURCES.txt). Images and videos stay in the reference collection.

## [FICTIONAL] Implementation

- [A common source](../code/atmos/fire.gd) carries position, age, wind and a local phase into the [light and smoke](PLUMES.md), [sound](../code/atmos/fire_audio.gd) and falling debris. Pausing freezes the field time. A camera move can change the visible detail without changing the release.
- The [ribbon mesh](../code/atmos/cinders.gd) contains 238 possible tracks. Only a subset is hot at once. Four pairs of vertices on each [short trajectory](../code/atmos/cinders.gdshader) describe the head, tail and bend. Opaque depth places the streak behind a solid edge. Six samples from the flake towards the eye estimate how much of it the smoke hides. These are world-space objects. The normal camera adds no grain.
- Each batch of [ash](../code/atmos/ash.gd) uses up to 184 instances of an eleven-triangle fold. A surface query supplies the resting height. The larger folds use a three-point slope. The [vertex stage](../code/atmos/ash.gdshader) reconstructs the flight, turn and landing from that pose and the age. A subsequent cut resamples the nearby ground. No GPU readback is required. Rain halves the number of pieces. The main field keeps a deposit for up to 89 seconds. Newer batches replace older ones in an eight-slot pool.
- The [mixer](../code/atmos/mixer.gd) provides eight pairs of spatial voices on the Encounters bus. Nearby sources share a level allowance. Phase offsets come from the source, so entering earshot consumes no simulation or soundtrack random numbers. F5 volume and radio settings apply. The stereo image comes from the camera and the positions of the sources.
- Both the original [park wind](https://opengameart.org/content/park-ambiences) and the separate [daytime layer](https://opengameart.org/content/ambient-bird-sounds) contained birds. The revised 58.8-second outdoor bed retains the low wind and follows its stereo envelope above 330 Hz with filtered noise. Bird and insect levels now follow the sun and climate. A nearby sustained fire reduces their levels by up to 24 and 17 dB respectively. The strongest local source sets this change. It fades out as the camera retreats or the column cools. Wind and rain keep playing.
- Fast keeps the fire sound and uses the inexpensive distant smoke. High and Cinematic add the close flight and deposits. Leaves, building fragments, people and traffic cannot pick up the ash. The landing survey samples the terrain. It does not model contact with roofs, parked vehicles, other flakes or moving water.

## Source and reproduction

The baked mono files are in `assets/sound`. A fresh checkout can build and play without the field recording. To rebake, download the credited WAV as `reference/cinders/fire.wav` and use [embers.py](../pipeline/atmos/embers.py) with NumPy, SciPy and FFmpeg. It checks the raw recording, filters the two layers, blends the seams and measures both decoded Vorbis files. The 17.86-second crackle and 12.91-second low note have different periods.

```powershell
python -B pipeline/atmos/embers.py
# Optional wind bake with imageio-ffmpeg and the CC0 wind WAV in reference/atmos/raw
python -B pipeline/atmos/mix.py --wind
python -B tests/check.py --only shaders audio fire_mix cinders billows plumes cinders-720 cinders-film --replay source
```

The [stereo check](../tests/fire_mix.gd) monitors only the Encounters bus on the dummy driver. Use `runtime\Godot_v4.8-stable_win64_console.exe --headless --audio-driver Dummy --max-fps 100 --path . --script res://tests/fire_mix.gd -- save-audio` for a local 8.4-second sample at `.work/embers76/field.wav`. The seven 1.2-second excerpts cover near, far, pause, left, right, centre and out of range. The first pass measured 0.0520 RMS near, 0.00688 at 47 m, zero during hold and zero at 119 m. The left and right camera offsets reversed the stronger channel.

The following commands use the [secondary-display inspector](../pipeline/inspect_player.py) with a packaged build. Choose unused capture names. Godot's [movie writer](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html) outputs sound inside the replay on the dummy driver. It does not record system audio or a microphone.

```powershell
python -B pipeline/inspect_player.py cinders-2160 --name check-cinders --reserve-mb 4608 --timeout 540
python -B pipeline/inspect_player.py cinders-film --name check-cinders-film --reserve-mb 4608 --timeout 540
python -B pipeline/atmos/cinders_film.py captures/check-cinders-film
```

The [film assembler](../pipeline/atmos/cinders_film.py) aligns thirteen visual samples per cut against the engine's interleaved movie, then takes the corresponding stereo samples. A short fade at each cut prevents clicks. All shots run on a 30 Hz fixed clock. Native frame timing is a separate test.
