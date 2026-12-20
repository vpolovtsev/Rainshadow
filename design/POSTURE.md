# The weight of a step

**[FICTIONAL]** The movement uses two optical recordings of a crouched walk. The shoulder, prop handling, recovery, sound and timing of the visible discharge are game animation. They do not change a movement order, a hit, a line of sight or an infantry rating.

[Review the poses and both films](atlas/posture.html) · [Low walk](atlas/posture/walk.mp4) · [At the crossing](atlas/posture/street.mp4) · [Source record](../reference/people/SOURCES.txt)

## In the player

**F4** opens the unit viewer. Select infantry. **U** or **Low** runs a complete descent, a short walk, a halt, a look up and a rise. **H** follows one member. Pull back with the wheel to see both feet. Move closer for the hands. **R** changes member. **Space** freezes the pose for a camera orbit. **1–4** change force, **M** returns to the ordinary pace choices and **V** starts the [movement drill](MOVEMENT.md).

**F8** starts Sandbox. Place a rifle section and use **V** to select it. Choose **F** and move the pointer across a road while the clock runs. Each member turns and a clear front rank brings the stock up. A member screened by a neighbour keeps it lower. Hold the camera beside the section and Shift-click on the far side of the road. Tap **Period** to see the raised grip, the flash and the shoulder movement separately. **K** resumes. The impact can precede the performance because the ground edit applies on the click. A missed or withheld animation cannot undo the edit.

In a match the same outdoor actors lower in cover. They also lower in response to a strong nearby disturbance, after the short reaction of the face and shoulders. Hold and visible contact cues bring the load up. The case, field notes and medical equipment keep their own hand positions.

| Upright | Through the step | At rest |
| --- | --- | --- |
| [![Before lowering](atlas/posture/1-old.webp)](atlas/posture/1-up.webp) | [![A step under load](atlas/posture/1-step.webp)](atlas/posture/1-step.webp) | [![The stock at the shoulder](atlas/posture/1-watch.webp)](atlas/posture/1-watch.webp) |

## What comes from the recordings

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

The [CMU Graphics Lab](https://mocap.cs.cmu.edu/search.php?subjectnumber=136) recordings retain the timing differences between left and right. The table uses zero-based source samples at 120 Hz.

| Clip | Heel contacts | Separate weight transfer |
| --- | --- | --- |
| 136_09 | 431, 510, 588, 664, 740 | Lowering, 84 to 198 |
| 136_10 | 497, 576, 653, 732, 812 | Standing up, 1140 to 1245 |

[The compiler](../pipeline/people/posture.py) keeps two complete strides per take. It removes the travel already supplied by the match. It fits the legs and upper body to the character, with less rotation near the helmet and pack. The transition samples preserve the counter-motion of hips, torso and head. Both tracks share endpoints. A reversal can blend while the knees are still bent. The [distance clock](../code/people/walker.gd) blends a stride of 1.295 game metres toward 1.124 and advances the foot phase by the distance travelled. Existing terrain contacts own the planted soles. A faster run blends toward the original upright motion.

At 13 to 18 seconds in [Sgt. Joshua Oh’s clip](https://www.dvidshub.net/video/919759/5-20-infantry-regiment-1-2-sbct-conducts-mout-training) the shoulders and wrists move under the loose straps. [Staff Sgt. Christopher Jelle’s footage](https://www.dvidshub.net/video/600955/corps-day-3-best-warrior-competition-m-4-rifle-range-b-roll) informed the movement around the stock, the sling and the brief daylight puff. These clips are visual reference. [Spc. Kevin Reece’s location recording](https://www.dvidshub.net/video/886127/usarpac-bsc-2023-m4-qualifications) supplied three separate sound excerpts. [The audio edit](../pipeline/atmos/snap.py) filters wind, shapes the level of the return and fades the tails. The game places the sounds at the moving exterior tip. The appearance of U.S. Department of Defense (DoD) visual information does not imply or constitute DoD endorsement.

## Fitting and limits

[The posture layer](../code/people/posture.gd) uses four measured stock pads and four different front-hand offsets on the [CC0 artwork](../reference/costume/SOURCES.txt). During the lift, one glove slides and the rear hand stays on its original grip. The spine turns under the helmet. The neck leans toward the stock. The visible gear, flash and rebound share one posed transform. The same clothes needed a correction at the waist. A narrow strip of jacket vertices followed an upper arm during the turn. [The fitting pass](../pipeline/people/tailor.py) keeps these on the torso for all uniforms and work clothes.

[The observation cue](../code/people/observation.gd) accepts visible incidents and a selected Sandbox pointer. A pending click takes priority over hover. The latest click replaces an unfinished one. A nearby visible neighbour, a large turn, a moving member or an extreme slope can delay or suppress a burst. The short screen check only compares members of the same section in plan view. It has no authority over damage or visibility. A hidden formation cancels the performance. Indoor occupants, distant icons and workers keep their own routines. The hands and cloth remain fitted animation, with no general finger or fabric collision solver.

[The rig test](../tests/posture.gd) samples 13,560 actor frames and checks both glove meshes at 112 points in the motion across four costumes and two levels of detail. In the release check no planted contact moved, the largest wrist discrepancy was under 0.001 mm, and the maximum stock gap during the fully lifted part was 15.8 mm or less. The contact test counts sampled vertices near the grip, so a sleeve, fingertip or strap can still penetrate from another angle. The [viewer](../code/inspection/posture.gd) and [street](../code/inspection/foot_report.gd) replays exercise the actual controls and frozen frame clock.

## Reproduce

For authoring, put the matched ASF and AMC files and the 886127 MP4 listed in the [record](../reference/people/SOURCES.txt) in `reference/people/original`. The game and the source checkout tests use the prepared assets. Keep the full recordings local. Use NumPy and SciPy with the project Python paths.

```powershell
python -B pipeline/people/posture.py
python -B pipeline/atmos/snap.py
python -B tests/check.py --only posture posture-view posture-film foot-report foot-film simulation startle-720 --replay source
```

Capture the installed Windows player with [the hidden secondary-display host](../pipeline/inspect_player.py) and a fresh name for each run. Use `posture-2160`, `foot-report-2160`, `posture-film` and `foot-film`. Substitute your capture names below.

```powershell
python -B pipeline/people/posture_atlas.py captures/release87b-posture-2160 captures/release87-foot-report-2160
python -B pipeline/atmos/field_reel.py posture captures/release87-posture-film --quality 21
python -B pipeline/atmos/field_reel.py foot captures/release87-foot-film --quality 21 --out design/atlas/posture/street.mp4
```

The last playback control adjustment in 87b made room for the words Half speed. The controls and all 29 other viewer stills come from the corrected build. The hidden-panel footage and field stills are from the preceding export with the same poses and materials.

The 600-frame walk and 412-frame street film use 30 rendered frames per second and the game’s stereo output. The [encoder](../pipeline/atmos/field_reel.py) tests image matches and audio against the movie writer clock. The [stills exporter](../pipeline/people/posture_atlas.py) retains 46 native 3840 × 2160 frames. The eight draggable pairs are 1920 × 1080 reductions from the same runs.
