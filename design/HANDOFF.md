# Rainshadow — handoff to the next harness

**Open `F:\Vibe Coding Projects\Rainshadow` as the workspace.** This is the active game, built afresh. `F:\Vibe Coding Projects\VoxelGame` is the retired predecessor, not the working directory, source tree or build target. This handoff is in `design\HANDOFF.md`. It does not require the previous chat, Python kernel or agent tools.

## Current handoff · December 2026

The Windows RTS now has 16 orders per faction, connected territory income, occupation and fortification, working crews, illustrated production and revised terrain and damage systems. [Rainshadow.md](Rainshadow.md) is the project book. [BALANCE.md](BALANCE.md) explains the editor and game data. [REFERENCES.md](REFERENCES.md) maps art to photos, clips and attribution records. The former player, code and handoff are preserved under `.work/ship18-backup`. The ship18 performance table below is historical.

**[FICTIONAL]** Mark invented game data and simulation code with that exact literal. Keep the marker out of player-facing names, tooltips, the HUD, in-game guide and camera. Unit, view, contact, armor, penetration, timing, health, economy, animation and damage models use game values. A photograph, label, artwork or legacy balance table does not validate a simulation. In JSON retain the `_notice` field. In code use comments at the file or simulation boundary. This includes render approximations and presentation logic. Leave original source files and factual credits intact. `tests/content.py` audits the metadata, runtime code, UI separation, authoring and test sources.

Use **Edit Balance.cmd** or edit `player/balance.json`. Run **Check Balance.cmd** and restart. A sparse patch changes only its listed fields. The editor can save **Full roster** or **Changes only**. **F2** or **Compare forces** shows the 13 ratings for the same class across four columns. The comparison shares the single-entry draft, validation and save path. Use `Edit Balance.cmd --compare` for a direct start. **Base** restores a single field. **Next change** or **F3** selects the next value that differs from the built-in number. It checks all 899 fields, including pending edits. Mint dots identify affected entries and tabs. It preserves underscore-prefixed annotations inside recognized sections, retains the tag, detects external edits and creates `balance.json.bak` before replacement. Changes only drops explicit values equal to current defaults. The built-in source is `data/balance.json`. `Build.cmd` validates the source after import, before export, then copies it only when the player file is absent. A complete existing override masks later source changes. Preserve local edits, preferences and previous builds.

### Paused checkpoint · 20 December 2026 local · codex/groundfall

**Resume on `codex/groundfall` in this checkout.** The user requested a stop here. No build, replay or monitor needs to keep running. This is the source checkpoint for 94, based on `13cbf59`. Main and the installed player are still 93. Keep `reference/canvas/SOURCES.txt` separate. It predates this work. The user authorized continuing pushes to the public origin. After testing the next release, fast-forward main as usual.

**[FICTIONAL] Footing and balance.** [Sources and credits](../reference/groundfall/SOURCES.txt). Open an infantry unit in F4. B cues balance recovery, D cycles eight falls and exits after the last, R repeats the held entry, M exits, C/G/H inspect face, pack and equipment. Space holds. F8 Sandbox uses the ordinary controls. Try two Light hits on the same rifleman, then a Ctrl-click Heavy ground cut under the resting pose. Health rules and balance data are unchanged. The displayed member transfers to a bounded 28-person pool. Hidden and indoor losses skip this transition. The physical approximations use clothing probes, a compressed pack, a 60 Hz pose, a 120 Hz hand load and eight sling spans.

**First task on resume** is visual and motion validation of B, added last. Use a standing, walking and running member. Check lead-foot plant and gather, interruption by an order, both wrists on the carried item, blink timing, cue repeat and the viewer labels. Exercise a nonlethal hit before a loss, including survivors. Add direct tests for these paths. Rerun both Vulkan replays after the B changes. Check lateral rolls and forward landings for clipping of a rifle trapped against a vest, crowded section poses and H/G framing. The last local 96-run proxy sweep had one final overlap above 10 mm, about 21 mm. These probes approximate cloth. They cannot establish perfect mesh clearance. The body animation blends retargeted, sometimes reversed studio motion and terrain corrections. No general-purpose ragdoll or person-to-person collision solver is in place.

The newest headless run passed groundfall, startle, footfalls, posture and catalogue in `.work/check-20261220-233631-84420`. Groundfall tested 80 landings, 16 ground edits and 48 matching pose, head and gear samples across 60 and 90 Hz. Previous passes include audio and the new falls-field Sandbox input test. Earlier successful Vulkan source captures live in `captures/point94b-falls-all` and `captures/point94c-falls-field`. These predate the last motion additions and are local evidence only. No release 94 export, film, atlas, full suite or packaged checks yet.

Use the existing isolated test profile. Run `python -B tests/check.py --replay source --only groundfall startle posture footfalls audio catalogue falls falls-field`. The hidden secondary-display host accepts `python -B pipeline/inspect_player.py falls-all --source --name resume94-falls --reserve-mb 4608 --timeout 900` and the equivalent `falls-field`, `falls-2160` and `falls-field-2160` presets. One Godot process at a time. Do not start Play.cmd or take desktop focus. After motion review, finish the stereo viewer reel, atlas, release build and full checks. The next broader art priorities are the signal and recovery vehicles and the drones.

The baked assets are in Git. Authoring inputs remain under `.work/fall94` or `RAINSHADOW_FALLS`. Use the existing Blender 3.11 Python and `.work/tools/rendering311` dependencies. Run `pipeline/groundfall/groundfall.py`, `pipeline/groundfall/recover.py` and `pipeline/atmos/fall_sound.py` only to rebake. The recovery baker reads the verified c3d 0.6.0 wheel in the cache. Its raw inputs are in `decimo/Push-Recovery-OpenSource/S0_NI`. The other baker uses the CMU ASF/AMC files and the two `bristol25-Segment-*.csv` files. Scratch diagnostics in that cache include `hill.gd` and `kit.gd`. Build.cmd now includes the credits. Preserve the installed player and user settings until ready to export.

### Shipped Windows build

The current Windows player is **release 93**, PCK SHA-256 `609745A248BC7A1241B25AD3D4939A30E3615DAA37858459F9AC8FA5C5C5056F`. The 92b backup and earlier studio plates live under `.work/release-93/`. The balance and display files retained their hashes. [Compare 113 frames](atlas/jets.html) · [Stereo film](atlas/jets/pass.mp4) · [Controls, limitations and rebuild](JETS.md) · [Model, scan, recording and motion sources](../reference/jets/SOURCES.txt).

**[FICTIONAL] Fixed wing.** F4, Right seven times, 1–4. V cycles the passes, C goes to the ground, W looks into the cockpit, L rides inside and Y follows the exhaust. Try R in each view, especially the two seats of the F-4E. Four presses of D still enter the aircraft loss study. Three new CC BY airframes and the refitted CC0 J-10 have occupied cockpits, 29 independent hinges in total, depth-aware exhaust distortion and wing mist. The upper-body clips are two adapted CMU performances recorded outside an aircraft. The gloves, arms, foot position, controls and hose adapt to the seat. The J-10 sound is a composite. Keep collision sections, attachment pivots, damage transfer and the 73-portrait atlas in sync on future bakes.

The jet test covers 6,030 seated poses with a worst measured grip error under 1.6 mm. The packaged Vulkan passes used native TAA and hardware rays. The 16-shot film has 1,456 frames and 2,329,600 samples per channel. The lowest correlation against the captured audio was 0.99909. It uses a fixed simulation rate. All 183 checks in the clean run at `.work/check-20261220-223109-2640` passed, including the 97 installed replays and the earlier 92b footfall case. The initial run exposed four stale local studio images and the old catalogue expectations for fixed-wing controls. The local gallery inputs now match the production cards and the catalogue covers both aircraft families.

The earlier Windows player was **release 92b**, PCK SHA-256 `A4D69F95807C9DFB17D5EAD3940E971853904518C136B0AFC9B8E6875D2CDA33`. The 91 player is backed up at `.work/release-92/player` and the first 92 export at `.work/release-92b/player`. Both existing settings files retained their hashes. [Ground contact](atlas/arrivals.html) · [Stereo film](atlas/arrivals/breakup.mp4) · [Controls and rebuild](AIR_LOSS.md) · [Recording and visual sources](../reference/airloss/SOURCES.txt).

The installed 92b sweep in `.work/check-20261220-203058-111024` passed 177 of 178 checks, including all 93 exported replays. Source `footfalls` exited with Windows access violation 0xC0000005 after the repeated contact assertion. The same test passed four consecutive reruns without edits. The last rerun in `.work/check-20261220-205528-95552` also passed `ruts` and `air_loss`. The original crash remains unexplained. All three packaged Vulkan captures with TAA and hardware ray queries completed on the secondary display.

**[FICTIONAL] Aircraft loss.** Right seven times for jets, eight for helicopters. In F4 choose 1–4. D four times starts a loss. R repeats the same take. V varies control loss, Y follows loose parts and C moves between the field and the aircraft. Use Sandbox for a persistent crater. K holds, F selects the shot and Period steps. The actor leaves the match at the loss tick. The existing vehicle blast moves forward to the new arrival tick. Flight and blade dynamics are visual game approximations. Small drones are unchanged. No balance file change.

When editing a flight mesh, regenerate its `assets/units/flight/debris` sections and contacts with `python -B pipeline/airloss/pieces.py <stem>` afterward. The asset audit checks the original GLB digest and the closure on every fracture. Keep the ordinary paint, glass and per-instance shader parameters. Inspect edge strips after any change to the silhouettes. Braking depends on the low contact region. A section balanced on one corner must still be free to tip. The building solver uses approximate footprints and heights, and a sliding section can cross a narrow object. Only the match owns damage to buildings and terrain.

The preceding Windows player was **release 91**, PCK SHA-256 `D98DDCAF655B5BB118834F336C7819B8E30519299ABF37340C465FF1C7699A3A`. The 90 player is backed up at `.work/release-91/player`. Both preference files kept their hashes. [Open the 4K comparison](atlas/rotors.html) · [Stereo film](atlas/rotors/flight.mp4) · [Regenerate the artwork](ROTARY.md) · [Sources](../reference/rotary/SOURCES.txt).

**[FICTIONAL] Rotary wing.** F4, Right eight times, 1–4. V changes between an airborne pass and a complete start, climb, circuit, landing and shutdown. W selects either canopy, L the seats or controls, Y the two hubs and C the ground or elevated tripod. R changes station, Space freezes and F3 clears the frame. The same real-time blade, crew, wash and audio systems run in the match. The startup circuit and the camera stations belong to F4. No match data changed. Release 92 superseded this earlier loss behavior. In release 91 the live field moves a lost aircraft directly onto its resting point, and D in F4 still cycles the three surface damage states before reset.

All 174 checks have passing results, including 90 packaged replays. The full run at `.work/check-20261220-185347-4672/report.txt` passed 173 immediately. The catalogue expected no buttons for aircraft. It now checks the helicopter captions, key hints and dimensions, and passed at `.work/check-20261220-191058-2296/report.txt`. The three native 4K and one stereo packaged captures are under `captures/release91-rotors-*`. The baseline is `captures/before91-rotors-pair`.

The preceding Windows player was **release 90**, PCK SHA-256 `8EFD27247E54639CD0B73C09A43FBE7125163D69F70A10BA4A7AC14ADC10E5EA`. The 89b player is in `.work/release-90/player`. The installed balance and display settings retained their hashes. [Open the patrol gallery](atlas/patrols.html) or [watch the stereo film](atlas/patrols/round.mp4). The packaged RTX captures are `captures/release90-patrols-2160`, `captures/release90-patrol-report-2160` and `captures/release90-patrols-film`. All three ran at native resolution with TAA and ray queries. The gallery passed the offline Edge check at ten sizes with 124 stills, 13 film shots, five event jumps and 24 split views. The stereo encode retained all 1,051 frames. The lowest measured per-channel correlation to the captured audio was 0.99714.

All 168 release cases have passing results, including 86 packaged replays. The full run in `.work/check-20261220-164920-15844/report.txt` passed 166 on the first attempt. Two tracked-only tests now check the tracked flag before looking for a belt or a separable turret. Both and the shared traverse test passed in `.work/check-20261220-165644-112132/report.txt`. No runtime change was needed for these two test fixes. The final checkout audit is `.work/local90d.log`.

**[FICTIONAL] Patrol cars.** [Controls, modelling, motion and rebuild](PATROLS.md) · [Source record](../reference/patrol/SOURCES.txt). From F4 go Left three times. Press V then H to follow the roof, W C R R for the passenger seat, Y for a wheel or D four times for a loss. The four GLBs, tyre bakes and anchors come from the patrol pipeline. Never regenerate them with the former utility truck builder. The rotating station now uses `Mount.POINTS` for vehicles 130–133 alongside the eight tracked mounts. Keep the loss types separate. The seat solver belongs to the tracked bodies. Wheeled mounts follow `code/column/roof_loss.gd` against the sampled salvage roof. The F4 mixer must resume *before* the first step of a replay. Avoid firing an extra effect during normal matches. The driver’s seated motion is a fitted upper-body performance. Only 130, 132 and 133 have roof crew. The three reports and paired motor loops are shared across all four. The ratings are unchanged.

The preceding Windows player was **release 89b**, PCK SHA-256 `6919CE73B1A1233AFB744E5E556A28DAAC6FA57129BC17D1FC3081E42AE3B625`. The earlier player is in `.work/release-89/player`. The first 89 export, before the doorway camera correction, is in `.work/release-89b/player`. The balance and display files kept their hashes. All 165 cases passed, including 83 packaged replays. See `.work/check-20261220-150548-51472/report.txt`. GPU evidence in `captures/proof89b-porters-2160` and `captures/film89b-porters-film` used native resolution, TAA and hardware ray queries. The [offline study](atlas/porters.html) passed 40 full-frame loads, five chapter and event jumps, 16 pairs, frame stepping and ten browser layouts.

**[FICTIONAL] Finishing a wall.** [Crew controls, sources and rebuild](FORTIFY.md) · [Credit record](../reference/people/SOURCES.txt). F4, Tab, P follows the worker. H for hands, N for the other side, C for the whole building, R to replay and Space to hold. In F8 enter with G and a vacant house, then U. CMU 113_26 and 143_13 drive the approach and lowering. Keep both glove seams registered to the scanned end pieces. The width of each load stays fixed. The hands and row share the same compression and contact clock. The crew hands back the same triangles, then walks inside through the actual entrance. Other pieces use the room clock. The soft landing is a fitted displacement. Keep the route clear of angled bay fronts and retire actors if visibility, occupants or construction change. Use `tests/delivery.gd`, `tests/return_walk.gd`, `tests/sites.gd` and both porters replays. No change to occupancy, combat ratings or cost.

The preceding Windows player was **release 88**, PCK SHA-256 `AA248E05F176D3FB096D614C8C27108F8D2D9A4E8580A1B28D623D18071F6F5D`. The previous export lives in `.work/release-88/player`. The installed balance and display files retained their hashes. All 162 cases passed, including 81 packaged replays, as recorded in `.work/check-20261220-140346-67684/report.txt`. See `captures/proof88-{carriers,road-report}-2160` and `captures/film88-carriers-film`. The [comparison](atlas/carriers.html) runs offline. It includes native 4K detail, registered pairs, an in-game stereo film with ten chapters and six event jumps. The exported captures used TAA. The comparison and controls passed the offline Edge checks at ten sizes.

**[FICTIONAL] Rocket trucks.** [Controls, limits and rebuild](CARRIERS.md) and [supplier record](../reference/carriers/SOURCES.txt). In F4 from the first section go Left twice. V stops to raise and turn. H follows the lift, R switches views, Space holds a pose. W then C looks into the cabin. R cycles the interior. Y and L show wheels and lighting. D four times loses the vehicle and R replays the loss. In F8 place the rocket group, select with V, hover in Fire with F, Shift-click, Period to step and K to resume. The source animation follows the display pose while the edit takes effect immediately. Keep the rack and lifting pins in the same coordinate system as the contact surfaces. The four models share the release clock with both ends of the visible flash and the stereo review. A damaged rack can jam or hit its support. Its separate visual motion does not alter combat balance.

The preceding Windows player was **release 87b**, PCK SHA-256 `1A1785EF399D8D6ECD49E9A4FF2EB80CDD8DD93A7972F1552D6EC5046227568E`. The release 86 backup lives in `.work/release-87/player` and the initial 87 export in `.work/release-87b/player`. Balance and display retained their hashes. All 159 cases passed including 78 packaged replays in `.work/check-20261220-122322-67208/report.txt`. The first run caught a short playback button and reduced-size field stills. This build includes the wider controls and a Low preset test. The corrected export passed the content audit and the offline browser checks. See `captures/release87b-posture-2160` and `captures/release87-{posture-film,foot-report-2160,foot-film}`.

**[FICTIONAL] Loaded movement.** [Review the two films](atlas/posture.html), [source and fitting notes](POSTURE.md) and [credits](../reference/people/SOURCES.txt). F4 infantry, U for Low, H to follow, wheel for distance, R for the next member and Space to inspect the feet or hands. In F8 place a rifle section, select with V, hover in Fire with F, Shift-click, Period for a frame and K to resume. CMU 136_09 and 136_10 drive the low walk and the changes of height. Keep the foot phase tied to travel and fit both glove meshes when changing equipment. The face and shoulder reaction runs before the crouch. Visibility of a teammate can delay a member's shot animation. The Sandbox ground edit still happens on the click.

The preceding Windows player was **release 86**, PCK SHA-256 `F6DB3DF4DB339FEEFF566EC686B101FDCB7B736081C64327A86B454D59905777`. The release 85 backup is in `.work/release-86/player`. The balance and display files kept their hashes. All 154 cases passed across two runs including 74 packaged replays. See `.work/check-20261220-110804-3208/report.txt` and `.work/content86.log`. A temporary folder had restricted the atlas stills to the exporter account. The corrected [exporter](../pipeline/column/links_review.py) stages each file beside its destination. The regenerated files passed the same content test and offline browser checks under the desktop account. See the packaged 4K and 1080p TAA and hardware ray query runs in `captures/release86-links-{2160,film}` and `captures/release86-shoes-2160`.

**[FICTIONAL] Track damage.** See [the film and street comparison](atlas/links.html), [build notes](LINKS.md) and [sources](../reference/loss/SOURCES.txt). F4 tank or artillery, Y and R for wheel choice, D four times, U for the three outcomes, R to rewind. F8 Fire can mark a moving hub or a single shoe. The release happens on vehicle loss. It can open one end of one loop and free a short middle strip. Keep the CPU profile and the shader lookup in step. The fixed-step pin solver samples the guide and changing ground, without testing each shoe against other vehicles or buildings. Preserve the upright thin panels on the 2S19 when rebuilding the separation groups.

The preceding Windows player was **release 85**, PCK SHA-256 `76ADAEA409A2438BBD0C4B3D3A51B7E49BD879B47EBE7CDE5B0080E3B0C4F57C`. The release 84 backup is in `.work/release-85/player`. Balance and display settings retained their hashes. All 150 checks passed including 71 packaged replays in `.work/check-20261220-102117-97384/report.txt`. The native 4K and 1080p film runs passed with TAA and hardware ray queries. See `captures/release85-loss-{2160,film}/run.txt`.

**[FICTIONAL] Tracked losses.** Start at [the comparison page](atlas/loss.html) and [the motion and rebuild notes](LOSS.md). The [credits](../reference/loss/SOURCES.txt) include the adapted scan, metal maps, field recording and photo studies. F4 tank or artillery, D four times, H to switch between seated, caught and free, C to inspect the ring and R to repeat. The live rig and shader keep the gun, carrier, mounted trim and cosmetic wounds together. `separation.gd` integrates contact against the deck and the height field. Keep `collar.py`, `seating.py`, `sockets.gd` and the traverse anchors in sync. Include the six surfaces in `socket.glb`. A fixed slope batch and the viewer replay cover all eight vehicles. The enclosed interior is shared artwork and the loose parts do not collide with other vehicles or buildings. Open the review page with its adjacent assets. Its 720-frame stereo film, 32 full-resolution details and eight slider pairs passed offline checks at nine widths.

The preceding Windows player was **release 84**, PCK SHA-256 `252C3ABD582D5D8641E42BC9BBEE88FBF9AB90BC4F5DF3B42E284E6CD304BD3A`. The release 83 backup is in `.work/release-84/player`. Both player settings files kept their hashes. All 147 cases passed across two runs, including 69 packaged replays. See `.work/check-20261220-093731-85888/report.txt` for the full run and `.work/check-20261220-095018-59404/report.txt` for the catalogue, traverse and packaged guns rerun. The catalogue now checks four controls for both tracked roles and the slow skin check keeps its wall clock deadline on the dummy renderer. The native 1080p, 4K and movie runs passed with TAA and hardware ray queries. See `captures/release84-guns-{1080,2160,film}/run.txt`.

**[FICTIONAL] Self-propelled guns.** Open F4, choose artillery and switch forces with 1–4. V starts the exercise, H follows the mount on either tracked role and Y plus R follows the running gear. See [the four models](ARTILLERY.md), [seven camera angles](atlas/guns.html) and [the art and sound record](../reference/fleet/SOURCES.txt). The review shares local CSS and playback code with the tank page. Keep the 3- and 5-piece rigs in `code/column/traverse.gd` in sync with picks, wear, motion, shadows, wreck origins and the hardware ray scene. Bake the four guns with the offline Python tools including manifold3d 4.0.0. Camera cues and smoke are cosmetic. A match or Sandbox hit may happen before the visible gun catches up to its order. Gameplay values and the editable balance file did not change.

The preceding Windows player was **release 83**, PCK SHA-256 `DE4B4EEC07E77A05C8866745A98F66D52FF0AA1138111611DF2D201EA8932F9C`. The release 82b backup is in `.work/release-83/player`. Both player settings files kept their hashes. All 145 checks passed, including 67 packaged replays. See `.work/check-20261220-084246-124208/report.txt`, `captures/release83-roll-2160/run.txt` and `captures/release83-roll-film/run.txt`. Native TAA and hardware ray queries were active.

**[FICTIONAL] Street contacts.** F8 → I → K runs a tracked vehicle through a street. Period steps and right-click orders a second pass. I cycles the three lanes. See [Under the tracks](ROLLOVER.md), the [film with the actual 13 × 29 compression field](atlas/roll.html) and [credits](../reference/rollover/SOURCES.txt). The model is in `code/sim/crossing.gd` and `folding.gd`. Keep the two route maps, moving contacts, wheel support, dent textures, glass and closed ray proxy aligned. The mesh baker uses the same car files as the undamaged fleet. Use the rollover, drive-lane and drive-film checks after changing the contact model. The capture code samples after each draw. Rebuild the film and its map together. Fine branches and debris may intersect. Buildings and other moving units have separate collision rules.

The preceding Windows player was **release 82** (82b regenerated replay checks), PCK SHA-256 `84E1EE2ED0570CE64BF2242992EB83ED5DA142E17BA999FE517F63AD6637D8FD`. The release 81b player is under `.work/release-82/player`, the first 82 export under `.work/release-82b/player`. All 142 checks passed, including 65 packaged replays. See `.work/check-20261220-075913-16720/report.txt`, `captures/release82-fleet-2160/run.txt` and `captures/release82-fleet-film/run.txt`. The two local settings files retained their original hashes. The footage and matched comparisons use the initial release 82 export. Only validation code changed in 82b.

**[FICTIONAL] Tracked vehicles.** See the [rebuild notes](FLEET.md), [four matched comparisons, full-resolution images and stereo film](atlas/fleet.html) and [model, recording and photo provenance](../reference/fleet/SOURCES.txt). F4 → tank → 1–4. V runs the firing exercise, Space holds it, Y and R inspect the running gear. Use D and C for visible damage. In the F8 sandbox, select a tank and press F to aim the turret with the pointer. The edit applies at the click even while the turret is catching up. Use a separate inspection for other moving targets. The new rigid body groups share surface and shadow data, with separate pick trees for hull, turret and barrel. Rebuild the body mesh, station, running gear, breakup groups, anchors, ray picks and UI cards together. Verify `traverse`, `fleet`, `fleet-film` and a native close-up. The photos and named variants guide visual interpretation. The ratings stay in the editable tables. The other tracked battery vehicles still need their own geometry and traverse pass.

**[FICTIONAL] Body movement.** [Movement under load](MOVEMENT.md) includes [both films and the 4K stills](atlas/movement.html). Open F4, select a foot unit and choose Drill or press V. H follows the kit and zooming out in the drill shows the full body. The normal M controls remain available. In F8 use Ctrl and Shift on a patch of ground next to a foot group and period to step. Responses are visual only. The field controller retains foot placement, gaze, double hand constraints and pack damping. Crew work and indoor poses have separate constraints. Keep the motion archive out of Git. Use the [people record](../reference/people/SOURCES.txt) and run `pipeline/people/transitions.py` and `pipeline/people/reaction.py` for a rebuild. Verify transitions, startle, carriage, gestures, passages, the drill and street replays and a frozen close-up with uncovered eyes. The 77_09 reaction source is listed at 60 Hz. The gait transfer sources use 120 Hz.

**[FICTIONAL] Structural damage.** See [Where the wall gives way](FRACTURE.md) and [the motion comparison](atlas/fracture/corners.mp4). Heavy hits now use visible surface triangles, accumulated wear and a graph of grounded contacts. Ruin finishes the plot. F4 Damage runs the same support graph in a private loop. The native solver uses local terrain and 50 Hz integration over four seconds. The portable path does not couple neighbours. The dust, chips and small fracture ends are cosmetic. Thin pieces can still intersect and a large collapse costs synchronous work. Check both streaming and late second hits before adjusting the graph. Art and inspection commands are in the linked notes. Source photographs are local under `.work/struct83`. Include the [credits](../reference/fracture/SOURCES.txt) in builds.

Build the extension with `pipeline/grade/build.cmd` and import the project headlessly before testing from a fresh checkout. The terrain extension also owns the debris and ray silhouette solvers. Run `tests/fracture.gd` with and without `--script-ground`, the rays tests and the hidden secondary-display replays `fracture-2160` and `fracture-load`. The 4K packaged comparison on release 80 passed with TAA and hardware ray queries. In the 1080p stress replay, 1,319 pieces cost 34.6 ms for native motion and 11.4 ms to deposit. Input through three draws took 146 ms cold. The local hit removed 84 directly and 171 through support loss in nine waves. Follow-ups during and after motion both passed. See `captures/release80-fracture-load/run.txt`. Keep player preferences and balance files intact.

Next user priorities include closer matches to each remaining vehicle, continued improvements to recorded movement, vehicle damage and higher quality cloth. The vehicle cloth study remains separate.

**[FICTIONAL] Infantry kit.** [Costume and glove notes](COSTUME.md) describe the four CC0 prop meshes, motion and reproducible art build. In F4 select a foot unit and use H to follow the kit, R to change person and M to change pace. Rebuild the glove assets when changing meshes. Preserve both [source records](../reference/costume/SOURCES.txt) and distribute `credits/costume.txt`. Verify both draw levels in `carriage` and the `costume` and `costume-film` replays. The figures share fitted bodies. No gameplay data changed.

**[FICTIONAL] Anti-aliasing.** [The slow pan](SAMPLING.md) compares the same field at native resolution with MSAA, TAA and FSR 2. High and Cinematic now default to TAA. The `sampling` replay walks through the menu at constant quality, Fast, Cinematic, reset and three held views. The `sampling-2160` and `sampling-1080` captures include uncompressed crops and camera orientations for `pipeline/sampling.py`. Check the moving roof and a view over trees. Fast remembers the mode and runs FXAA. Normal and dark unaided views remain free of grain.

**[FICTIONAL] Snow on buildings.** [Roofs in winter](WINTER.md) follows the roof line, ice, installation progress and powder through two separate edits. Compare [34 native 4K views](atlas/winter.html) or play [the 17.9-second stereo film](atlas/winter/fall.mp4). Use Tundra with Clear or Rain, or Snow over another landscape. From F8 hold the first change with Shift-click and use period to step. Try F4 → Tab → Structures and D for the collapse cycle. Run `winter`, `billows`, `shaders`, `winter-720` and `winter-film`. The native `winter-2160` comparison covers the close profile, different roof shapes and a worksite. `pipeline/hamlet/snow.py` consumes the loose panel survey. The compressed ICE2 files are ready for export. The loose snow layer in `code/atmos/drift.gd` takes its initial velocity from the moving panel and its destination from the growing rubble. Check for piles left in the air after a new edit and for stale clumps after the automatic F4 loop. The workshop keeps a separate surface. Held Sandbox impact sounds resume at the current field time. See [the first-edit timings](ENGINE.md#fictional-moving-the-first-edit-off-the-busy-frame) for native frame peaks and the effect of tracing.

**[FICTIONAL] Under the smoke.** [Follow the five shots](PLUMES.md), open [nine matched 4K pairs](atlas/plumes.html) or watch the [18-second film](atlas/plumes/lift.mp4). In F8, use Shift-click for an edit, K to hold, period to step and C for Inspect → Wide → Return. The camera stores the contact even after a vehicle retires. C works through F3. F9 moves the key and shadow around a frozen column. Only active F7 night vision uses camera grain. `code/atmos/billows.gd` shares the event clock and the older drifting sequence with `plume.gd`. Keep the three shaders together with `plume.gdshaderinc`. The `veil.gd` pair must follow the ray filter and finish **before** the motion shutter develops. Reversing this can bring back hidden windows in the smoke. High and Cinematic use a shared 112³ flow texture and a pool of eight sources. Fast keeps the lightweight effects. The short F4 view uses the same materials. The player includes the 19 study credits. The raw stills and clips stay local. The [aircraft cache](ENGINE.md#fictional-aircraft-loading) starts empty and warms models during production or card hover. Run `hangar wear air` after changes to `code/flight/hangar.gd`. The hidden GPU runner records peak process commit in `memory.txt`. During other work `--reserve-mb 2304` can stop the hidden replay if the sampled Windows commit margin gets too small. [Regeneration and replay commands](PLUMES.md#repeating-the-review) cover the seeded field, archived source comparison `captures/matched75-plumes-2160`, packaged `release75` captures, a fixed-time orbit and the separate native timing and lighting checks. [Frame measurements and limits](ENGINE.md#fictional-volume-lighting) include the eight-source view. Recheck both the clear and obscured facade under Hybrid if the compositor order changes.

**[FICTIONAL] Wheel contacts.** [Off the rim](TYRES.md) includes [nine 4K pairs](atlas/tyres.html) and a [four-part film](atlas/tyres/roll.mp4). Use **F4 → Y**. **R** advances the station and replays the release after a wreck. **D** applies damage. **W** is labelled Glass to fit the new Tyres control. Capture each hub before changing its mesh, then keep the last pressure, angle and paint state through the first frame. The loading sheet draws one unregistered model for a frame to prepare the shared pipelines. Run `pipeline/column/metal_streams.gd` headless after changing the rim, sheet or any salvage geometry. The ray pass needs the exact same vertex and index order. Keep the paired cameras in `captures/prior74-tyres-2160`. Test `tyres shaders wear wreckage paint ruts rubble catalogue tyres-720 tyres-film` and the hidden Vulkan runs `tyres`, `tyres-2160`, `tyres-film`, `native-tyres` and `scrap-2160`. The clearance sweep covers 192 releases. It checks final panel bounds and does not guarantee collision-free motion.

**[FICTIONAL] Productive back lots.** [Beyond the back door](YARDS.md) covers the [4K pairs](atlas/yards.html), [four moving cuts](atlas/yards/release.mp4), source material and rebuild steps. Use **F8 → Yards**. Keep the gardens survey after streets and utilities, preserve the independent lot seed, and keep each parking stop aligned with its painted line. At an entrance skip the visible stone and gully after sampling their seeded paint. Skipping a whole step changes the later drain and hatch positions. The yard tests compare every road cover before and after the parking survey. Solid stock uses negative IDs in `Ground`. The survey never writes to the original room IDs. The packer stores the complete CPU surface and local indices for each detachable part. Duplicate the offsets and the cloth positions before mutating them. Repeated hits share the original mesh. Keep the 120 Hz rolls, 60 Hz strips, and instant settling in agreement. Check `yards coatings street_rays borders preview roofline shaders yards-720 yards-film`. The hidden display runs are `yards`, `yards-2160`, `yards-film` and `native-yards`. Preserve the original comparison cameras in `captures/prior73-yards-2160`.

**[FICTIONAL] Sky and valley.** [Over the ridge](SKY.md) covers the [comparison](atlas/skyline.html), [film](atlas/skyline/day.mp4), source credit and build steps. **F9** in F4 or F8 opens the daylight strip. Calendar edits refresh the sky, reflections, lamps and windows without advancing a held field. F4 restores the original offset on leaving. Preserve this in `daybar.gd`. Keep the lower bank projection in `cloudshade.gd` and `banks.gdshaderinc` in step. `ridge.py` uses the same 564 by 300 strips as `hinterland.gd`. Regenerate the ridges and root transforms together if the grid changes. Retain the simple alpha cut for distant trees. Sample coverage on that layer left dark single-pixel gaps at 4K. Preserve the matching release 71 cameras in `captures/prior72-skyline-2160`. Test `sky_clock shaders skyline skyline-film` and inspect the same views at 720p and 2160p on the hidden second display. The local raw archive has 31 entries. Keep the 4K images and lunar source paths in the [credit record](../reference/sky/SOURCES.txt) if rebaking the sky.

**[FICTIONAL] Fitted headgear.** [A closer fit](HEADWEAR.md) links the [4K pairs](atlas/fittings.html) and [motion study](atlas/fittings/fit.mp4). In the F4 portrait and pack views right-drag pans and right-click centres. Switching people keeps the crop. Preserve the matched earlier cameras in `captures/prior71-fittings-2160`. In CUSTOM0, tags 16 through 29 describe the covers, straps and headsets, with the resting position in XYZ. The new geometry is in `pipeline/people/headwear.py`, `headwear_parts.py`, `headsets.py` and `retention.py`. Use `python -B pipeline/people/textile.py --covers` to refresh the cap quadrant only. Use `python -B pipeline/people/nape.py` for the shared hairlines. Reimport the field actors and builders after changes. Refresh the twenty cards as below. Check the cheek beside the slider on all four cuts. Run `headwear eyes textiles portraits carriage shaders catalogue fittings fittings-film tailoring`.

**[FICTIONAL] Portraits.** [In a blink](PORTRAITS.md) links the [4K pairs](atlas/faces.html) and [film](atlas/faces/gaze.mp4). Preserve the earlier cameras in `captures/prior70-faces-2160`. In CUSTOM0, tags 12 and 13 mark upper and lower lashes, 14 marks the moving lid with distance encoded in the fraction. XYZ holds a displacement in portrait coordinates. Preserve the paired rims when changing the head in `pipeline/people/lids.py` or `tailor.py`. Rebuild the three linear fields with `python -B pipeline/people/groom.py` and `python -B pipeline/people/iris.py`. Re-export the four crew and four builder files after geometry changes, reimport and refresh the twenty infantry cards as below. Run `eyes portraits textiles joinery actors carriage shaders catalogue faces faces-film` and check a close side view under the brim. The additional surface detail sticks to the face. Keep the camera grain exclusive to active night vision.

**[FICTIONAL] Foot studies.** [Packs and straps](PACKS.md) links the [4K pairs](atlas/packs.html) and [walk cycle](atlas/packs/load.mp4). Keep the original capture `captures/prior69-packs-2160` as the baseline. The three Pack sizes are skinned parts of each crew mesh. Their names in `pipeline/people/tailor.py` must agree with `walker.gd`. The cuts are in `pipeline/people/luggage.py`. Leave the old separate roll off the loaded actor. The shader reads the tab fraction from vertex alpha and the surface, tooth or strap type from CUSTOM0.w. Preserve both in the exporter. `python -B pipeline/people/yarn.py` regenerates the three fabric fields. Export the four crew models in background Blender and import before rebaking the twenty infantry portraits (0, 1, 10, 11 and 12 per house). Refresh the matching PNGs under `design/studies` along with `assets/cards.bin`. Use `luggage textiles carriage catalogue shaders packs packs-film` to check the new poses and controls. A normal game build needs no Blender.

**[FICTIONAL] Terrain sampler and lighting.** [Live ground edits](ENGINE.md#fictional-live-ground-edits) records the 4K benchmark and build paths. Keep `pipeline/grade/surface.hpp`, `code/terrain.gd`, `city_plan.gd` and `relief.gdshaderinc` in sync. Build.cmd compiles the C++ extension automatically when the Visual Studio x64 tools are available. Ship the generated `rainshadow_grade.dll` with that player. No compiler is needed to play. A clean checkout also builds with script contacts alone. Check `grade street_rays curb banks earthworks borders debris woodland` and compare `native-cuts` with `native-cuts-script` on the hidden display. Keep GPU-only particle trajectories out of the fixed ray cache. Use `local_street` on fixed replacement patches and `shader_debris` on transient vertex animation. Keep the full neighbourhood refresh for structural changes.

**[FICTIONAL] Broken pavement.** [City crossings](CORNERS.md) include paired 4K frames, an [interactive comparison](atlas/corners.html) and the [two cuts](atlas/corners/crossing.mp4). Keep the four arm bits, cell origin and ramp profile in `city_plan.gd` and `relief.gdshaderinc` in step. The junction table sits between the 4096 terrain cell headers and the City road lists. Preserve the CPU transform cache for held frames and headless tests. The kerb update must follow the presentation clock. Driveway meshes subdivide once from their original corners. The next cut samples the same undeformed heights. The hanging seal only belongs on a substantial paved rim. Exercise `curb shaders debris corners-720 corners-2160`. The local baseline is `captures/prior68-corners-2160` from release 67 source with inspection cameras. Retain the earlier side of the viewer.

**[FICTIONAL] Street lights and lines.** Use **F8 → Streets**. The [street notes](STREETS.md) cover all twelve pictures, the [reel](atlas/streets/release.mp4), source credits and replay commands. Placement uses a separate random sequence at the end of the street pass. Preserve both foot heights on rotated spans. Released wires use the visual clock. Quiet updates place them directly against the sampled ground. A new building clears affected fixtures. Moving supports enter the hardware ray scene, the thin wires stay rasterized. The camera checks the actual surviving roof bounds and caches nearby crowns. A clock edit while frozen refreshes the sky immediately. The Scenery, Streets and Yards cards share the 6 × 8 PNG in `assets/scenery.bin`. Regenerate with `scenery-art` after model changes.

**[FICTIONAL] Hands and clothing.** F4 → Structures → Motor pool → J or B → **H**. Space holds the worker, O changes lens and the wheel moves closer. The [four pairs and eight close views](atlas/workwear.html) use the Windows player's Clear frames. Preserve `atlas/optics/*-clear.webp` as the earlier side. [Work crews](JOINERY.md) lists the rig checks, thirteen photo credits and build steps. The open glove and bind lengths use UV3 and UV4. Keep the two shape keys when re-exporting the four builders. Keep `pipeline/people/cradle.py` and `code/people/joinery.gd` wrist positions and orientations in sync. Test with `textiles joinery tailoring` including `--replay source`. Native inspections are `tailoring`, `tailoring-2160` and `lenses-2160`.

**[FICTIONAL] Camera lenses.** [Field, Cinema and Clear](OPTICS.md) and the [4K comparison](atlas/optics.html) describe the native camera choices and sources. F5 sets the lens. O cycles it in matches and studies, including held poses. Keep the lens applied while the study clock is stopped. Check `lens lenses lighting frames-720 joiners`. The native runs are `lenses`, `lenses-2160`, `light-720` and `light-2160`. The archived earlier work frames live under `design/atlas/joinery` and are reused in the lens viewer. Keep those files when updating either gallery.

**[FICTIONAL] Ground cover.** Use [the matched roadside views](atlas/verges.html) and [the implementation notes](VERGES.md). `code/growth/verge.gd` builds regional plants and the eight-layer blade texture. `habitat.gdshaderinc` is shared with the terrain to align moisture bands and contacts. Keep the bend attributes, root coordinates and pressure atlas together. Exercise `shaders understory ruts woodland meadow` and the native `meadow`, `meadow-2160` and `deposits` runs. The wide City lens sees a rooftop. It is useful for checking that walls and roofs keep the same registration across changes to low vegetation. Time a separate real-time replay with the same graphics preset.

**[FICTIONAL] Wall motion and rubble.** [Scrub the paired movies](atlas/fall.html) and [read the capture notes](COLLAPSE.md). The motion atlas supplies 141 keys to falling faces, lighting proxies, dust and offline previews. Keep the F4 parent until the clip ends. The two settlement stages for each large shell use separate meshes and grades. Rebuild the full set after changing a material recipe or the settlement exporter. `scrap_material.py` dresses the settled hulls, `scree.py` builds the height field, and `ride.gd` fits the suspension along the tilted axes. Check both sides of each crossing and verify replacement plots. Run the two deposits replays and the workshop study on a hidden secondary display. Clip and still preparation lives in `pipeline/hamlet/fall_atlas.py`.

**[FICTIONAL] Wall lighting preview.** F4 → Structures → K shows a bare wall finish. It has no building damage record. Keep the separate mesh path in `code/rays/scene.gd` and exercise all 21 finishes with `tests/coatings.gd`. A release visual pass once hid a script failure until shutdown. Check both `engine.log` and `console.out` after the process returns. The corrected source and player completed `fix62-workshops` and `release62b-workshops` cleanly. The `meadow` and `meadow-2160` replays hold each map for three views that depend only on road layout and grade. The unaltered verge comparisons are in `captures/release62b-meadow*`.

**[FICTIONAL] Rooms and indirect lighting.** See [the room index](atlas/rooms.html), [the layout and rebuild notes](INTERIORS.md) and [the timing comparison](ENGINE.md). `pipeline/hamlet/bays.py` fits 24 uses into 108 spaces after a wall loss. The paired meshes share material groups 27–31 with the moving pieces. The pane support table includes the new furniture. When rebuilding, update `open`, `loose` and `glass.bin` together after registration. Exercise the `bays-720` packaged test and the `bays`, `bays-2160`, `bays-light` and `bays-film` hidden replays. The lighting change filters incident light in the active frame. No 2D grain or frame history was added.

**[FICTIONAL] Body paint, cloth and paving.** [Surface details and sources](SCATTER.md) include the [before and after viewer](atlas/salvage.html) and the capture commands. A Sandbox click can pin a cosmetic mark to the body. Rebuild `pipeline/column/picking.gd` after changing any original chassis mesh. The `paint` test compares every generated face. `pipeline/column/breakup.gd` bakes the prepared parts. Use `-- --cloth-only` for changes confined to `gather.gd`. Recheck `paint wear wreckage debris billows shaders scrap` and the movie before signing off. Loose parts use a shared appearance clock. Pressure, HP and income are separate.

**[FICTIONAL] Broken ground.** [Soil and timing](EARTH.md) covers the F4 study, the [paired comparison](atlas/earth.html) and run names. The chipped surface is in `code/terrain/clod.gd`. The supported undercuts are in `code/terrain/ledge.gd`. Keep the shared arc in `code/atmos/trajectory.gdshaderinc` and the landing delay in sync with `billows.gd`. The short grain trail lives in `sift.gd`. Exercise `shaders banks debris sift billows bankfall` and the filmed parked-car replay after changes. F4 shares the terrain material with the field. Its first cut and overlap stay in a private edit history. The local recordings and native captures are outside Git.

**[FICTIONAL] Street vehicles.** [Parked cars](PARKED.md) records the matched captures, photographic sources and authoring commands. The geometry compiler is `pipeline/hamlet/parked.py` and `coachwork.py`. Use `pack.gd -- parked` for the engine resources. Surface 0 carries opaque paint, trim, lamps, seats and wheels. Surface 1 carries transparent panes. `code/hamlet/parking.gd` fits the four road samples. The shared fold shader moves the shell and glass together. Glass release uses the facet tables in `code/hamlet/glass.gd`. Preserve `plot`, `car_panes` and UV2 tags when rebaking. Test parking, destruction, glass, lamps, shaders, parked, wet-drive and coatings. Check the intact and damaged street cars with the parked replay and Hybrid with gloss.

**[FICTIONAL] Joinery.** [Work crews](JOINERY.md) links the licensed inputs, 4K stills, [paired review](atlas/joinery.html) and offline recipes. **F4 → Structures → Motor pool** opens a looping workbench with **J** and a delivery with **B**. **L** follows the climbing worker. These views have an independent site clock. `code/people/joinery.gd` holds the measured palm frames, workpiece axes, strike times and four remaining pin heights. Keep `pipeline/carpentry.py`, `code/fieldwork.gdshader` and `code/hamlet/worksite.gd` in sync. `pipeline/people/tailor.py -- workwear` in background Blender exports four builders. `pipeline/workwear.py` fits their accessories. `python -B pipeline/fieldwork.py --joinery` rebakes the wearables, bench, hammer, timber, rack and platform. Keep the handoff surfaces stationary. Refresh the receiver harness with `pipeline/raised.py` if the vest changes. `pipeline/atmos/mix.py --joinery` edits the original archive into nine contact samples. Check `joinery loading delivery sites audio catalogue joiners` before packaging. Preserve the 738 historical frames when adding new angles to the inspection.

**[FICTIONAL] Motion.** In F4 Units, use **M** on a person or group for Auto, Walk, Run and Rest. Keep the same walkers in view as their pace changes. Space holds the exact pose until playback resumes. `code/people/walker.gd` integrates the secondary motion. `code/people/load.gd` poses the arms and sets the shoulder attachment. `python -B pipeline/fieldwork.py --carried` rebakes the four decorative silhouettes without touching the rest of the crew artwork. Run `python -B tests/check.py --only carriage stride --replay source` after changing the rig. The placement test inspects weighted glove vertices as well as wrist transforms.

The [native 4K still](atlas/stride.webp) and [local movement clip](../captures/release55-stride/stride.mp4) come from release 55. For another clip, with a secondary display available, use `python -B pipeline/inspect_player.py stride-film --name walk-review` and `python -B pipeline/reels.py stride walk-review` with FFmpeg on PATH. Choose a fresh folder name each time. The 30 Hz review uses a fixed viewer clock. It measures animation timing. Use a real-time performance run to measure GPU load.

**[FICTIONAL] Time and optics.** `code/sky_clock.gd` owns the four starting times and cycle lengths. Deployment defaults to 48 match minutes per day. Choose 24, 48, 96 or Fixed. The sun, building lights, HUD and soundscape follow the same clock. F5 or F7 toggles automatic night vision. In `art/emulsion.gdshader` only the intensified image uses moving grain. Debanding dither is disabled in the viewport and project. Use `tests/sky_clock.gd` and the light and final-weather inspections to check this.

**[FICTIONAL] Destruction sandbox.** Choose Sandbox or F8 from deployment. `Match.setup(config,true)` creates a private session with human control of every roster. `code/sim/sandbox.gd` owns the placement checks, impact fractions (`LOSS`) and ground effect sizes (`CUT`). Click a model or scenery to test it. Ctrl-click bypasses visible objects to reach ground. `code/sandbox_pick.gd` checks the current view against simplified volumes, animated people, architecture, spans and tree stands. These are coarse picks, especially for aircraft and trees. A projected selection is the fallback at a distance. Shots need no emitter. The optional streak from a selection is cosmetic. Normal damage, collapse, craters, repair of walkable space, and vegetation updates run on the game clock. The sandbox disables income, computer commanders, spontaneous attacks, restricted view and victory. P opens reset and change setup. Use `python -B tests/check.py --only sandbox sandbox-720 sandbox-2160 --replay source`. The two input tests leave the sandbox and deploy a normal match.

**[FICTIONAL] Scenery and placement.** [Sandbox](SANDBOX.md) includes the catalog, controls, captures and recipe. `code/hamlet/scenery.gd` shares street assets with F4, uses ordinary ground plots and border spans and primes cross-map break meshes. `code/desk/preview.gd` projects the live shape into its own node outside the simulation. `pipeline/cards/scenery.gd` is a source-only authoring pass. Keep the six shared entries ahead of the 17 houses in the atlas. The normal visibility check for a civilian site is skipped only in Sandbox. U and the Fortify button spend no credits in Sandbox. Exercise `scenery preview glass borders sites scenery-720 scenery-2160 operations-2160` and check placement on a held frame, in F3 and over a blocked site. Window mark rows grow when fresh plots exceed the original street count.

**[FICTIONAL] Sandbox playback.** See [the controls and still](SANDBOX.md). `code/desk/playback.gd` is the visible clock. `code/sim/sandbox.gd` owns the hold, tick queue and shot origin tick. `rainshadow.gd::_held_frame` publishes edits with `Match.flush_sandbox()` and preserves both interpolation endpoints until a period press. Keep camera control on wall time, pause the mixer, stop drift and shutter and invalidate the lighting caches when manually moving the sun. F8 folds the controls and F3 clears the screen. Use `python -B tests/check.py --only sandbox frames-720 frames-2160 --replay source` and a hidden `frames-2160` replay after changing time, input or lighting. A held frame shows the game simulation at one instant. The camera, controls and GPU rendering still run.

**[FICTIONAL] Maps and buildings.** [Five landscapes](REGIONS.md) and the [interactive atlas](atlas/index.html) show the same seed across all five regions. `code/sim/routes.gd` supplies the centerlines used by movement, pavement, paint, ground cover and frontages. `code/hamlet/streets.gd` places the plots. Keep those in sync. `code/hamlet/district.gdshaderinc` supplies the regional layers for both standing walls and fragments. The 24 new roof and entrance parts attach to 12 building types and drop with their respective halves. The sandbox picker shares the projected plot test with the district replay. Run the networks, districts, sandbox, banks and ruts checks after road changes. The atlas, sources and rebuild commands are in the repository.

**Source control.** [Rainshadow](https://github.com/vpolovtsev/Rainshadow) is public. Work on `main`. See the [checkout instructions](../README.md). Keep raw footage, local balance changes, editor state, credentials and player binaries outside the repository. The atlas includes packaged visual evidence.

**[FICTIONAL] Hybrid reflections.** See the [engine decision](ENGINE.md) and [lossless split view](atlas/lighting.html). F5 → Reflections has Off, Screen and Hybrid. The old booleans migrate to 0 and 1. The new pass is independent of sun and bounce. Keep the shader include shared between the material and the compute stage. After editing ray mesh data run the coatings, wet-drive, lighting and shaders tests plus an actual native gloss replay. Look at `captures/release54-gloss/run.txt` for the baseline. The isolated tile with a card outside the lens is intentional. All five rain comparisons hold game time still while switching effects.

**[FICTIONAL] Ash and sound.** [Open the player comparisons](atlas/cinders.html) or [play the stereo capture](atlas/cinders/air.mp4). Use the `cinders-film` replay for new footage. Each cut must match its own stereo samples in the movie writer file. `trace-impact` adds frame boundary and viewport timers to the tyre replay. Keep the ordinary `native-tyres` run separate. [Wind through the fire](CINDERS.md) records the sources, code and replay commands. The plume, light, ash and audio share the same ignition dictionary. Keep sound slots keyed by identity. The separate Fast path also carries that dictionary. A hidden camera can defer the ash survey, so a late arrival must sample the same positions and the current heights. The rest transforms are updated by the terrain resettle call. Check `shaders audio cinders billows plumes cinders-720 cinders-film`, the two 4K cases `cinders-2160` and `plumes-2160`, and the sound track from `cinders-film`. Leave the dummy driver in place for movie capture.

### Current review

Start at deployment with **F4**. **Tab** cycles Units, Structures and Terrain. **T** goes to Terrain from either other tab. **1–4** switches force. **D** steps vehicle wear or starts the building damage sequence. On foot, use **M** to change pace, **C** for a portrait, **G** for the pack and **R** for the next member. Repeating the active lens key restores the group. On a wheeled vehicle press **W** for the windscreen, **R** to switch sides and **W** again to return. Choose Rain in deployment to check both wipers on Recovery. On a fresh wheeled subject use **W** then **C** for the driver. **R** changes angle and a second **R** moves inside. **C** restores the pane. Use **L** on a wheeled vehicle to inspect the lights, **R** to change ends and **D** to mark the end in view. Zoom all the way in for a single lamp. **L** returns to the exterior. On a moving ground vehicle with wear, **C** follows the newest mark. **R** cycles existing marks. **C** again restores the previous lens. On Barracks, Motor pool and Flight deck, **L** follows the climb and handoff. On the first four structures, **U** follows a person inside the room and **V** inspects the glazing. **K** opens the wall study, **N** cycles the street buildings and **C** switches between detail and exterior views. **R** restarts the building stage or replays loose parts on a ground wreck. **C** gives the close camera for work, fortification, damaged rooms and wrecked wheeled cabs. C again restores the exterior view. **Space** freezes playback. **F3** hides the panel here and takes the user to the next edited value in the separate balance editor. Exiting the study leaves the match state alone. See F1 → Studies.

**Terrain.** Pick one of sixteen pictures, then 2, 4 or 6 m. **D** advances through Intact, Single, Overlap and Patrol. Once on Patrol, D steps wear and resets after the wreck. Click **Cover** to try a boundary. D switches between a stone wall, hedge and garden gate. R starts from the unbroken strip. Choose **Tracks** for a pass along the rim. D switches between wheels and tracks. Choose **Boots** to follow a member on foot. D switches between walk and jog. Look for alternating heels, displaced soil and the impressions under each step. Choose **Pools** for rainwater. D cycles through Filling, Overlap, Wading, Wheels and Tracks. Pause before changing modes to see a settled surface or a completed crossing. Resume and press R for motion. On Cover, Tracks and Boots, pause before making a new selection to see the settled result. **C** cycles Orbit, Rim and Plan. Choose **Trees** for the broken stand. D changes the specimen and C switches to the break, plan or crown. Single and Overlap also offer **Soil** for the nearest torn turf or exposed clod. **R** replays the scene. Look at the second cut from the lip as well as from above. In Structures → Entry watch the group arrive and leave, then use C for the threshold and R to replay. In Structures → Fortify check the two bags passing from hands to the wall. For the four large sites use Damage, C and Space to check the exposed room. R restarts at the same framing. C returns to the original framing.

Open the [side-by-side art review](Art%20review.html), [reference browser](Reference%20viewer.html) or [clip guide](../captures/field-review/README.md). There are 51 comparisons across 179 sources, including 121 added stills and 29 clips. The [crew](../captures/field-review/Construction-study.mp4), [scout](../captures/field-review/Scout-study.mp4), [crater](../captures/field-review/Crater-study.mp4), [loose soil](../captures/field-review/Bank-study.mp4), [upper deck](../captures/field-review/Lift-study.mp4), [portraits](../captures/field-review/Portrait-study.mp4), [woodland](../captures/field-review/Woodland-study.mp4), [wet glazing](../captures/field-review/Showers-study.mp4), [driving lights](../captures/field-review/Headlights-study.mp4), [drivers](../captures/field-review/Drivers-study.mp4), [vehicle](../captures/field-review/Wear-study.mp4), [bodywork](../captures/field-review/Panel-study.mp4), [wall finishes](../captures/field-review/Walls-study.mp4), [street cover](../captures/field-review/Cover-study.mp4), [wheel marks](../captures/field-review/Tracks-study.mp4), [boot prints](../captures/field-review/Boots-study.mp4), [rainwater](../captures/field-review/Rain-study.mp4), [garrison entry](../captures/field-review/Entry-study.mp4), [occupied rooms](../captures/field-review/Room-study.mp4), [dust](../captures/field-review/Dust-study.mp4), [collapse](../captures/field-review/Collapse-study.mp4) and [windows](../captures/field-review/Glass-study.mp4) are offline renders using the game geometry and animation. The [earlier field edit](../captures/field-review/Field-footage.mp4) uses actual earlier Vulkan sequences with some held stills. Several units share an art family. A comparison is evidence for appearance only.

The secondary display is available again. A hidden native replay at 1920 × 1080 on the RTX 5090 verified all five landscapes, including the first wall break and the aftermath at the same camera position. See the [district run](../captures/release53-districts/run.txt) and [sandbox run](../captures/release53-sandbox/run.txt). Fixed-step visual captures do not measure frame rates.

Check the wall study for matching mortar joints, the smaller dust pulses under falling pieces, sloped landings and repair after a breach. Check the order of the rain, glass, skin, dashboard and wipers, both ends of the seat visibility range, a moving damaged cab in profile and the transition to a wreck. Check the projected beams on a wet road in Rain and at night, nearby pairs in a crowd, brake reflections, cracked light covers, the moving rubber and the wet edge on the windscreen, water at the bars of a room window, broken trees, moving crowns, blinking, moving eyes and chin straps in Portrait, a person crossing behind the glass in Room, moving paint highlights, window cracks in vehicles, the reflection and loose chips in Windows, the actual collapse edges, loose debris contacts, stepped soil in sun and shadow, water reflections with F5 on and off, edge splashes, foot contacts, group spacing in doorways, moving shadows, vehicle wear, F4 transitions and populated frame times. Preserve the historical root movie and PDF until a fresh in-engine review succeeds.

## Non-negotiable operating constraints

- **The user works on monitor 1.** Test headlessly or on monitor 2 only. No focus stealing, editor popups, global mouse/keyboard injection, changing display settings or ordinary visible launches. `Play.cmd` is for the user, not automation. If there is no suitable second display, use only headless checks, and report GPU/playtest coverage as blocked. A hidden Vulkan replay is different from `--headless`, which cannot prove rendering.
- Keep sources, builds, caches, new tools, fixture saves, downloads, captures and temporary work on **F:**. `.work` is the local scratch area. Do not move anything to M: without explicit opt-in. Preserve the current worktree, player preferences, source assets, reference credits and previous builds; do not assume a clean checkout.
- **No Meshy.** No runtime service, account, network or original-project dependency. Use local tools, legitimate reference images and credited assets. Keep reference-only photos separate from production assets. The user permits installing useful tools; no new engine/tool installation is required to resume.
- Parallelize independent bakes and reviews on the multi-core machine. Keep GPU benchmarks serial and isolated; inspect logs if a job runs long. Do not enable parallel Godot editor imports: duplicate extracted glTF images previously raced. Runtime workers are separate (14 configured). Don't rebuild every asset to change one shader.

## Product goals

Read [Rainshadow.md](Rainshadow.md) for the full game design, unit and structure ledger, balance, controls and acceptance criteria. Runtime definitions are in `code/book.gd` and the match/simulation code. Do not infer new balance from visuals or present the design wish list as proof of implementation.

- An offline Windows single-player RTS viewed through a credible observation camera. Four forces × sixteen unit classes, five regions, seeded maps, variable weather/light, 2–10 players, team and free-for-all games. Territory, production, visibility, persistent ground changes and the central orbital objective matter. A match should lead back into a playable rematch.
- The visual bar is convincing real footage **in motion**, from a whole-field command view down to people, buildings, road surfaces and aircraft. No painted-on team tints, fake capture overlays or screenshot-only improvements. A reference family resemblance is not proof of an exact replica. The user has repeatedly called out model proportions, faces, animation, terrain transitions and surfaces that still read as plastic.
- Prioritize grounded weight transfers, turns and stops, independent people, planted feet, suspension, moving contact patches, believable banking and hover; natural light, weather, variation and detail at every scale. Keep the command-display UI restrained and legible. F3 = clean view; F4 from deployment = 64 moving unit studies and nine structures (Tab, Left/Right, 1–4, D, R, C, drag, wheel, Space freeze); F5 = options. In a match Space follows, H returns home, P pauses.
- Target at least 60 FPS (16.67 ms) on the user's RTX 5090 at **native 3840 × 2160**, ideally including p95 under sustained motion and populated matches. The user asked for temporal smoothing after seeing 4K shimmer. Use `native-edges` for the original independent-frame target and `native-rt` for the current default. Report each mode separately. Keep output and input sizes equal and measure rendered frames. Offer independent quality reductions for weaker PCs. Frame time and photographic quality are separate acceptance gates.

## Build and source map

- Godot **4.8-stable**, Windows x64, Forward+ Vulkan. Root `project.godot` → `main.tscn` → `code/rainshadow.gd`. Portable editor/export templates in `runtime/`. `code/match.gd`, `code/sim/`, `code/company.gd` handle match and actor presentation; `code/camera.gd`, `studies.gd`, `exposure.gd`, `cloudshade.gd` handle lens, viewer, shutter and clouds. UI: `code/menu/`, `code/desk/`, `ui/`. Inspection: `code/inspection.gd`.
- `assets/` contains runtime content. `pipeline/` contains offline generators, including `people/`, `column/`, `flight/`, `drones/`, `hamlet/`, `terrain/`, `growth/`. `reference/` contains photo sources and credits. Maintain generator and output together. Do not delete `.work/sources` or assume offline source files can be re-downloaded. `Build.cmd` imports and exports existing assets; it does not run art generators.
- Historical switch build **ship18** (not a git revision). `player/Rainshadow.exe` and matching `player/Rainshadow.pck` must stay together with licenses. PCK SHA-256 `7be1cb633d160a0b3edb3a05657b370ca3bbd4a5011aab905035805d9a609cda`. `player/display.cfg` is the user's settings path if present. `Play.cmd` only rebuilds missing player files; **explicitly rebuild after source or asset changes**.
- Prior raster player and stills are retained in `.work/negative/raster-release16/` (including `player/`, `release/`, `final-places/`, `final-weather/`). Prior full capture sets with motion frames are in `.work/iterations/pre-ray16/`. `.work/iterations/first-ray17/` is an intermediate lighting pass. **Root `Rainshadow.pdf` and `Rainshadow.mp4` are still prior-release media**, not evidence of ship18. `design/Rainshadow.md` is current. Do not delete historical media while replacing it.

## Historical ship18 changes

- Rebuilt people, clothing and facial maps, with per-actor gaze, blink, breathing, wrist/strap motion, skin diffusion and F4 close portrait framing. Reworked 12 ground bodies, 8 aircraft and 12 drone designs. Updated glazing, weathered paint, wet surfaces, fabrics, rotor exposure, aerial motion, facades, roofs, glass, field boundaries, road verges and growth. See `code/people/`, `column/`, `flight/`, `drones/`, `hamlet/`, `terrain/`, `growth/` and the corresponding offline bakes. Ground and close-up work still need the user's eye.
- `code/daylight.gd`, `art/groundmist.gdshader`, `art/enamel.gdshader`, `code/port.gd`: roughness filtering, physically based finishes, screen-space reflections, low volumetric mist, weather and time-of-day response. **Reflections are screen-space, not ray-traced.**
- `code/rays/scene.gd` gathers nearby rigid geometry, soft body proxies and editable tiled ground. `structure.gd` manages cached GPU geometry and world instances (BLAS/TLAS). `lighting.gd` schedules native-resolution Vulkan ray queries on supported devices. `transport.gd` traces local one-bounce diffuse light plus sun visibility, uses opaque HDR before overlays, then filters lighting across compatible depth/normals and combines after transparency. `pipeline/directions.py` generates `art/directions.png`, a stationary 128² cosine sample field. No prior-frame history. The effect is **local and hybrid**, not full path tracing: approximately 12 m bounce, 40 m sun contacts, distant cascades/sky retained; offscreen hits use estimated reflectance. Body occluders are approximations. It fades out for the strategic overview.
- F5 defaults to High (native TAA), Balanced indirect lighting (one sample/pixel), sun rays, SSR and fog on capable GPUs. Full = three diffuse samples, independent of the selected anti-aliasing mode. Fast suspends optional lighting and shutter without forgetting settings. Raster sun and screen-space indirect fallback remain available. Hardware support, runtime initialization and actual ray dispatch are checked separately. A real non-RT GPU and a mid-session device failure have not been exercised.

## Reproduce without the previous harness

Use a noninteractive shell in the active root, with no new visible console. Windows Python 3.14 with `pywin32` is installed on this machine. [pipeline/inspect_player.py](../pipeline/inspect_player.py) is the portable version of the hidden replay host, tested in a fresh process. It requires an adequately sized non-primary display, creates an invisible nonactivating parent on it, embeds the **exported Vulkan player** via `--wid`, redirects profile/temp paths, uses dummy audio, and drives only the game's own inspection inputs. Never substitute a visible fallback. Run one scenario at a time.

```powershell
Set-Location -LiteralPath 'F:\Vibe Coding Projects\Rainshadow'
# Only after edits, or if the release is missing: headless import and Windows export.
cmd.exe /d /c Build.cmd
# Quick smoke using the already built player, then an uncapped native sample:
python -B pipeline/inspect_player.py light-720
python -B pipeline/inspect_player.py native-rt
```

Each run creates a new timestamped `captures/<name>/`, or specify `--name <unused-name>`. The runner refuses overwrites. Inspect `run.txt` (`END failures=0`), `console.out`, `engine.log` **and the actual PNGs**. A zero process exit alone is not proof. Build logs: `.work/import.log`, `.work/export.log`, `.work/ship18.out`. Player console may end with `OpTypeForwardPointer is not supported yet.` from Godot's optional SPIR-V optimizer on device-address shaders. This run still compiled, dispatched and changed actual output. Do not ignore shader errors, missing dispatches or identical output when toggling rays.

## Historical measurements at the ship18 switch

Headless import and Windows export succeeded. `.work/tiles-ship18.out` records eight terrain checks, including 101,338 indexed triangles, a cut at four tile corners, no gap during replacement, retirement, revisit and idle stability. The temporary probe was removed after use. `captures/light-720/` and `captures/light-2160/` each passed 26 checks: F5 toggles, fallback, Fast, Cinematic, reset, frozen F4 head framing, deployment and in-game quality switching. `captures/handoff-smoke/` is the separate portable runner check. Look at `captures/light-2160/{options,close-portrait,courtyard,bounce-only,shadow-only,raster-only,full}.png` and `captures/native-rt/{02-command,follow-0,follow-2}.png`. Separate ray options visibly changed non-UI pixels.

RTX 5090, Godot Vulkan, seed 17091, same native 4K viewport, uncapped, no fixed simulation rate for benchmarks. **Each cell = average FPS / p95 frame interval in ms**, 96 intervals per view after warmup. These are short end-to-end player samples, not GPU-only timers, a minimum guarantee or a late-match stress test. File paths are `captures/<row>/run.txt`.

| Replay | Command | Moving people | Moving column |
| --- | ---: | ---: | ---: |
| `native-rt` — High/Balanced | 168.9 / 6.804 | 92.5 / 11.757 | 97.5 / 10.899 |
| `native-full` — High/Full | 163.6 / 7.027 | 88.1 / 12.667 | 95.5 / 11.586 |
| `native-classic` — new art, High, rays/SSR/mist off | 198.0 / 5.562 | 99.4 / 10.794 | 107.3 / 9.937 |
| `native-fast` | 356.1 / 3.475 | 205.4 / 5.846 | 220.4 / 5.410 |
| `native-ten` — High, 10-player snowy start | 160.3 / 7.726 | — | — |

The ten-player sample is the opening with four visible game nodes, **not** a crowded battle. The old executable's matched command-only baseline was 5.156 ms median / 5.963 ms p95 (`.work/negative/raster-release16/captures/prior-command/run.txt`), versus ship18 Balanced 5.912 / 6.804 ms. All sampled High RT intervals dispatched rays; the raster and Fast samples dispatched none after switching. No full 4× MSAA benchmark yet.

## Current implementation map

- `code/book.gd` validates the fallback schema and numeric data. The editor exposes 899 values across 79 records. Prices, timers, bonuses, assistance and bunker points share the same values as the command panel and game guide. `code/balance_editor.gd` implements the standalone editor. Stable order ID `design` selects economy, title, support behavior and specialist art. `kind` selects the original animation family. Use `e.spec` or `Book.unit(design,faction)` for ratings. `Book.UNITS` holds structural data.
- `code/sim/front.gd` owns connected territory and team revenue. `code/survey.gd`, `art/survey.gdshader` and the chart share its friendly mask. `code/sim/territory.gd` still handles sector objectives. No double payment for overlapping claims. `code/sim/intel.gd` uses one contact meter per team and the same confirmation rule for the CPU.
- **I** or the credit balance opens the territory report in play. **I**, **Escape** or **×** closes it. `code/sim/earnings.gd` records each local territory payment at 30 Hz even with the panel closed, keeps 60 seconds of receipts and samples area and rate once per second. `code/desk/income.gd` plots the series and explains the team split. `code/desk/chart.gd` marks unpaid friendly cells in amber while the panel is open. **Locate on chart** goes to one of those cells. `tests/income.gd` checks wallet, graph history, disconnection and focus. `python -B tests/panels.py --proof` also produces layout proofs.
- `code/sim/quarters.gd` owns entry, reservations, evacuation and paid fortifications. Positive IDs identify player structures. Negative IDs identify civilian buildings registered by `hamlet.gd`. `code/hamlet/worksite.gd` and `code/hamlet/quarters.gd` own temporary construction and persistent fortification art. Workers are decorative, earn no income and cannot take orders.
- `pipeline/column/specialists.py` creates 12 specialist vehicle bodies from the credited fleet and original fitouts. `pipeline/fieldwork.py` builds carried art, protective clothing, work sites and fortifications. `code/people/load.gd` binds props to the animated cast. `pipeline/cards/` creates 73 studio portraits from runtime models for the menus. Review the actual player separately for real-time quality.
- **[FICTIONAL]** `code/terrain.gd` and `code/terrain/relief.gdshaderinc` must agree on atlas sampling, orientation, cell bounds and height limits. `pipeline/terrain/forms.py` and `spoil.py` bake the broad surfaces, displacement and bump detail. `code/aftermath.gd` and its shader include own cosmetic strike marks, wear and vehicle wrecks. `code/atmos/fragments.gd` and `weather.gd` own fragments, sparks, embers and smoke.
- `code/studies.gd` and `site_study.gd` stage private subjects. `code/people/load.gd` poses the map reader and work crew. The deck, editor and command desk reuse the same mipmapped sheet of 73 illustrations. `code/menu/roster.gd` builds the four-column comparison for `code/balance_editor.gd`. `tests/editor.gd` covers 832 unit fields across all 16 classes and four viewport sizes, pending changes, invalid input, backups, metadata and sparse saves. `tests/packaged_balance.py` opens both editor layouts on a scratch player and checks that neither changes the file. `tests/catalogue.gd` checks six screen sizes, all seven guide chapters and extreme rating values.
- **[FICTIONAL]** `code/hamlet/pieces.gd` draws loose panels with precomputed motion. `code/hamlet/rubble.gd` registers the persistent piles in spatial bins. The 65 × 53 height fields affect foot and wheel contact. A new foundation clears the old pile. `tests/rubble.gd` covers 23 models, moving shadow pivots, rotated slopes, successive cuts and immediate rebuilding.
- **[FICTIONAL]** A first breach swaps 17 civilian shells and four large facilities onto meshes in `assets/structures/open`. `code/hamlet.gd` restores the original when crossing back. The local Z = 0 walkable boundary stays clear. The 21 meshes contain 153,836 edge vertices, 952 wall returns, 1,308 joists and hanging sections, plus 463,350 room vertices. `tests/openings.gd` checks bounds, metadata, moving groups and repeat crossings. `tests/destruction.gd` also covers a rotated house. `workshops` checks the installed mesh, freeze, detail and replay in F4.
- **[FICTIONAL]** `code/hamlet/delivery.gd` seats the same meshes carried to both ends of the building. `code/fieldwork.gd` extracts those bags from the installed course and retains the weave origin. `code/people/load.gd` solves the grips. Carry and seating share the clock in `Props.HANDOFF`. Keep the short drop for other pieces and the staged handoff in sync across `fieldwork.gdshader`, the ray gatherer and `pipeline/cards/prepare.py`. `tests/delivery.gd` samples 241 poses for each of four slopes, checks actual skinned gloves against the fabric and verifies single ownership. `tests/sites.gd` covers hidden occupants, departure, re-entry and completion.
- **[FICTIONAL]** `code/earth_study.gd` reads all sixteen thumbnails from `assets/terrain/forms-guide.bin`. It clones the cell and subcell history, temporarily publishes the working table through the shared texture and restores the live table on exit. Never write catalogue cuts to the match. The lighting scene invalidates query tiles on a change of terrain owner. `tests/earthworks.gd` exercises both transitions, including a crowded cell.
- **[FICTIONAL]** `code/sim/ground.gd` tracks separate spans of a wall, hedge or garden gate. One mask sets cover immediately and `hamlet.gd` holds the observer’s last visible mask. Leave the open walk clear. The two gate leaves use actual board seams. `code/hamlet/border.gd` rebuilds the surviving run and splits the loose meshes. `coping.gd` attaches scanned stone and vegetation. `topple.gd` fits each piece after a second cut. The most recent 112 stay until they are displaced by newer debris or a new foundation. This limit never restores a lost span. `code/rays/scene.gd` retires replaced meshes and uses soft proxies for foliage.
- **[FICTIONAL]** `code/hamlet/cover_study.gd` builds a private strip with the real street and fragment code. `tests/borders.gd` checks reveal order, openings, triangle ownership, shadow keys, overflow and 1,302 contacts across 54 changes of bearing, position and radius. Hedge contacts use the solid core as a proxy. Include the three `workshops` runs for the F4 controls, pause, replay and state restoration.
- `code/rays/scene.gd` follows work intervals, building courses, carried props and bags. `code/rays/falling.gd` uses a shared box and baked panel transforms, with 576 instances across simultaneous events. The heap uses a local fit for ray contact, while the visible debris samples ground relief per fragment. These approximations bound the cost of moving geometry. Test both optional lighting and raster shadows in the field.
- `tests/shaders.gd` checks shader syntax offline. `tests/audio.gd` confirms active and paused streams are released. Fixed-rate, headless shutdown yields four milliseconds per frame until the mixer drains, preventing early termination at the replay frame cap. Interactive shutdown stays responsive.
- **[FICTIONAL]** After 12 edits in a 32 m cell, the CPU and shader use 4 m subcells. Keep the original ordered history for ray updates. `tests/debris.gd` compares 5,703 probes with the unsplit terrain, verifies the actual packed texels and tests all four fragment materials at each quality level. The terrain and surface atlas are included by the normal export.
- **[FICTIONAL]** Ground wrecks keep the shell deformation separate from the carriage. The shared 1024² linear atlas `assets/units/column/wear.bin` supplies chipped paint, soot, microrelief and cracks. Project on the rest pose. `code/column/rolling.gdshader` compresses the tyre near its contact. `Ride.rest_on` fits the axle contacts after an edit without advancing wheel phase. `tests/wear.gd` exercises repeated tilts. Verify undercarriage clearance on slopes during the next live inspection.
- **[FICTIONAL]** `code/terrain/ruts.gd` owns a sparse 256 × 256 address map with 192 local pages. Each 6 m page stores 24 samples per metre and a four-texel border. Channels contain compression, rim, rib detail and scuff. Keep the sampler in `pressure.gdshaderinc` aligned to texel centers. Workers edit private images. Only completed pages reach the field. New cuts, foundations and study changes synchronize pending work. Retire the matching projected marks at the same time. Shallow changes are visual. The larger terrain edits remain separate.
- **[FICTIONAL]** `code/terrain/driving.gd` and `code/atmos/weather.gd` share the recording and soil pickup code. `code/column/ride.gd` fits seven stations per side, retains extra samples over steep ground and reuses a parked pose until something changes nearby. The body, wheel and belt shaders share the same scanned microrelief as the ground. `code/atmos/spray.gd` uses a fixed ring of 192 groups. `code/growth/blades.gd` keeps each blade's local root in UV. Keep this convention with `leaves.gdshader` and the studio sampler. The viewer temporarily binds a separate page map to the ground, vegetation and stones. Restore all three on exit.
- **[FICTIONAL]** `tests/ruts.gd` compares 16,900 height samples across page joins, checks recycling, fresh cuts, foundation clearing, all 24 ground variants, 168 grade samples, 2,592 moving supports, independent left and right dirt, spraying, parked contacts and grass roots. Run the three workshop cases for the F4 control paths. Check the high camera in motion and wheel height over the rim on the next GPU pass.
- **[FICTIONAL]** `code/atmos/billows.gd` uses four sequences of 24 relightable 192² layers in `assets/sky/billows.bin`. The presentation side of `code/hamlet/pieces.gd` emits a batch only for a visible release. The cloud schedules sample the same shadow boxes and first ground keys as the panels. Never route quiet reveals to that signal. `weather.gd` supplies separate lip, moving vehicle and wreck sources. The draw follows the field clock with back-to-front sorting, a maximum of 192 clouds and eight continuous columns. Changing studies clears private effects. Fast retains the original particles. `tests/billows.gd` covers the 96 images, 512 ground keys, 65 house releases, pause, view changes, overflow and retirement. Inspect depth blending, transparent order and frame time in the actual renderer.
- The previous retained-tile lighting issue is fixed. `tests/earthworks.gd` edits a loaded tile at 118 m. It checks the old surface stays available during replacement, new height publishes, obsolete geometry retires once and idle rebuilds stop. The initial generation distance remains unchanged.

**[FICTIONAL]** The recorded gait and the live game share `code/people/leg.gd`, `code/terrain/sole.gd`, `code/terrain/sole.gdshader` and the same tread pages as vehicles. The animation provides a left or right heel strike and bearing. On a throttled pose it interpolates the missing contact. `plant_leg` maps the ankle to the actual turned-out shoe. `code/atmos/weather.gd` retires the visual mark and leaves the pressure page until it is recycled, cut or covered. It ignores hidden, garrisoned and elevated contacts. `code/terrain/strides.gd` records a private F4 walk or jog at 60 Hz. The in-match close effect needs High or Cinematic. The isolated F4 demonstration also works on Fast.

**[FICTIONAL]** `code/atmos/crumbs.gd` groups deposited soil by location. A near-ground boot or a wheel can push each piece once after the initial landing. `fragments.gdshader` uses a negative custom time for this second motion. The CPU keeps the revised pose for later cuts. Only soil enters this index. Eviction frees each batch's cell references. A paused F4 rebuild skips the arc. `tests/footfalls.gd` checks tile edges, mirrors, repeated contact, construction clearance, the actual weather observer and all four forces at both speeds. `tests/debris.gd` checks secondary motion, retirement and a later cut.

## Rebuild and test

Run the headless checks from this directory. Keep the profile and scratch files on F:.

```powershell
$env:TEMP = "$PWD/.work"
$env:TMP = $env:TEMP
$env:APPDATA = "$PWD/.work/profile"
$env:LOCALAPPDATA = $env:APPDATA
$godot = ".\runtime\Godot_v4.8-stable_win64_console.exe"
python -B tests/check.py
if ($LASTEXITCODE -ne 0) { throw "Source tests failed" }
& .\Build.cmd
if ($LASTEXITCODE -ne 0) { throw "Export failed" }
python -B tests/check.py --release --replay player
if ($LASTEXITCODE -ne 0) { throw "Player checks failed" }
& '.\Check Balance.cmd' --quiet
```

The runner creates a unique `.work/check-*/` report and logs. Use `--only content balance editor economy` for fast configuration checks. `--replay source --only operations-720` drives the source through the live viewport without a renderer. Use `--replay source --only workshops-720 workshops workshops-2160` for F4 construction and terrain at all three resolutions. The release replays use an isolated pair of links to the installed executable and pack, with the built-in roster. The installed validator also loads the local sidecar. The suite checks default fallback, sparse edits, marker placement, backups, configured prices in the handbook, campaign outcomes, garrisons, offscreen destruction, 44 vehicle and aircraft finishes, wheel settling, support, real controls, adaptive soil, menu layout and queue flow. A headless pass cannot establish visual quality or frame rate.

Run generators only when their inputs change. For vehicle variants use `python -B pipeline/column/specialists.py`, then import once using the portable Godot executable with `--headless --path . --import`. Use `python -B pipeline/fieldwork.py` for worksite and carried art. Follow with the card pipeline below. Blender uses background CPU rendering with the local portable tools. Check for missing surfaces, clipped cases and reversed signage. Rebuild the player after updating the atlas.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/cards/extract.gd
python -B pipeline/cards/prepare.py
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/cards/studio.py --
python -B pipeline/cards/atlas.py
```

Replay with `python -B pipeline/inspect_player.py <scene> --name <unused-name>`. Add `--source` only for source previews. Respect the screen constraints above. Scenarios include `release`, `catalogue`, `workshops`, `final-places`, `final-weather`, `final-air`, `final-match`, `native-rt`, `native-ten`, `light-720`, `light-2160`, `operations`, `damage`, `damage-motion`, `soil`, `soil-fast`, `soil-full` and `crowd`. Use `workshops` for the building and crew sequence and `damage-motion` for an extended impact sequence. Read both `run.txt` and console errors. Check motion, contact shadows, skin, animated props, weather, field transitions, crew cleanup and controls in the actual player before signing off.


## Regenerate the destruction assets and studies

**[FICTIONAL]** Work in the game directory with the profile and `$godot` variables set above. The authoring inputs and Blender binary are on F:. The portable engine reads the original building geometry first. The Python step splits panels, prepares 512 rigid motions of 141 keys at 50 Hz, and writes the shadow sets. During the split `pipeline/hamlet/sever.py` follows uneven courses into each surviving roof and wall. Keep both `.panel` and `.opening` files. Edge faces use UV2.y = 26. `pieces.gdshader` draws them on the second fall, hiding them during a whole-shell or front release. The engine packs all 23 loose shells and 21 standing remnants together. The separate settlement pass bakes 43 permanent heaps. The 21 larger shells each have a front and full deposit. All small sites share one low version. Keep both the visible and shadow assets in `assets/structures/loose`.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/pieces.gd
python -B pipeline/hamlet/pieces.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/pieces.gd -- pack
python -B pipeline/hamlet/settle.py
& $godot --headless --accessibility-driver dummy --path . --fixed-fps 60 --script res://pipeline/hamlet/settle.gd
python -B pipeline/hamlet/settle.py pack
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/settle.gd -- pack
python -B tests/check.py --only destruction openings rubble sites shaders earthworks debris wear billows ruts workshops-720 --replay source
```

To update only the moving shadow approximations, run `python -B pipeline/hamlet/shadows.py` with the existing `.work/cards/loose/*.panel` files. For the terrain's displacement and slope textures run `python -B pipeline/terrain/spoil.py`. Preserve the licensed inputs under `reference/terrain`.

### Broken windows

**[FICTIONAL]** The 17 civilian shells and four main facilities have 568 registered frames split at their actual rails into 2,074 panes. Every triangle keeps its frame as the building changes from complete to opened to falling. CUSTOM1 stores four normalized bytes for frame ID, crossbar position, upper column count and the combined atlas rectangle and lower count. Keep the five rectangles and the civic bar spacing in `pipeline/hamlet/fractures.py`, `code/hamlet/glass.gdshaderinc` and `glass.gd` in agreement. The 16 BC7 layers of `fractures.dds` store loss threshold, dark and bright seams and tilt. The visible surface retains room parallax while falling panels cut away the missing area. The fractured patterns and timings are original art. See the [three photographs and credits](../reference/structures/SOURCES.txt).

**[FICTIONAL]** `window_marks.gd` keeps a small row of local changes for each affected street building. Quiet edits have no burst or audio. The original shell remains until the existing 65% damage threshold releases the front. Each batch uses up to 88 matching polygons in one draw. The last 20 draws can coexist. Terrain and stationary ledges under 2.55 m supply a landing height. The 8 cm grid uses flat surfaces and omits small or moving obstructions. These visual chips never affect units or the room ledger. The game clock holds them and their sounds on pause. F4 → Structures → **Windows** or **V** repeats the change up to 64% damage. **C** switches between one window and the full site. **R** restarts with the same lens. **D** shows the breach and collapse. Check `works-windows` and `works-sash` in the workshops replay.

After regenerating the intact and loose buildings, rebuild their pane tags together. Use an empty staging directory for a new source set. Keep the former shells before installing a fresh set. The packer checks the vertex, color, motion, UV and index streams and the compressed artwork. It stages the assets away from the installed game.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/windows.gd
if ($LASTEXITCODE) { throw "Window extraction failed" }
python -B pipeline/hamlet/fractures.py
if ($LASTEXITCODE) { throw "Window registration failed" }
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/windows.gd -- pack
if ($LASTEXITCODE) { throw "Window packing failed" }
$staged = ".work/glass41/staged"
foreach ($part in @("", "open", "loose")) {
    $source = Join-Path $staged $part
    $folder = Join-Path "assets/structures" $part
    Get-ChildItem -LiteralPath $source -File -Filter "*.res" | Copy-Item -Destination $folder
}
Copy-Item -LiteralPath "$staged/glass.bin","$staged/fractures.dds" -Destination assets/structures
$env:PYTHONPATH = "$PWD/.work/video19"
python -B pipeline/atmos/mix.py --glass
& $godot --headless --accessibility-driver dummy --path . --import
python -B tests/check.py --only glass openings shaders audio workshops-720 workshops workshops-2160 --replay source
```

The audio edit uses the [credited source recordings](../reference/atmos/SOURCES.txt). Each nearby group contributes a short release and a delayed scattering sound at one representative chip’s landing point. The mixer caps these channels and stops them when the subject changes. `tests/glass.gd` also writes `.work/registered-panes.json` for the software test below.

To rebuild the [12-second glass study](../captures/field-review/Glass-study.mp4), first extract the site cards using the section below. The street panorama is the existing `.work/Hamlet/raw/urban_street_01.jpg`. These commands use the packaged geometry, compressed artwork and fragment positions at a slowed pace under separate studio lighting. Check 288 frames at 24 fps in `.work/cards/Glass-study.mp4` before copying to `captures/field-review`.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/shards.gd
python -B pipeline/hamlet/panes.py
$blender = ".\.work\tools\Blender\blender.exe"
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/hamlet/shopfront.py -- film
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/hamlet/shopfront.py -- hall film
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/hamlet/shopfront.py -- pack
```

### Close soil and exposed roots

**[FICTIONAL]** Open **F4 → T → Single → Soil**. Replay with **R** and cycle angles with **C**. Repeat in Overlap and watch the edge of the second cut. Check High, Cinematic and Fast, then test the same spot in rain. Compare the [bank film](../captures/field-review/Bank-study.mp4) and [six references](Art%20review.html#bank). The [Forest Service recording](https://www.dvidshub.net/video/1023423/taylor-county-crew-installs-culvert-chequamegon-nicolet-national-forest) at 1:18 shows a stream of aggregate, separated from the bank by dangling roots.

- `code/terrain.gd` refines only close patches touching changed cells, including a temporary F4 cut. Returning to the match restores the original cell table. The nearest step on High changes from 6.25 cm to 3.125 cm. On Cinematic it changes from 3.125 cm to 1.5625 cm. Fast keeps 25 cm. The quadtree supplies real geometry without a hardware tessellation stage.
- `code/terrain/soil.gdshaderinc` uses a shared grid anchor during changes of detail. Moving a diagonal before its two edge midpoints can invert a triangle. At a boundary with intact ground, collapse the unused midpoint. Keep CPU and shader bilinear sampling aligned across negative coordinates.
- `pipeline/terrain/spoil.py` bakes a repeating 512 × 512 RG8 height and cavity map from three terrain scans. The steepest cells shed material to their neighbors. The green channel averages obstruction over 16 directions. Keep the separate 2048 × 2048 slope, height and cavity field in `loam.bin`. Signed displacement changes the contact surface. Bump detail and a close parallax trace between the grains are visual only.
- `code/terrain/sods.gd` attaches curved blades, broken stems, branched roots and crumbs to the larger moving pieces on soft ground. The layer shares each piece's rotation, color seed and landing in `code/atmos/fragments.gdshader`. High allows up to 12 tufts per cut, Cinematic 19. Deserts, hard surfaces and Fast omit the tufts. `code/atmos/crumbs.gd` preserves the exact new position after foot or wheel contact. Check suspension and boot clearance after rebaking.
- Keep the developer label in game rule comments and configuration metadata. Never add it to the terrain readout, camera names or player text.

The release tests include `banks`. For an optional software comparison set up the same headless environment and Node dependencies as the gallery. Use the decoded game layers from the first step throughout the run.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://tests/banks.gd -- --swatches --materials
if ($LASTEXITCODE) { throw "Soil fixture failed" }
node tests/banks.cjs --draw
if ($LASTEXITCODE) { throw "Terrain continuity failed" }
node pipeline/terrain/banks.cjs --film
if ($LASTEXITCODE) { throw "Soil film failed" }
node pipeline/terrain/banks.cjs --pack
```

The optional check compares 25,921 samples with the software shader, then checks shared edges and winding from five viewpoints. The film uses the game coordinates, scan layers, geometry and shader functions in a headless software renderer. The sun, shadow map and lens are staged. Add `--resume` only for unchanged inputs. Inspect all 288 frames of `.work/cards/Bank-study.mp4` at 24 fps, then copy it to `captures/field-review/` and rebuild the gallery. Live performance and distant transitions still require a second display.

### Wall finishes

**[FICTIONAL]** Use K on one of the first four structures, N for the next street building, R to replay and C to change framing. K restores the selected site. At normal speed the study cycles through three shapes, one per 7.84 s. Space freezes the debris and the shared dust clock.

- `code/hamlet/wall_losses.gd` places up to three patches per building. The intact material stays opaque. Marked buildings use `chipped.gdshader` with one shared mask, drawn recesses and hairline cracks. A matching batch of individually moving pieces appears only for a nearby, observed event. The mask and the fragments share outline, texture coordinates and tint. A previously unseen event goes straight to its final surface. Check the opening on the retained wall after the front falls. Repairs remove losses in reverse order.
- Street buildings use the same visible terrain notifications as their glazing. A facility uses its own damage stages. A lost finish affects appearance only. The separate panels, open shell, piles, building occupancy, boundary cover and territory state keep their own rules. `mortar.gdshader` uses one flight row and one landing row per batch. The CPU supplies the shelf, slide, grade and final height. `code/atmos/billows.gd` receives the clock and the three sampled contacts. Keep the shader's launch delay, skip and presentation clock in sync with the CPU.
- The headless test `tests/wall_losses.gd` checks 642 patch centres, 31,458 probes on supporting walls, 21,185 points across the cuts in both states and 1,230 separate chips. It exercises all 21 subjects and three shapes per material, orientation on slopes, raised shelves, dust timing, repair, silent reveal and the 12-flight cap. Run glass, openings, shaders, billows and the workshop replays after changing this code. Verify the seam on a moving close camera, both sides of 105 m and pause during a release on monitor 2.
- The [comparison](Art%20review.html#facades) pairs [twelve photographs](../reference/facades/SOURCES.txt) and [a time lapse at 0:05](../reference/aftermath/589237.mp4#t=5) with the five player finishes. The time lapse is accelerated. Treat it as a record of layers coming away. [Surface credits](../reference/hamlet/SOURCES.txt) cover the five CC0 scans. The wall shapes and timing are authored.
- Rebuild only after changing the source geometry or materials. Run `pipeline/hamlet/facade_survey.gd` headlessly, `python -B pipeline/hamlet/wall_spots.py`, then `python -B pipeline/hamlet/wall_maps.py`. The last command checks all 20 original maps in `.work/walls51`. Add `--fetch` to retrieve missing CC0 sources for authoring. Run `python -B pipeline/hamlet/wall_skin.py` and then `pipeline/hamlet/wall_pack.gd` headlessly. Python needs NumPy, SciPy, OpenCV and Shapely 2.1 or later. The current local Shapely installation is under `.work/walls51/lib` and can be added to the process PYTHONPATH. The meshes, charts, mask and compressed arrays under `assets/structures/chips` ship with the player.
- The [film](../captures/field-review/Walls-study.mp4) uses `pipeline/hamlet/wall_scene.gd` headlessly followed by `python -B pipeline/hamlet/wall_textures.py`, `node pipeline/hamlet/walls.cjs --shoot 0 479` and `python -B pipeline/hamlet/encode_walls.py`. This fixture reads the packaged mesh formats, maps, shaders, flight rows and billows. The camera paths, software lighting and shadows belong to the studio. The renderer uses a flat landing surface. Run the gallery generator after rebuilding.

### Occupied cabs

**[FICTIONAL]** The occupants, sizes, postures, expressions, gauge motion and glass model are artistic choices. Retain the literal tag in config and code, outside anything displayed in play. The moving gauges have no calibrated scale. No arm, light or glass value enters the match model.

- `code/column/dashboard.gd` holds four seats, steering hubs, rim angles and grips in the meshes' local coordinates. Three wheels use procedural geometry. The fourth body keeps its original spokes and hub under a fitted circular grip. The same instance angle drives both. Veneers, vents, switches and four instrument faces share one cabin material. `code/column/driver.gd` resolves the shoulder, elbow and wrist chain against each animated grip and seats the legs once. The glove offsets describe the bind pose of these four clothing meshes. Check them after changing a hand or sleeve.
- `code/column.gd` fits a driver below 29 game metres. At 36 or on loss, `code/column/ride.gd` restores the original surface and retires the occupant. Only nearby occupied glass opts into the transparent pass through `code/column/cab_glass.gdshader`. Its shared chassis code keeps rain, wet edges and persistent damage in step. The seated character uses the standard blink, gaze and skin shader. Sheltered cloth stays dry. The seat is visual, with no extra unit, capture weight or sight.
- The third angle mounts the camera in cab space. Scroll changes focal length. Drag has a short travel limit to clear the visor and seats. Cab 91 uses a shorter offset to clear its centre divider. The 288 camera probes use the actual cabin and shell triangles. Preserve the original entry pose when switching back to the pane.
- Run the headless `tests/drivers.gd`, `tests/shaders.gd`, catalogue and the three workshop replays. The driver test covers 16,512 poses and 293,760 glove samples, including changes of stature, suspension and hand position. It checks rest geometry, pause, glass slots, damage, distance gates, retirement, identity on return and wrecks.
- For the [20 s film](../captures/field-review/Drivers-study.mp4), prepare the glass, lamp, portrait and street panorama fixtures below. Run `pipeline/column/passengers.gd` headlessly and then `node pipeline/column/drivers.cjs --shoot 0 479` followed by `python -B pipeline/column/encode_drivers.py`. The animated skeletons, fitted seats, wheel rotations, gauge reading, garment, rain and glass use game data. The soft shadow map, street backdrop and five camera paths belong to this software review. It is independent of the Windows renderer.
- [Cab drivers](Art%20review.html#driving) pairs [nine photographs](../reference/driving/SOURCES.txt) with [a passenger-side turn at 1:43](../reference/aftermath/104479.mp4#t=103). Credits are in [the video ledger](../reference/aftermath/SOURCES.txt). No reference subject appears in the player.

### Driving lights and broken lenses

**[FICTIONAL]** Seven fitting layouts share 204 apertures across the 16 wheeled orders. These are authored game lights. All timing, dimensions, strength, corner loss, steering response, colour, fog, glass optics and preview movement are artistic simulations. Keep the exact code and configuration tag out of in-game text.

- `code/column/lenses.gd` builds the shared shells. `lamps.gdshader` forms the polished edges, vertical bands, concentrically stamped glass, beads of water and broken surfaces. `lamps.gd` follows steering and speed and reads the same four cosmetic marks as the cab shell. Two front and two rear sockets each have their own brightness. A wreck retires them.
- `code/column/road_light.gd` lends short pairs to the nearest visible, active rigs. Fast, High and Cinematic allow one, two and three vehicles respectively. A dark parked vehicle in sun takes no slot. The projected lights use shadow maps. The red pools have no shadows. No visibility, income, contact or movement rule reads a light. The F4 Lights view holds the low beams on and demonstrates a stop and short reverse without altering the live match. When this view is active, D places a preview mark at the selected end. A fresh subject clears the inspection.
- Run `tests/lamps.gd`, `tests/catalogue.gd` and the three workshop replays. Use the glass fixtures below, then run `pipeline/column/night_drive.gd` headlessly and `python -B pipeline/column/rain_print.py --street`. `node tests/lamps.cjs` exercises the shader on 82 representative apertures, including 246 independence checks. `node pipeline/column/night_drive.cjs --shoot 0 383` and `python -B pipeline/column/encode_drive.py` create a 16 s review. The game supplies the meshes, poses, lens and tyre shaders, wet asphalt, beam mask and rain. The software studio supplies its own atmosphere, bloom, contact shadows and reflection. The last shot stages a single loss of power. It does not reproduce the live damage event or measure player frame times.
- Compare with [Driving lights](Art%20review.html#lamplight). [Nine stills](../reference/lamplight/SOURCES.txt) are reference-only. The two clips already have local records in [the video credits](../reference/aftermath/SOURCES.txt).

### Moving wipers and wet glazing

**[FICTIONAL]** All dimensions, motion, rain, friction, film and lighting in this effect are art choices. These values stay in code. The game HUD and F4 captions contain no development markers. Choose Rain in deployment. Open F4, select a wheeled role such as Recovery, then W for the front glass. R crosses to the other half, Space holds the clock and W returns to the previous view. Try D three times to park the wipers and once more to retire the cab. C follows a saved damage mark. No lens advances time or changes the selected unit.

- `code/column/windscreen.gd` holds the four glass centres and three rig settings. Match them to the cab art in `pipeline/column/cab.py`. `code/column.gd` picks the donor independently of paint. The original links and blades move on both shell levels. `code/column/blades.gd` adds a single shared near mesh per donor, with negative UV tags for the fixed pin, arm and carrier. The crease parameters are shared. The fittings retire with the cab. Fourteen of 16 wheeled variants have moving hardware. Variants 90 and 130 use unbroken flat glass without the extra mechanism.
- `code/column/wash.gdshaderinc` shares the stroke with its moving contact shadow and wet edge. With new rig positions update `pipeline/column/sweep.py` and run it once, then run `pipeline/column/showers.gd` with Godot headless. The atlas is a lossless 2304 × 1024 RGBA table. Each cab uses 768 columns and two rows of 512 samples. First and last touch come from 1,025 positions over the half stroke. At 485 texels the blade leaves and touches a second time. Resolve both intervals before filtering ages. Never use a colour transform on this table.
- `code/atmos/runoff.gdshaderinc` handles growth, moving water and the lower image of the sky. `code/hamlet/glass.gdshaderinc` gives the shared pane coordinates and `code/hamlet/rain.gdshaderinc` stops water at the bars or the edge of a hole. Material detail fades with pixel size. The field clock holds under pause. The stage uses the deployment weather.
- Run `tests/showers.gd`, `tests/catalogue.gd` and the workshops replays. For the separate software checks, first run `tests/interiors.gd -- --swatches`, then `pipeline/column/cab_rain.gd` headless and `python -B pipeline/column/rain_print.py`. Run `node tests/rain.cjs` with Playwright and software rendering. It checked 1,631,617 imported and generated vertex positions, 12,870 rubber contact samples and 21 building layouts. It checks pause, parked blades, distance, pane loss and the second contact. Also run `tests/rooms.cjs` and `tests/glass.cjs` with their fixtures.
- `node pipeline/column/showers.cjs --shoot 0 383` and `python -B pipeline/column/encode_rain.py` make the unretimed software study under `.work/cards`. The final shot uses the actual pane shader in front of a soft interior panorama. Copy the verified clip to the field review, regenerate both viewers and test offline. [Nine photographs](../reference/weathering/SOURCES.txt) and [three additional storm clips](../reference/aftermath/SOURCES.txt) remain outside the game. No overhead performance estimate follows from this software render.

### Torn wood and falling crowns

**[FICTIONAL]** The motion, split, growth, timing of dust, contact, material response and persistence are invented visual models. They leave the match rules and cover values alone. The deployment uses the same standing trees, hedges and stones. A round impact tests individual origins inside the disk. Construction uses the whole rectangular plot. Once a plant has fallen, later changes to the ground can move its resting pose. A later building can retire it. Discovery of an older impact recovers its final pose without replaying fresh particles.

Choose **F4 → T → Trees**. R resets the bank. Space holds the current frame. D cycles through seven specimens and C cycles four cameras. The preview shares the field textures while it is open, then restores the original surface. Check that the cut follows the bark, the lower leaves spread across the rim, dust follows contact and the loose chips stay after settling.

- `code/growth/windfall.gd` poses the root, the moving half, the independent hedge or the rotated stone. The solver samples the hard wood of each actual fork. It can support a curved trunk over the gap between two high spots. `code/growth/fracture.gdshaderinc` presses the softer growth onto the near relief. Distant branches use four sections along the stem. The two mesh levels share all 961 cut edges. The five medium pairs total 7,151 triangles, down from 81,864 in the near pairs.
- `code/growth/rind.gdshaderinc` projects the fine ridges of [Bark Brown 02](https://polyhaven.com/a/bark_brown_02) onto the original wood. Credits are in [growth sources](../reference/growth/SOURCES.txt). Only the near view needs the extra relief. The [reference stills](../reference/woodland/SOURCES.txt) and [video](../reference/aftermath/1018178.mp4) stay outside the runtime.
- `tests/woodland.gd` checks the five pairs of broken faces, 4,914 movement frames, 1,851 support points on 2, 4 and 6 m banks, later depressions, dust, plot clearance and returning to a distant stand. `tests/woodland.cjs` reads back displaced vertices from both contact and rest in software GL. This covers the sampled positions on the test bank. Native performance and the swept volume between samples are outside that test.

To rebuild after changing the original trees, use the private profile described above. Python needs NumPy, Pillow, SciPy and Shapely 2. The material script can use its cached CC0 files in `.work/wood47/materials`. Keep the local marks in `crosscut.py` and `windfall.gd` together. The two caps and short rooted halves live in `assets/vegetation/heartwood.res` and the main trees remain in the herbarium.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/growth/scan_wood.gd
python -B pipeline/growth/crosscut.py
python -B pipeline/growth/rind.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/growth/pack_wood.gd
& $godot --headless --accessibility-driver dummy --path . --script res://tests/woodland.gd
```

For [the woodland study](Art%20review.html#woodland), use the existing Bank materials and the local Playwright Core environment. The first command below populates the soil inputs if needed. The studio uses the actual F4 poses, shader bodies, chips and dust timing in a separately lit patch with its own perimeter of trees, grass and a panoramic backdrop.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://tests/banks.gd -- --swatches --materials
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/growth/record.gd
node tests/woodland.cjs
node pipeline/growth/stand.cjs --proof
node pipeline/growth/stand.cjs
python -B pipeline/growth/wood_film.py
```

Review all 384 frames at 24 fps and 1024 × 640 before copying `.work/cards/Woodland-study.mp4` into `captures/field-review/`. Rebuild both viewers with `python -B pipeline/reference.py`. The studio can render a single take with `--slice 0` through `--slice 3`. Use `--resume` only within an unchanged take. When the secondary display is back, check F4, the field after successive impacts and low camera performance with the actual player.

### Faces, gaze and the near camera

**[FICTIONAL]** The four clothing meshes use twenty procedurally painted 512 px face tiles in five columns. The skin file holds tangent relief, roughness and a bead mask. The portrait sheet carries surface colour and signed shape. The two domes use an offset of one tile in UV0. Keep the continuous projection in UV2 so the eyes and lids share the projection and skin tangents. The head rotation follows the rig, including the map gesture. The eye motion, blink timing, flush, cloth, sweat, rest and pose interpolation are invented. None of the [reference photographs](../reference/faces/SOURCES.txt) supplies face data.

In F4 pick any group on foot. C isolates one person, G selects the same person’s pack and R cycles the group. Repeat C or G from that view to restore the previous lens. Freeze to check the closed lids or change member. Try the scout with the map, then switch to a vehicle to check lens limits. Inspect the strap below each jaw at a low angle. The four rebuilds retain the original triangle counts.

The `portraits` case of `tests/check.py` checks all twenty face designs in four wardrobes, UV tags, head tracking over 3,840 poses, wetness from exertion, recovery and pause. `catalogue` checks six user interface sizes. The three `workshops` resolutions exercise the buttons and camera. For an optical check use headless Godot with `--script res://pipeline/people/study.gd -- --film`, run `python -B pipeline/people/plates.py`, then `node tests/portraits.cjs` with the same offline Playwright setup as the room study. This checks 60 open and shut pairs plus twenty blink and reading cycles, 260 frames total. It reads the depth-tested dome pixels and checks the skin is actually in frame.

To rebuild [the study](Art%20review.html#faces), keep the street panorama prepared for the window study in `.work/cards/glass/sky.jpg`. Run `python -B pipeline/people/camera.py`, `node pipeline/people/studio.cjs look` and `python -B pipeline/people/portrait_film.py`. Check the 384 frames before copying `.work/cards/Portrait-study.mp4` to `captures/field-review/` and rebuilding the gallery. The offline studio uses the exported joint matrices, actual skin program and material settings under separate lighting. It crops to the main body mesh, excludes the handheld props and uses a slower fourth take. Review the full field scene in the native renderer separately.

### Upper deck and moving crews

**[FICTIONAL]** Barracks, Motor pool and Flight deck add a worker above the trestles. In F4 open Structures, select one and use **Lift** or **L**. **C** toggles the detail camera. **R** repeats with the same framing, even if paused. The 16 s replay slows the job for inspection. Live work follows actual build progress, including changes to construction speed. The guide, gate, overhead carriage, bundle and sliding clamps are temporary visuals, outside the roster, sight, selection, collision map and income calculation.

**[FICTIONAL]** `code/hamlet/hoist.gd` owns the traveling rig and grade. Two lines stay attached at the moving endpoints. `code/hamlet/deck_hand.gd` solves both feet, the two different grips and the turn on the upper deck. Keep the top of the platform at 1.853 in both the animation and `pipeline/raised.py`. The upper posts end below the shoulders. The gate swings outside the ladder posts and in front of the neighboring fabric. When editing the motion, check the approach and the reverse path. The lower workers use the existing trestle and one carried plank per trip.

**[FICTIONAL]** `tests/loading.gd` checks all four forces and two extra builds. It samples 2,406 poses, including 2,124 between-contact checks for the knees, toe boxes, upper lip, rail ends and gate. It also checks 84 glove contacts on the ladder and 84 against the actual cladding mesh. The building replay checks climb, hold, framing, restart, release, descent and completion at 720p, 1080p and 2160p. For art review use the [comparison](Art%20review.html#lift). The seventh reference opens the roof installation at 0:21. The study uses the game meshes, grade-zero ground and poses with studio light, background and cameras. It does not establish in-game rendering or frame rate.

```powershell
# [FICTIONAL] Optional prop bake and offline Lift study. Run these from the project root.
python -B pipeline/raised.py
& .\runtime\Godot_v4.8-stable_win64_console.exe --headless --accessibility-driver dummy --path . --script res://tests/loading.gd
& .\runtime\Godot_v4.8-stable_win64_console.exe --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/lift.gd
python -B pipeline/hamlet/lift.py
# Reuse .work/cards/visits/street.npz and the environment from the street studies.
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 8 --python-exit-code 1 --python pipeline/hamlet/raise_film.py -- film
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 4 --python-exit-code 1 --python pipeline/hamlet/raise_film.py -- pack
```

The local encode is `.work/cards/Lift-study.mp4`. Check 384 frames at 24 fps and 1024 × 640, review the cut to both hands and the empty lifting bar, then copy to `captures/field-review` and rebuild the gallery with `python -B pipeline/reference.py`. The published gallery keeps five study frames. Source credits and file digests are in `reference/lift/SOURCES.txt` and `reference/aftermath/SOURCES.txt`.

### Crater surface and offline study

**[FICTIONAL]** The [USGS Cinder Lake survey](https://www.usgs.gov/data/cinder-lake-crater-field-uncrewed-aerial-system-derived-digital-elevation-models-2023-and-2024) provides sixteen shapes from a lunar training area. The [terrain source record](../reference/terrain/SOURCES.txt) lists the 2023 files, processing, CC0 terms and attribution. Keep `reference/terrain/cinder.npz` and `cinder.jpg` locally. The optional `pipeline/terrain/survey.py` downloads source windows if the originals need replacing. Ordinary rebuilds are offline.

The atlas is 1024 × 1024 RGBA half-float. Each of sixteen 256 × 256 tiles contains height, exposed ground, bump and deposit masks. Eight orientations per tile give 128 silhouettes. Match the height probes in `tests/earthworks.gd` after any shader change. For [the offline crater study](Art%20review.html#earth), sample the same location as the soil replay. The 16 m patch includes the actual terrain heights at Cinematic spacing and the final debris transforms. The camera, lighting and dry material blend are separate from the game. Run with the environment above and the local dependencies in `.work`.

```powershell
python -B pipeline/terrain/forms.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/section.gd
python -B pipeline/terrain/paint.py
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/terrain/studio.py -- film
```

Inspect `.work/cards/Crater-study.mp4` and the three stills (`soil000`, `soil078`, `soil139`) under `.work/soil31`. Use `film resume` only for an interrupted render with unchanged inputs. Copy the reviewed movie to `captures/field-review` then run the reference generator below.

### Vehicle study

**[FICTIONAL]** `pipeline/column/breakup.gd` welds seams in the decorative surfaces and groups the original parts, splitting long canvas on triangle edges. `interior.gd` builds the cabs and glass edges. `press.gd` subdivides canvas where it folds. `casing.gd` retains the wheel dish on an exposed rim. Rebuild after any change to the body meshes or material slots. The 29 compressed resources in `assets/units/column/salvage` add about 12 MB across 24 bodies, four fabric resources and the shared rim. Keep the original paint mesh shared. `code/column/stripped.gdshader` suppresses only the replaced surfaces. `code/column/wreckage.gd` animates 218 groups across the roster, presses 27 loose pieces of fabric into folds, fits each part to the terrain and resettles after a cut. Newly visible old wrecks go straight to rest. `code/rays/scene.gd` refreshes its parts the first time it sees the changed geometry. `tests/wreckage.gd` checks the face counts, all 132 openings across 16 cabs, rays, pause, deterministic playback, ground contact and local resettlement.

**[FICTIONAL]** Run the terrain section and paint steps above first. Keep the [credited material inputs](../reference/column/SOURCES.txt) on F:. The first command rebuilds the shared game texture. The remaining commands rebuild the wrecks and wide ground, extract five game poses with the loose parts in motion and render an offline material approximation. The passage step writes the verge plants. The studio omits the in-game smoke and transient particles.

```powershell
python -B pipeline/column/wear.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/column/breakup.gd
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/section.gd -- wide
python -B pipeline/terrain/paint.py --wide
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/passage.gd
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/column/stages.gd
python -B pipeline/column/damage.py
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/column/studio.py -- film
```

Check `.work/cards/Wear-study.mp4` at all five conditions, then review the final pass across the cab. The stills for the viewer are `wear000`, `wear125`, `wear167`, `wear199` and `wear231` under `.work/cards/wear`. Update the copy in `captures/field-review` after review.

### Folded bodywork

**[FICTIONAL]** The 24 ground shells start with their imported meshes. The first visible wear requests the matching `assets/units/column/shaped/body*.res` in `code/column/panels.gd`. Queue by path and hold waiting actors weakly. Keep the scene-tree callback alive while the subject is frozen. Fine and coarse levels share all old vertex addresses, material slots and UVs. Preserve the original mesh for rigid light queries. A wheeled wreck switches to separate folded panels and interior and discards its hidden fine shell. The eight tracked shells still show their fine geometry. A late arrival must preserve stripped slots and leave separate cabins alone.

**[FICTIONAL]** `anchors.res` contains 20,875 sampled art positions. They only choose where paint breaks. Four slots retain the first pair and rotate the next pair. The same body-space projection drives the displaced surface and the creased paint in `code/column/crease.gdshaderinc`. Use the second mip level for motion and the filtered slopes for shading. The 16 layers of `creases.dds` carry height, two slopes and peeled coating. Keep the cab reference and all four marks on the shell, exposed interior and folded panels. A pane has a constant color attribute across all its triangles. The 132 separate windows on the 16 wheeled models use different layers of the existing fracture atlas within one vehicle. Decorative lights keep the reserved ID. No surface choice changes any game rating or outcome.

From F4 → Units use D to advance wear on a moving ground vehicle. C follows the latest mark. R shows another existing one. D under this lens advances and refocuses. C again restores the previous lens. At a wreck R replays the loose cargo and C can enter the opened cab. The workshops replay checks both streamed meshes before recording `works-fold` and the wheeled sequence. During the next live test check highlights across motion, reverse camera direction, freeze and switch between wreck and fresh vehicle.

Keep the existing bodies and the whole `shaped` folder backed up before replacing anything. The following commands stage all 26 generated files. Run from the project root with the portable executable. The bake reads the currently imported body meshes. Run the variant generators first if those inputs have changed.

```powershell
$godot = ".\runtime\Godot_v4.8-stable_win64_console.exe"
python -B pipeline/column/creases.py
if ($LASTEXITCODE) { throw "Fold artwork failed" }
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/column/panels.gd
if ($LASTEXITCODE) { throw "Mobile sheets failed" }
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/column/panels.gd -- pack
if ($LASTEXITCODE) { throw "Compressed creases failed" }
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/column/anchors.gd
if ($LASTEXITCODE) { throw "Panel sites failed" }
$staged = ".work/panels42/shaped"
$parts = @(Get-ChildItem -LiteralPath $staged -File -Filter "body*.res")
if ($parts.Count -ne 24) { throw "Expected 24 vehicles" }
$parts | Copy-Item -Destination assets/units/column/shaped
Copy-Item -LiteralPath "$staged/anchors.res","$staged/creases.dds" -Destination assets/units/column/shaped
& $godot --headless --accessibility-driver dummy --path . --import
python -B tests/check.py --only bodywork wear wreckage shaders workshops-720 workshops workshops-2160 --replay source
node tests/bodywork.cjs
```

The bodywork case also decodes the installed BC7 layers into `.work` for the software shader checks and the study. The latter uses the soil and grass caches prepared under Wheel marks, plus the original game trees. Record the poses and prepare the textures once. Blender runs in CPU background mode. Use `film door` and `film truck` for separate halves or `film` for all 288 frames. Add `resume` only to finish interrupted work on identical inputs.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/column/verge.gd
& $godot --headless --accessibility-driver dummy --path . --max-fps 240 --quit-after 5000 --script res://pipeline/column/siding.gd
python -B pipeline/column/pressure.py
$blender = ".\.work\tools\Blender\blender.exe"
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/column/rolling.py -- panels film
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/column/rolling.py -- panels pack
```

Check frames 012, 064, 121, 202 and 280, then review the 24 fps movie `.work/cards/Panel-study.mp4`. Copy the accepted version to `captures/field-review`, run `python -B pipeline/reference.py` and check the [comparison](Art%20review.html#panelwork) and [photo credits](../reference/panels/SOURCES.txt).

### Street cover

**[FICTIONAL]** Use the terrain section and paint commands above for the cut ground, then these steps for the unbroken surface and the three strips. The wall, hedge and gate each get 84 frames at 24 fps. The review follows the pieces as sampled by the game clock. The canopy, ground shading and sunlight are studio approximations. The moving plume is absent.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/section.gd -- intact
python -B pipeline/terrain/paint.py --intact
python -B -c "import sys; sys.path.insert(0,'pipeline/cards'); from prepare import masonry; masonry()"
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/boundary.gd
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/terrain/boundary.py -- film
python -B tests/check.py --only borders shaders destruction
```

Check `.work/cards/Cover-study.mp4` and frames 000, 071, 165 and 249 under `.work/cards/cover`. Update the movie in `captures/field-review` and rebuild both offline views. The [two Geograph photographs](../reference/boundaries/SOURCES.txt) are unmodified CC BY-SA 2.0 comparisons with creator credits. Keep them separate from the shipped artwork.

### Wheel marks and the moving ground study

**[FICTIONAL]** The first command builds the shared detail texture from the [four CC0 Muddy Tracks maps](../reference/terrain/SOURCES.txt). Keep the original NPS photograph with the references. Use the cut section and paint steps from Crater surface above, and the material preparation steps from Vehicle study. The wide sample surrounds the finer patch so that the full turn stays in view.

```powershell
python -B pipeline/terrain/ruts.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/section.gd -- wide
python -B pipeline/terrain/paint.py --wide
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/passage.gd
& .\.work\tools\Blender\blender.exe --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/terrain/drive_studio.py -- film
python -B tests/check.py --only ruts shaders wear
```

Review `.work/cards/Tracks-study.mp4` and stills 045, 119, 264 and 318 from `.work/cards/prints`. The 360 frames use two actual F4 pose sequences, the pressed ground samples and game plant meshes. Plant placement, the finish and lighting use an offline approximation. The studio omits spray and accumulated dirt on the vehicles. Check those in F4. Replace the reviewed copy in `captures/field-review` before generating the browser views.

### Footprints and the walking study

**[FICTIONAL]** The 128 × 256 right sole in `assets/terrain/sole.bin` is an original game texture. Its four channels contain pressure, rim and two slopes. A second two-channel image holds the filtered shape used on terrain pages. The combined file is 196,608 bytes. Adjust the shape in `pipeline/terrain/soles.py`. If changing the shoe itself, keep the anchor and outward angle in `plant_leg` aligned with `pipeline/people/footwear.py`. The divided sole, laces, toe cap and stitched panels use the existing skin, garment atlas and toe joint.

Use the source actor components in `.work/Performers/source.npz` from `pipeline/people/textile.py` and the cut, wide grid and vegetation from the preceding terrain studies. Run the tailor and import only for mesh changes. Blender runs without a window. Keep temporary files, caches and tool profiles on F:.

```powershell
$blender = ".\.work\tools\Blender\blender.exe"
$env:BLENDER_USER_RESOURCES = "$PWD/.work/BlenderStudio"
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/people/tailor.py
& $godot --headless --accessibility-driver dummy --path . --import
python -B pipeline/terrain/soles.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/hike.gd
python -B pipeline/terrain/soles.py --poses
python -B pipeline/terrain/soles.py --sheets
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/terrain/foot_studio.py -- film
python -B tests/check.py --only footfalls debris ruts shaders actors gestures workshops-720
```

The Blender script also accepts `walk` and `jog` as independent jobs. Run `pack` after both are complete. Review all 348 frames of `.work/cards/Boots-study.mp4` at 24 fps. The pressure pages, displaced clods, character rig, transforms and contact times come from the game. Lighting, grass distribution, weather and camera use the studio scene. Check spray in the live player. After reviewing the film copy it into `captures/field-review` and rebuild the reference gallery. It uses stills 072, 203, 245 and 347 in `.work/cards/soles`.

### Rainwater and wet clothing

**[FICTIONAL]** In rain, `code/terrain/rain.gd` tracks up to 160 recent groups of cuts, with at most 14 cuts per group and 24 nearby surfaces. Each survey reads the sculpted ground on a grid of at most 50 × 50 cells. A match samples up to 48 points per update in batches of six. The worker in `code/terrain/puddle.gd` uses only the copied heights. Eight-way flood tests find a level below the lowest outlet. A dry saddle separates neighboring pools. Water begins rising after 0.77 s and settles by 9.35 s. A new cut resamples that area. A foundation removes intersecting basins. These are bounded visual approximations. The sheet has no collision, territory, visibility, pathfinding or damage effect.

**[FICTIONAL]** The sheet uses a shared material and per-instance filling and six ring events. `shallow.gdshaderinc` displaces it vertically and shades the remaining water column. `rainwater.gdshader` adds nearby on-screen opaque reflections against reversed depth. Off-screen, transparent and distant objects fall back to the sky. `skywater.gdshader` omits the screen read when reflections are off. Fast omits the match sheets. F4 Pools forces a small private sample in any weather, including Fast. See the [Godot screen texture limitations](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html) and [spatial shader outputs](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html).

**[FICTIONAL]** `pipeline/people/tailor.py` stores the side and original height above the sole in UV2.y on non-face vertices. Retain UV2.x for portrait selection. Regenerate the four crew models with the tailor command above if the binding changes. `walker.gd` updates two independent wet hems and the field clock fades them after leaving. Lowering the foot strengthens the wake from its swing. `ride.gd` supplies both ends of each side to `Rain.roll`. Spray begins at the waterline only where a posed contact reaches it. The audio mixer routes a wet heel to one of three shallow or three deeper takes. A dry floor above the pool keeps its usual step. Preserve the [CC0 audio sources](../reference/atmos/SOURCES.txt) and [reference credits](../reference/terrain/SOURCES.txt).

Use the same ground and precursor files as the footprint study. The audio command needs the local FFmpeg package, NumPy and SciPy. Reimport after regenerating audio or models. Run the Blender commands in the background. Independent `fill` and `walk` batches followed by `pack` also work.

```powershell
$env:PYTHONPATH = "$PWD/.work/video19"
python -B pipeline/atmos/mix.py --water
& $godot --headless --accessibility-driver dummy --path . --import
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/terrain/hike.gd -- pool
python -B pipeline/terrain/soles.py --poses --pool
python -B pipeline/terrain/soles.py --sheets --pool
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/terrain/rain_studio.py -- film
python -B tests/check.py --replay source --only shaders audio rainwater ruts footfalls workshops-720
$env:NODE_PATH = "$PWD/.work/qaengine/node_modules"
node tests/water.cjs
node tests/glass.cjs
node tests/bodywork.cjs
```

`tests/water.cjs` runs the same reflection and wave functions in an offline headless SwiftShader context with a synthetic depth image. It checks reflected colors, intervening silhouettes, misses, growth and decay. It cannot measure Vulkan performance or confirm the final material. Review 384 frames of `.work/cards/Rain-study.mp4` at 24 fps. The cut, waterline, contact times, damp fabric, poses and dislodged stones use the game data. The lighting, droplets, camera and surface shading use the studio. Copy the reviewed film to `captures/field-review`, then rebuild the gallery. The stills come from frames 091, 241, 268 and 302 in `.work/cards/water`. In the next allowed Vulkan run, check `rain-pond`, `rain-edge`, `rain-wading`, `rain-exit` and `rain-wheels` from the workshops replay.

### Occupied rooms

**[FICTIONAL]** In a game, garrison a visible house or one of the four windowed facilities. In F4 → Structures select **Room** or press **U**, then try **C**, **Space** and **R**. **Entry** also shows the occupied interval. The street scene in the [room comparison](Art%20review.html#inhabited) uses a birch house. Its [six photo credits](../reference/rooms/SOURCES.txt) describe the visual cues.

**[FICTIONAL]** `code/company.gd` hands one existing section member to `code/hamlet/inhabited.gd`. Create the near view within 48 m, hold to 58 m and close on loss of visibility, exit, evacuation or removal. Keep the first two people available for delivery while working. The camera sees one dressed alcove. The bunker has no sash. A light mask on layer 19 confines the practical fill to the actor and props. The light sheets store room occlusion, window exposure and lamp exposure. The transparent pane shares the fracture sheet and window marks with the opaque material. Ray-query geometry still uses proxies. These visual details add no match state.

Use the workspace and temporary paths above. Regenerate the paper, four sets and their lighting only if the sources change. The Blender step accepts one style number from 0 through 3 for a partial bake.

```powershell
$blender = ".\.work\tools\Blender\blender.exe"
$env:BLENDER_USER_RESOURCES = "$PWD/.work/BlenderStudio"
python -B pipeline/hamlet/stationery.py
if ($LASTEXITCODE) { throw "Stationery failed" }
& $blender --background --factory-startup --threads 2 --python-exit-code 1 --python pipeline/hamlet/occupied.py --
if ($LASTEXITCODE) { throw "Room lighting failed" }
& $godot --headless --path . --script res://pipeline/hamlet/sets.gd
if ($LASTEXITCODE) { throw "Room packing failed" }
```

Inspect the four meshes and stationery in `.work/rooms43/staged/`. Back up the installed set, then copy these five resources together to `assets/structures/rooms/` and run a headless import. The checks cover 41 performances, 21 openings, all four light sheets, member ownership and release, paused poses, damaged panes and the pair delivering supplies. The optional Node test uses the decoded BC7 layers and the actual material functions in software. It requires the same headless environment as the other Node tests.

```powershell
python -B tests/check.py --only interiors passages shaders workshops workshops-720 workshops-2160 --replay source
& $godot --headless --path . --script res://tests/interiors.gd -- --swatches
if ($LASTEXITCODE) { throw "Window fixture export failed" }
node tests/rooms.cjs
```

For the 384-frame studio study, first prepare the portrait and building materials, the Entry study surfaces and the Glass study sky and fracture sheets. The lens, reflections, background and practical light intensities are staged. Studio frames are useful for checking fit and timing. Verify sorting, illumination, ray proxies, layer masking and frame time in a native run on monitor 2.

```powershell
& $godot --headless --max-fps 180 --quit-after 750 --path . --script res://pipeline/hamlet/indoors.gd
if ($LASTEXITCODE) { throw "Room poses failed" }
python -B pipeline/hamlet/sightline.py
if ($LASTEXITCODE) { throw "Room assembly failed" }
& $blender --background --factory-startup --threads 8 --python-exit-code 1 --python pipeline/hamlet/sweep.py --
if ($LASTEXITCODE) { throw "Room clearance failed" }
& $blender --background --factory-startup --threads 8 --python-exit-code 1 --python pipeline/hamlet/readers.py -- film
if ($LASTEXITCODE) { throw "Room rendering failed" }
& $blender --background --factory-startup --threads 8 --python-exit-code 1 --python pipeline/hamlet/readers.py -- pack
```

The three shots can be rendered separately by adding `first`, `second` or `third` after `film`. Add `resume` only for unchanged inputs. Inspect `.work/cards/Room-study.mp4`, verify 384 frames at 24 fps and copy it to `captures/field-review/` before regenerating the reference gallery.

### Entering and leaving buildings

**[FICTIONAL]** `code/sim/quarters.gd` stores the entrance with the room. `frontage` accounts for the setback, yaw, workshop bay and bunker porch. The match prefers a reachable front landing and retains the perimeter fallback. A section still becomes an occupant on reaching its reservation. The visual sequence is separate and does not hold up a change of orders.

`code/company.gd` responds to a visible change of occupancy. `code/hamlet/passage.gd` queues the actual walkers, follows the risers and hands the group back to the normal formation. A reversed order keeps people already outside in view. The first arrivals can start fortifying. A hidden section, alternate approach, destroyed entrance or a view from 154 m or more can skip the performance. `code/hamlet.gd` keeps a street address for each non-vehicle lot. `masonry.gdshader` uses UV2 group 9 for hinged leaves, 10 for glass, 3 for rolling shutters and the per-instance `entry` amount. The bunker has an open porch. The ray geometry for moving doors and shutters reads the same opening fraction. A civilian front returns to its cached shadow once closed. Detached panels inherit the final opening. `tests/passages.gd` checks these cases along with early exits, blocked approaches, disappearance and handoff to the working pair.

There are 18 hinged fronts and three shuttered ones. The following optional commands regenerate the hinged meshes, then record a complete F4 → Structures → Barracks → Entry cycle. Save the previous resources first. The narrow pack step checks the existing geometry before replacing the fronts. Rebuild the detached panels, moving shadows and exposed rooms from the updated fronts. The stored hinge must agree between both states. The five settled rubble heaps are independent. If the aperture geometry changes, also revisit furnishings, partitions, cut faces and thresholds.

```powershell
$env:RAINSHADOW_HAMLET = "$PWD/.work/entrances"
python -B -c "import sys;sys.path.insert(0,'pipeline/hamlet');import architecture as a;a.facilities(2);a.housing()"
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/pack.gd -- entrances
Remove-Item Env:RAINSHADOW_HAMLET
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/pieces.gd
python -B pipeline/hamlet/pieces.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/pieces.gd -- pack
python -B tests/check.py --replay source --only openings passages sites catalogue workshops-720
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/hamlet/visit.gd
python -B pipeline/hamlet/visit.py
& $blender --background --factory-startup --threads 12 --python-exit-code 1 --python pipeline/hamlet/porch.py -- film
```

The studio also accepts `in` and `out` as separate renders followed by `pack`. Check all 288 frames at 24 fps in `.work/cards/Entry-study.mp4`. The neighborhood, light and camera are staged. The people, building, opening amount and step motion come from F4. On approval replace the clip in `captures/field-review` and run the reference rebuild. The comparison uses stills 022, 067, 109 and 205 in `.work/cards/visits`.

### Character and structure clips

Use these optional commands to re-render the other three studio clips. Re-extract the five meshes with `ruins.gd` after replacing the loose or open resources. `prepare.py` uses the exposed room between the two falls. A full rebuild takes several minutes per clip. Inspect the output under `.work/cards` before updating `captures/field-review`. Use `-- 2 crew` with the stages script for stills of the workbench or `-- 2 sacks` for the carriers. With all earlier frames already rendered and unchanged, add `--fortify` to `motion.py --force` to refresh frames 265–431 only. The offline gallery uses frames 318, 361 and 373. The 24 fps offline clips omit the field lighting, air and ground passes. They cannot replace live acceptance.

```powershell
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/cards/stages.gd -- 2 film
python -B pipeline/cards/motion.py --force
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/cards/reader.gd
python -B pipeline/cards/motion.py --reader --force
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/cards/ruins.gd
python -B pipeline/cards/motion.py --ruins --force
```

### Dust and smoke

**[FICTIONAL]** Keep the original collapse clip and its `.work/cards/decay` meshes. `pipeline/atmos/roll.py` bakes four evolving 3D density fields in arbitrary visual units. It stores integrated opacity, opposing light differences and a fill or heat channel. The indexed texture array keeps adjacent frames out of the mipmaps. Rebuild one bank with `--bank 0` through `--bank 3`, then `--pack`. With no arguments the script builds and packs all four. The remaining commands export the game poses and rasterize a depth buffer from the posed triangles for an offline comparison. The offline color and illumination are approximations. No gameplay data is read from the film.

```powershell
python -B pipeline/atmos/roll.py
& $godot --headless --accessibility-driver dummy --path . --script res://pipeline/atmos/poses.gd
python -B pipeline/atmos/study.py --film
python -B tests/check.py --only shaders billows openings
```

Review `.work/cards/Dust-study.mp4`, then copy it to `captures/field-review` and rebuild the viewer. It shares the clean film's 168 frames and framing. In the [building comparison](Art%20review.html#breach), use **Show dust** at 2.6 s and 5.3 s. The switch preserves position and playback speed. Comma and period step through the game films.

### Reference gallery

`pipeline/reference.py` rebuilds both local HTML views, posters and the studio copies from the documented local sources. `tests/content.py` checks links, the source inventory, all 73 portraits, default metadata and developer-only tags. For browser behavior use the local headless Edge check. The test disables the GPU and blocks external requests.

```powershell
python -B pipeline/reference.py
python -B tests/content.py
$env:NODE_PATH = "$PWD/.work/qaengine/node_modules"
$env:PLAYWRIGHT_BROWSERS_PATH = "$PWD/.work/browsers"
node tests/references.cjs
node tests/water.cjs
```

