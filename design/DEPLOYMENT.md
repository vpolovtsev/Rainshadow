# Deployment and field reports

**[FICTIONAL]** This is a guide to the game. All values, motion and effects use the editable game rules. See [BALANCE.md](BALANCE.md) to change them. [Open the walkthrough](atlas/command.html#01-deployment) · [Compare rosters](atlas/command.html#compare) · [Sandbox](atlas/command.html#palette) · [Field report](atlas/command.html#report).

## Before the match

The new landscape buttons show the game's own Village, Forest, City, Desert and Tundra survey views. They illustrate the neighborhood style. The map seed still chooses the actual district. **Shuffle** changes the map and **Roll** changes starting positions. The moving background uses the current setup. It frames the home force in the space beside the controls. The five members of each starting section spread out in two staggered rows and close ranks smoothly over their first few steps. This pose has no effect on how orders resolve.

Press **C** or use either Compare button to open a roster alongside deployment. The 16 portraits across the top are the formation classes for the selected force. Select a class or browse with the wheel over the table, the arrow buttons, **Page Up** and **Page Down**. The four large portraits show all available designs in the selected class. Choosing any of the four force badges below the table also changes deployment. Browsing classes alone leaves your setup intact. **C**, **Esc** or **Close** returns to the field preview.

- The bars compare amounts within one row. A long yellow bar means a larger cost or a longer training time. The amber column identifies your chosen force.
- Hover a row for its meaning. Delay is in game ticks, training is in match seconds and the remaining scores are game ratings. Different classes can apply different modifiers.
- All 13 rows come from the same `Book.unit` records used in play, including the local override. To edit them, use **Edit Balance.cmd** and restart the game. The deployment roster is read-only apart from choosing a force.

## Test range

Press **F8** at deployment to open the Sandbox. Hover over a unit or structure for a large portrait with the current force, model name and role. Choose a portrait, press **R** to rotate the preview and click the ground to place it. **Watch build** stages the construction. **V** returns to selection. The adjacent tabs show scenery, street objects, yards and regional cover.

Select a tank or foot section and try **Smoke** or **Fall back**. The card shows readiness, active screening and the remaining cooldown. Hover previews hide both commands. Placing, firing and folding the palette clear them as well. All placed forces belong to the tester. **K** holds the game clock, including recharge. **F9** sets the light without advancing the match. [Smoke behavior](SMOKE.md)

## Review a match

Press **P** or [finish a skirmish](atlas/command.html#result) to see your receipts alongside your surviving formations and sites. **Received** is the sum of actual territory deposits. **Balance** includes starting credits, purchases and refunds too. The two plots share a time axis and have independent scales. Hover to inspect the land and rate at one recorded time. Only your own entities are counted. Strength is total remaining health divided by total capacity within each group. The portrait represents its most numerous class.

[FICTIONAL] The complete match history is bounded to 480 retained samples. It begins at one sample per second and doubles the interval when full, always retaining the opening sample. The panel also reads the live endpoint. Peak and total counters use every payment tick. The last-minute ledger under **I** keeps its own moving window. Viewing a report cannot issue a payment or advance the simulation.

## Rebuilding and checking

- Run `python -B pipeline/cards/campaign.py` to pack the five game surveys into `assets/desk/fields.bin`. The original images are under `design/atlas/quarter-*.webp`. The badges, frames, heading type and isolated portraits come from the [command art pipeline](COMMAND.md).
- After import, run `python -B tests/check.py --only station income catalogue editor station-720 station-wide station-2160 --replay source`. Use `--replay player` to test the exported game. Never run two engine processes at once.
- For new native captures run `python -B pipeline/inspect_player.py station-2160 --name release102-station-2160` on the secondary display. Repeat for `station-hd`, `station-wide` and `final-match`. Use the same new prefix on all four if those folders already exist. Then run `python -B pipeline/cards/command_frames.py release102 --deployment` with that prefix. This updates only the deployment, Sandbox, result and framing chapters.
