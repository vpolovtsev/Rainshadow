# Breaking contact

**[FICTIONAL]** All timings, extents, sight tests, attachment points, sounds and rendering models are game values. [Play the 45-second recording and compare the native stills](atlas/screens.html) or [open the film](atlas/screens/withdraw.mp4). Camera, movement, events and sound are from the Windows player. [Photographs and exterior studies](../reference/screens/SOURCES.txt) informed the artwork.

For the current smoke renderer, launch trails and night shots see [Through the smoke](WHITEOUT.md). [Compare the lighting](atlas/whiteout.html#comparison) or [play the film](atlas/whiteout/light.mp4).

For the movement pass after this recording see [Ground disturbance](WAKES.md). [Compare the dust layers](atlas/wakes.html#comparison) under the same tank at the same instant.

## Try it

- In a match, select one or more tanks or foot sections and press **Z** to put up smoke. Units keep their orders. The nearest visible threat influences the throw. In an empty field the unit uses its facing.
- **Shift + Z** also orders a withdrawal. A short open route behind a tank lets it back up. An obstacle may require it to turn. An ordinary move takes priority. The tracks brake before reversing direction. The turret can hold the bearing it had at launch as the hull turns underneath. This pose never reads a hidden target.
- A move away from a visible opponent during recent incoming fire can spend a ready charge. Your clicked destination stays put. A unit under fire never decides on its own to run away from the position you gave it. Computer players may order a withdrawal when a unit has lost enough health. Nearby friendly smoke delays another automatic release.
- Try a mix of ready and reloading units. Only the available units spend a charge and receive that order. Sections inside buildings or on the way in are unavailable. A section in an open trench can throw. Allow time to file out if you also order movement.
- In **F8**, place friendly models. Press **V** to select one, **Z** to throw, or **Shift + Z** to withdraw. Automatic use is off here. **K** holds or runs time, **.** advances a tick and **J** or **L** changes speed. Pan around the bank during a hold. The smoke keeps its shape. **F3** clears the display.
- For dust, select a tank or gun and use **F** in the Sandbox. **Ctrl-click** to reach the ground. Switch maps to compare a dry patch against a wet street and snow. Use a move order to compare the tail at idle with the first pull into motion.

## Tuning the game

Use **Edit Balance.cmd** and open **Smoke**. The same keys live under `rules` in [data/balance.json](../data/balance.json). Change only the desired keys in your local `player/balance.json`. Keep its `_notice` tag. A full existing override masks matching defaults. Run **Check Balance.cmd** and restart. See [the editing guide](BALANCE.md).

| Key | Initial setting | Meaning |
|---|---:|---|
| `foot_smoke_cooldown` | 45 | Seconds between section throws |
| `tank_smoke_cooldown` | 58 | Seconds between three-canister volleys |
| `foot_smoke_radius` | 5.4 | Peak game radius of one section bank |
| `tank_smoke_radius` | 6.8 | Peak game radius of each of the three banks |
| `smoke_time` | 14 | Seconds on the ground including growth and fade |
| `fallback_distance` | 24 | Preferred distance before checking obstructions |

Durations use the simulation clock. A camera cut, pause, graphics change or lost carrier cannot restart a bank. The throw, fuse and flight precede ground time. Cooldown begins at the command. [Smoke](../code/sim/smoke.gd) owns these timings and the fixed drift. The six data fields control play without shader changes.

## What smoke conceals

An expanding bank interrupts observation and direct acquisition along a line crossing its footprint. A second observer with an open angle can keep a contact on the team map. The first gun still needs a clear path to track it. Very close contact remains possible. An order to fire at a point can still land there. Smoke adds no armor, heals no damage and cannot erase a shell on its way.

Only the active footprint affects sight. A thin curl above the ground can stay visible after sight returns. The test is two-dimensional, including for overhead units. A cloud observed late appears at its current age without replaying its source or identifying the hidden unit. Dust, exhaust, building debris, damage smoke and weather are visual effects only.

## How the image is made

- [People](../code/people.gd) select a member of the section. [Arm poses](../code/people/load.gd) take one hand off the rifle, plant a foot, turn the shoulders and release a model from the moving hand. [Screen](../code/atmos/screen.gd) handles flight, contact, residual motion and a jet through the canister valve. Tank sockets follow the upper assembly separately from the hull.
- [Banks](../code/atmos/screen_bank.gdshader) integrate light and extinction through a moving density field up to scene depth. A lifted fold erodes at the end of the burn. [Shadows](../code/atmos/screen_shadow.gdshader) use the same shape. [Veil](../code/atmos/veil.gd) protects covered pixels from the later surface lighting pass. Keep [the atmosphere update](../code/rainshadow.gd) before lighting presentation so the first draw is protected too.
- [Fittings](../code/column/vents.gd) use the sprung body origin, with local positive Z pointing aft. Keys use ten times the design index plus the faction index. The 24 road and tracked variants have 25 emission points, including paired outlets on the Type 99A. The recovery vehicles share four registrations with their respective donor bodies. Where the sculpture has no exit, a formed pipe, cowl or riser finishes the opening. These are visual fits to the game models. A variant or replacement mesh may need different registration.
- [Motors](../code/atmos/motors.gd) follow acceleration and speed. A continuous short jet and heat distortion leave the hull. Individual puffs drift in world space. Cold weather increases the visible vapour. A wreck stops making new motor puffs. Its previous puffs finish drifting and its damage fire has a separate lifetime.
- [Soil](../code/atmos/soil.gd) samples each patch under the barrel and at the hit. The low blast spreads sideways. A distinct rising core at contact sheds particles from [spray](../code/atmos/spray.gd). The strength depends on muzzle height, surface, rain depth and weapon appearance. [Streaks](../code/atmos/streaks.gd) hand off one arrival to the impact presentation. Damage and terrain edits stay on the authoritative match tick.
- [Foley](../pipeline/atmos/smoke_foley.py) synthesizes the short launch, ground rattle and sustained hiss. The Sandbox uses the same sound cues. The film uses the captured mix.

In the first recording, all banks used independent lighting with ten close slots. High and Cinematic now share light within a volley. Different volleys can still overlap and change blending order with the camera. Fast uses a shorter integral without the extra ground shadow. The pool limits for motor jets, released wisps and soil rolls are 64, 224 and 196. Far effects have less detail. Effects never determine contact rules.

## Repeat the study

Run one engine process at a time. From the project root, `python -B tests/check.py --only smoke shot_dust smoke-camera dust-camera motor-camera` exercises orders, sight, braking, surface and attachment logic and the camera paths. Do not run the player at the same time.

Use [inspect_player.py](../pipeline/inspect_player.py) with each preset below and `--name release100-<preset>` on a suitable Windows inspection display. The recording requires the exported player. Keep native resolution and the recorded display clock.

| Run | Presets |
|---|---|
| Banks and withdrawal | `smoke-2160` · `smoke-film` |
| Dry, wet, cold | `shot-dust-2160` · `shot-dust-wet-2160` · `shot-dust-cold-2160` · `shot-dust-film` |
| Hulls and trails | `motors-2160` · `motors-cold-2160` · `motors-film` · `motors-winter` |

Run `python -B pipeline/atmos/screens_proofs.py release100` for the 105 full-size frames and `python -B pipeline/atmos/screen_reel.py release100` to join the 15 takes. These tools use Pillow, NumPy and imageio-ffmpeg. [Content checks](../tests/content.py) check labels, links, frame sizes, source records, film duration and audio.
