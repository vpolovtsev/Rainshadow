# Movement under load

**[FICTIONAL]** Each take comes from an optical motion capture session. The way the game fits, blends and shortens it for these characters is an artistic choice. None of these poses change a match order, a unit rating or a hit result.

[Review both films a frame at a time](atlas/movement.html) · [Drill](atlas/movement/drill.mp4) · [Street](atlas/movement/startle.mp4)

**Release 87.** [The low walk](POSTURE.md) adds two recorded strides per take. After a strong enough nearby disturbance the short flinch now leads into a crouch, then a separate standing recovery. The earlier films below preserve the release 81 sequence. [Watch the current poses](atlas/posture.html).

## Rehearse a change of pace

Open **F4**, choose a foot unit and press **V** or click **Drill**. The first sprint takes the group around two opposing bends. Watch the outside member catch up and the inside member shorten their step. A walking restart leads into a hairpin. **Half speed** slows the whole circuit. **Space** holds the pose for an orbit.

Use **H** to follow one person's equipment. Pull the wheel back to see the full figure. Move closer to check the hands. **R** advances to another member. **C** moves to the face and **G** moves to the pack. **V** returns to the previous pace. **M** ends the drill and cycles the normal paces. **F3** hides the panel.

| Push-off | First turn | Gathering step |
| --- | --- | --- |
| ![The section begins to move](atlas/movement/launch.webp) | ![Inside and outside strides](atlas/movement/cut.webp) | ![Weight coming back over the hips](atlas/movement/catch.webp) |

The first Windows export of release 81 recorded the stills at 3840 × 2160 and the films at 1920 × 1080. The 81b rebuild changes how the viewer places its controls after a selection. The footage has those controls hidden. Each movie uses one rendered frame per sample, 30 per second. Both are silent.

## What came from the camera

The [CMU Graphics Lab](https://mocap.cs.cmu.edu/) captured the movements. The [archive record](../reference/people/SOURCES.txt) lists the subject calibrations, original files, acquisition mirror, checksums and credit. The motion compiler works offline with NumPy and SciPy.

| Recording | Visible contribution |
| --- | --- |
| [16](https://mocap.cs.cmu.edu/search.php?subjectnumber=16) · 17, 19, 33, 41, 44, 57 | Separate left and right walking and running turns, a walking stop and a sudden halt |
| [128](https://mocap.cs.cmu.edu/search.php?subjectnumber=128) · 07 | The performer sinks, checks forward travel, pauses, then pitches into a new run |
| [143](https://mocap.cs.cmu.edu/search.php?subjectnumber=143) · 02, 03 | A quicker check and a distinct drive from standing |
| [77](https://mocap.cs.cmu.edu/search.php?subjectnumber=77) · 09 | Two ducks in opposite directions with the feet planted |

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

## [FICTIONAL] Runtime and authoring

[The compiler](../pipeline/people/transitions.py) removes the travel path and preserves local hip excursions, rib cage rotation, the head leading a turn, the free arm, the braced arm and the recovery of the shoe. The nine movement takes are sampled at 120 Hz. They yield ten finite transfers with 482 poses stored at 40 Hz. Each shares the rig mapping in [performance.py](../pipeline/people/performance.py) with the existing cycles. Rebuilding those cycles with the new mapping produced a byte-identical resource.

[The mixer](../code/people/transitions.gd) observes speed change, turn accumulation, gait and the loaded leg. It mirrors the launch or check to suit the starting foot. It times the first recovery against travel through the live cycle. A new order can cut a motion short and the previous gesture fades under the next. [The leg solver](../code/people/leg.gd) still owns heel strikes, stance, toe roll, terrain height and slope. Only the free boot receives a correction mid-swing. The pack and held object ride separate damped joints. Crew choreography retains its work poses.

This is a hybrid controller. It does not play the original world path or replace the feet with the recording. Very abrupt reversals can still require a short corrective step. Far figures sample the same movement less frequently. A held pose does not simulate fabric collision.

## Rebuild and check

Place the named ASF and AMC files in `reference/people/original`. Keep original motion archives out of source control. For the transitions and street overlays run the following at the project root.

```powershell
python -B pipeline/people/transitions.py
python -B pipeline/people/reaction.py
python -B tests/check.py --only transitions startle gestures carriage luggage drill drill-film startle-720 startle-film --replay source
```

[The course test](../tests/transitions.gd) checks the rendered rig's ankle and wrist targets, locked soles, simultaneous fades, interruption, freeze and return to rest at 24, 30 and 60 Hz. [The viewer test](../code/inspection/drill.gd) uses the regular controls. Run graphical replays only through the hidden secondary-display host with a fresh capture name. For the installed game use `drill-2160`, `drill-film`, `startle-2160` and `startle-film` in [inspect_player.py](../pipeline/inspect_player.py). [The encoder](../pipeline/reels.py) accepts `drill` or `startle` followed by the capture name. Check the close view and a whole group before publishing.

---

## A beat apart

**[FICTIONAL]** This study follows the way an outdoor group reacts to a sudden change in the street. The response strength, timing and range are game values. The pose has no effect on orders, occupation, damage or how the simulation sees the group.

### In the Sandbox

1. At deployment choose **City**, **Clear** and **F8**. Place a foot group on an open stretch of road. Leave the clock running for a moment so the figures finish loading.
2. Press **F**, select **Heavy** and hold **Ctrl** and **Shift** while clicking a patch of ground beside the group. Shift holds the field immediately. Move the camera in for a view across several faces.
3. Advance with **period**. The eyelids close and one shoulder comes up first. The hip drops a few frames later. Follow the weight back up. The faces settle at different times. Press **K** for normal motion.
4. Try another group in motion. The lower body keeps the walking rhythm. The bend is shorter when people are already moving quickly.

| Before | First blink | Group reaction |
| --- | --- | --- |
| ![Open eyes under the helmet](atlas/movement/eyes.webp) | ![The head and eyelids dip](atlas/movement/lids.webp) | ![The group folds at different moments](atlas/movement/group.webp) |

### Observation

| Source | What the artist looked at |
| --- | --- |
| [Grananas, two cold water reactions](https://commons.wikimedia.org/wiki/File:ALS_ICE_BUCKET_CHALLENGE.webm) | At 66.54 s the shoulders gather. By 68.85 s the head is lower while the arms release. On the second person one side rises higher at 97.60 s, the upper body curls at 98.77 s and the weight shifts again at 101.85 s. The game compresses the sequence. |
| [Clément Bucco-Lechat, blink](https://commons.wikimedia.org/wiki/File:20140529_-_Blinking.webm) | The change between 1.73 and 2.17 s fits into a fraction of the larger gesture. The closed lid belongs early in the sequence. |
| [Splash in Austin](https://commons.wikimedia.org/wiki/File:Water_everywhere_-_Austin_TX_Water_Fight.jpg) and [a group at a fire station](https://commons.wikimedia.org/wiki/File:City_of_Valdota%2C_ice_bucket_challenge%2C_action.JPG) | One figure twists away while a neighbour is still upright. An entire row moving on the same frame would erase that variation. |
| [Raised arms under a bucket](https://commons.wikimedia.org/wiki/File:Doing_the_ALS_Ice_Bucket_Challenge_%2814927191426%29.jpg) and [a street in Bangkok](https://commons.wikimedia.org/wiki/File:Saturday_12_April_2025_Songkran_on_Si_Lom_Road_Bangkok_-_img_03.jpg) | Arm position changes the silhouette around the head. In a crowd, shoulder height and stance carry the gesture even when the face is small. |

[Motion sources](../reference/reactions/SOURCES.txt) and [eye sources](../reference/gaze/SOURCES.txt) include credits and file records. They are observation material. The two movement samples come from CMU 77_09, listed at 60 Hz. [The compiler](../pipeline/people/reaction.py) keeps changes relative to the initial pose, limits the crouch to clear the vest and pack, and compresses the recovery. The shoulder shrug, forced blink and small second closure are authored additions.

### [FICTIONAL] How to edit the response

- [The presentation layer](../code/company.gd) offers a cue to visible outdoor foot groups when debris lifts. It skips indoor and passage views, vehicles, construction crews and hidden or waiting actors. The regular field and the Sandbox use the same path.
- [The pose](../code/people/startle.gd) sets the response delay, side preference, strength, shoulder travel and recovery. A stable per-person choice selects one of two movements. There is no call to the simulation random stream. Neighbouring cues cannot restart a gesture while it is playing.
- [The walker](../code/people/walker.gd) adds the pose above the existing foot contacts. [The arms](../code/people/load.gd) follow the changed shoulders and chest. The [eye shader](../code/people/eyes.gdshaderinc) uses the same timestamp for the lids, lashes and socket. Hiding a performer clears the cue.
- This effect is a short additive animation. It does not add body collision, avoidance or a new movement state. Indoor occupants and the small static figures at distant scale need their own animation review.

[The reaction test](../tests/startle.gd) pairs twenty moving or standing figures with an identical group without the overlay at 30 and 60 Hz. The [field replay](../code/inspection/startle.gd) uses four Sandbox groups and freezes the street between steps. Review the bare eyes as well as the silhouette of the group.
