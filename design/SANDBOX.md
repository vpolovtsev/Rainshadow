# Sandbox

Choose a landscape, seed, sky and time of day at deployment. Choose **Sandbox** or press **F8**. The field starts with your normal base and two formations. You can place units from all four rosters, drive them and change the field. The whole map is visible. No computer players, automatic attacks, income or victory timer interrupt the test.

![The field frozen on first contact. A formation and the playback clock remain visible.](atlas/playback.webp)

## First test

1. Pick a card and click on open ground. **R** turns the footprint. Hold **Shift** while placing to make several copies. In Structures choose **Watch build** to see the crew and scaffolding.
2. Press **V** for selection and right-click to move a formation. **Space** follows it. The wheel changes distance, **Q / E** rotate and **Page Up / Down** change the angle.
3. Use **F** for Fire and choose Light, Heavy or Ruin. Click the subject. Use **Shift-click** to freeze on the initial contact. A selection adds a short streak. You can test a surface with nothing selected.
4. Use **period** or **+1 frame** to move forward one simulation tick. Move the camera around the result. Try **Ctrl+Shift-click** underneath the subject to cut the ground. The counter restarts at zero for the new impact.
5. **K** plays or freezes. **J / L** step through playback rates from 0.25× to 4× and start playback. Click a rate to play at that speed. **P** opens the pause menu where you can reset the field or leave it.

## Field controls

| Control | Result |
| --- | --- |
| Shift while placing | Repeat the current card |
| Shift in Fire | Hold on first contact |
| Ctrl in Fire | Reach the ground under the pointer through a visible object |
| Right-click in Place or Fire | Cancel the tool |
| − 1 h / + 1 h | Move the sun and street lighting, including on a held frame |
| Hold sun | Keep the light fixed while the simulation runs |
| F8 | Fold or restore the tool panels |
| F3 | Hide or restore all field instruments |
| F7 | Toggle automatic night vision |

The playback shortcuts still work with the tools hidden. The top row shows elapsed simulation time. After a shot it shows the shot count and frames since the latest impact. Each step is 1/30 of a game second. The optional FPS readout measures the display rate. Audio, camera drift and shutter blur stop during a hold. You can still pan, follow, turn, zoom, place objects and apply another hit. When the pause menu opens on a held frame, **Resume** returns to that frame. Press **K** to play.

## Test scope

[FICTIONAL] The damage presets in [sandbox.gd](../code/sim/sandbox.gd) apply game health changes or terrain edits. The test uses the same damage, animation, collapse and terrain systems as the match. It bypasses ordinary orders, costs and firing delays. The picker uses simplified shapes, especially for distant units, trees and aircraft. Zoom in to separate nearby objects. Reset discards all changes to the field. Starting a normal game restores normal rules and speeds.

The still above comes from the Windows player at 3840 × 2160. It shows the held frame in the game. For the repeatable check run `python -B tests/check.py --only sandbox frames-720 frames-2160 --replay player` after building. A hidden GPU run on a second monitor uses `python -B pipeline/inspect_player.py frames-2160 --name playback-review` with a new output name. It writes `clock`, `held-mark`, `held-hit`, `grains` and `clean` views and a log under `captures`.
