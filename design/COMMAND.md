# Command deck

[Open the local walkthrough](atlas/command.html) · [Controls illustrated](atlas/command.html#pair) · [Tactical map](atlas/command.html#map) · [Sources](../reference/command/SOURCES.txt)

**[FICTIONAL]** The cards, status, values, units of distance and timing belong to this game. Edit them through [the balance tools](BALANCE.md). The display reads the current roster through `Book.unit`, including sparse overrides. The Windows capture sequence uses the stock roster.

The first 22 views show match controls. The [next 15](atlas/command.html#01-deployment) show deployment, comparison, Sandbox, income plots and compact layouts. [Deployment and field reports](DEPLOYMENT.md) covers the new controls and how to reproduce those captures.

## First minute

Click the barracks portrait at the bottom. Hover over a new section to see its model, role, cost, health, sight, reach and production time. Select a card to add it to the queue. Right-click the field or map to set a rally point. Five slots show the order. A full bar with **Blocked** means the formation needs space at the exit.

Select the section outside. Shift-click the tank to include it. **Ctrl + 2** stores that pair. Press **2** to recall it, twice to follow. Click the compass to return to north or **H** to bring the whole base back into the picture.

![The command house, opening force and roster](atlas/command/labels.webp)

| Control | Result |
|---|---|
| **V** or the eye above the map | Toggles clickable field labels. Marks with no clear space give way to the existing selection brackets or dots. |
| Portrait | Select. Double-click to center the camera. Shift adds or removes formations. Ctrl selects every matching design you own. |
| **Forces** or **Sites** | Filter the roster. Press the active filter to show everything. Wheel over the portraits or use the arrows to turn a page. |
| **Under fire** | Select and locate the most recently damaged unit or site. The map also pulses at the hit. |
| **I** or the wallet | Inspect area, share, earnings and disconnected ground. The connected land amount drives income. |
| **Tab** or the map heading | Expand the chart. Orders, selection, smoke readiness and sector status stay available. |
| **A** or **F**, then left-click | Advance or fire at a point on the field or chart. Right-click cancels the aimed order. |
| Right-click a map point | Move, or set a rally when a producer is selected. A map point never selects a hidden target. |
| **Z** or **Shift + Z** | Deploy [smoke](SMOKE.md) or deploy and fall back. The ready count updates for mixed groups. |
| **T**, **B**, **R** | Choose trench, bunker or rotate the footprint. Shift repeats placement. Esc cancels. |
| **G** and **U** | Garrison or leave. Fortify a held position. An occupied site has a shortcut to its section. |
| **L** | Survey, relay, dispatch and lane repair. Locate either end of the route. |
| **F1** and **F3** | Read the Command chapter or hide the interface for a clean camera. |

## Reading a match

The compass counters show command houses still in play. The health plate shows the selected total. A group retains a lead unit for individual orders. Crew count, current task, command link, shelter, facing values and recent damage change with the selection. A large selection counts foot personnel separately from armed formations. The roster badge shows the lowest assigned group number if a unit belongs to several groups.

White discs show smoke that your side has observed. Allied marks have a hollow center. Dots are formations and squares are sites. A red triangle needs a visible rival. Amber circles report contact. Sector names stay in place whether occupied or empty. Hover a sector in the directory to light it on the chart. Click its entry to return to that part of the field.

![North-up chart and a named sector](atlas/command/sectors.webp)

The income report and enlarged map share space. Opening one folds the other. The paper relief comes from the original contours, road network, planting survey and neutral roofs. Hidden edits never repaint this layer. Only the public port, held sectors and observed sectors refresh the directory. An old owner is labeled **Last seen** until the next observation. The smoothed territorial contour is a display of the connected cell mask. It does not change which hectares are paid.

## Implementation

- `code/desk/station.gd` fits the map, wallet, compass, weather and time to the display. `panel.gd` arranges contextual orders. `ink.gd` measures type at output resolution and draws inset panels with fixed-width corners.
- `manifest.gd` collects the local roster in creation order. `roster.gd` draws it. `callouts.gd` places labels around currently projected visible subjects and passes the same rectangles to selection. `keypad.gd` consumes the casing, pairs press with release and keeps hover local to the input event.
- `chart.gd` retains dated sector observations. `topography.gdshader` reads the unmodified field textures and two local masks. The second channel holds the disconnected cells for the income report. Aimed actions pass only positions to `controls.gd`.
- `assets/desk/subjects.bin` is a padded 3200 × 2560 RGBA PNG. Slots 0–63 use faction × 16 plus **design**. Slots 64–72 are buildings, 73–79 are orbital stages. The frame atlas has 12 nine-slice parts. Four original relief badges are on their own sheet. The unit viewer and balance editor retain the earlier portrait sheet.
- Save custom numbers in `player/balance.json`. A rebuild leaves existing overrides and preferences in place. Keep the exact developer marker in simulation source and configuration metadata, outside player-facing text.

## Reproduce

The checked-in assets are ready for a normal build. For an art rebuild use the project root, Python with Pillow, NumPy and SciPy, and Blender 4.5. Run one engine process at a time. Keep temporary output under `.work`. To regenerate the command sheet after new meshes, run these PowerShell commands after importing the project.

```powershell
& .\runtime\Godot_v4.8-stable_win64_console.exe --headless --accessibility-driver dummy --path . --script res://pipeline/cards/extract.gd -- --command
python -B pipeline/cards/prepare.py --command
& .\.work\tools\Blender\blender.exe --background --factory-startup --disable-autoexec --threads 8 --python-exit-code 1 --python pipeline/cards/studio.py -- --command
python -B pipeline/cards/operations.py
python -B pipeline/cards/hardware.py
python -B pipeline/cards/insignia.py
```

The Blender executable path is local to the workstation. The seven spaceport images are part of the checked-in atlas. Review the current originals in `.work/cards/command/stills` before packing. The [reference record](../reference/command/SOURCES.txt) describes the four interface studies and font provenance.

```powershell
python -B tests/panels.py --proof
python -B tests/check.py --replay source --only desk income panels desk-camera desk-wide desk-ten operations-720 operations-1080 operations-2160
```

The layout test checks 5,056 states across four forces, eight sizes, both ordinary and extreme edits, the spaceport phases, hover offers, hit rectangles and garrisons. The replays operate the real keyboard and mouse paths. After the manual smoke checks a separate fixture adds sections and damage for the alert and paging tests.

To reproduce the 22 views, build and run `python -B pipeline/inspect_player.py desk-2160 --name release101-desk-2160` on the Windows inspection display. Repeat with `desk-ten`, `desk-hd`, `desk-wide`, `desk-woods` and `desk-city`, substituting the name in both places. Then run `python -B pipeline/cards/command_frames.py release101`. The collector requires completed packaged runs and preserves native dimensions. The inspection runner uses fresh capture folders. Use a new prefix for another review.
