# Rainshadow balance guide

**[FICTIONAL]** Every rating, result, timing and control rule described here is a game design choice. The numbers are in game units. Footage and photographs guide the artwork. They supply no performance data. The marker belongs in configuration metadata, code comments and project documentation. Keep it out of the game, tooltips, unit names and player-facing error messages.

## Edit the installed game

1. Open **Edit Balance.cmd** in the project folder. Choose a faction and a unit, or select **Sites** or **Match** for shared rules. The entry shows the current value, range and meaning of each field.
2. Each field has a **Base** button that shows the built-in number. Select it to restore that field alone. Mint text identifies values that differ from the defaults. A dot beside a row or tab shows where to look. Amber text marks invalid input.
3. Use **Next change** or **F3** to select the next differing field, across all six tabs. This includes saved overrides and pending edits. The count ignores annotations, save format and values equal to the defaults. Review stops at invalid entries so you can correct or reset them.
4. For a quick test, choose NATO → Cavalry scouts. Change **Cost** to 71. Select **Save changes** or press Ctrl+S. The editor keeps the previous file as `player/balance.json.bak` and writes `player/balance.json`. Closing twice without saving discards pending edits.
5. Run **Check Balance.cmd**. It loads the actual packaged data without opening a match. A valid file reports zero errors. The full report goes to `.work/balance.log`. From the terminal, use `& '.\Check Balance.cmd' --quiet` to skip the pause.
6. Restart **Play.cmd**. At deployment, press F4, select NATO and Scouts, and check the price. The same value is charged at the barracks. To reverse this example, choose **Reset this entry** for the scouts in the editor, save and restart.

### Compare forces side by side

Press **F2** or choose **Compare forces**. Select a class from the left-hand list. Each column shows the local unit name, portrait and all 13 values for one force. The 16 classes cover 832 unit values. The other 67 fields are shared across Sites and Match. The left column shows the allowed ranges. Hover over a number for its meaning.

You can edit several columns before saving. A **Base** button restores just its own number. An invalid value keeps you on the comparison until you fix it or use Base. **F3** follows changes across the roster and returns to single-entry view for a shared rule. Select a faction tab to see the same class for that force, or press F2 again to return to the last edited column. **Ctrl+S** saves both views together.

To start directly in this view from PowerShell, run `& '.\Edit Balance.cmd' --compare` from the project folder. With the player folder alone, run `& .\Rainshadow.exe --resolution 1280x720 -- --edit-balance --compare` from that folder.

### Saving and recovery

The editor rejects out-of-range values and stale saves if a different program changed the file. **Full roster** writes every resolved field. **Changes only** writes fields whose values differ from the built-in defaults, so other fields inherit future updates. Resetting an entry in that mode removes its numerical overrides when saved. A valid partial file automatically reopens in this mode. A field explicitly set equal to today's default is omitted when saving differences.

The editor keeps underscore-prefixed notes at any recognized level, such as `"_note": "Trial B"` inside a unit. It keeps the **[FICTIONAL]** prefix on the root `_notice` when saving. Unknown gameplay keys and malformed groups are omitted on save. If a file fails to load, examine it in a text editor or recover the backup before saving over it.

## Edit JSON directly

The installed executable reads `balance.json` next to itself once at launch. The packaged defaults come from `data/balance.json`. The source project uses that file directly. A build creates the player file only if absent and preserves existing edits. A complete older local file can therefore mask changed built-in values. For a full reset, quit, keep a copy of the local file and rename it out of the way. The game can start from the packed defaults alone. Save in the editor to create a new sidecar.

This complete example is also a valid small override.

```json
{
  "_notice": "[FICTIONAL] Rainshadow game points",
  "credits_per_hectare": 1.75,
  "NATO": {
    "scouts": { "cost": 71, "time": 6 }
  },
  "rules": { "fortification_price": 40 },
  "sites": { "barracks": { "time": 8 } }
}
```

Use UTF-8, a decimal point, quoted keys and numeric values without quotes. Keys are case-sensitive. Keep one value per key. Names beginning with an underscore are reserved for metadata. Standard JSON has no inline comments. Invalid JSON or an invalid root causes the whole override to fall back. An unknown key is ignored. An invalid field or group falls back individually. The game shows the first load warning. The checker lists the rest. A missing field quietly inherits the corresponding built-in value.

## [FICTIONAL] Unit fields

Choose **NATO**, **China**, **Russia** or **Iran**, then an entry from the roster. Each unit has 13 values. The editor exposes 910 fields across 80 entries. Human players, all computer commanders, F4 studies, production and combat share one resolved roster.

| Key | Valid values | Meaning in the game |
| --- | --- | --- |
| `cost` | 0–10000, whole | Credits deducted at queue time |
| `time` | 1–1800, whole | Simulation seconds to train one formation |
| `hp` | 1–100000, whole | Initial health of the whole formation |
| `speed` | 0.1–30 | Movement rating before the role-specific animation and movement scales |
| `sight` | 0–100 | View rating for the game’s fog of war |
| `contact` | 1–100, whole | Points added to the team’s contact indicator on each observation update |
| `reach` | 0–160 | Maximum separation for a game encounter, with zero disabling attacks |
| `damage` | 0–10000 | Strength points before game modifiers. Zero for noncombatant roles |
| `cooldown` | 1–3600, whole | Minimum interval in simulation ticks before the next action |
| `armor_front`, `armor_side`, `armor_back` | 0–10000 each | Three protection scores selected from the orientation of the game piece |
| `penetration` | 0–10000 | Opposing score in the damage rule |

ARM displays front, side and back in that order. PEN and DMG display the two strength ratings. ID shows contact progress per update. F4 also shows the movement and range ratings and CD in game ticks. The compact readouts round fractional ratings to fit. Saved values retain their precision. The result label and the health change use the same game event. A deflection can still reduce health. The illustration of a dent is a separate cosmetic effect.

The match advances at 30 ticks per simulation second. Decisions are staggered across a six-tick cycle. Cooldowns can round up to the next decision. An amber contact gains only the highest available friendly contribution once each cycle. At 100 points it becomes a confirmed contact for the team. Leaving view clears progress. `code/sim/intel.gd` and `code/sim/encounters.gd` own these rules.

| Production site | Keys, in menu order |
| --- | --- |
| Barracks | `section`, `support`, `scouts`, `engineers`, `medics` |
| Motor pool | `tank`, `artillery`, `signals`, `patrol`, `rockets`, `recovery` |
| Flight deck | `recon`, `loiter`, `fpv`, `wing`, `helicopter` |

## [FICTIONAL] Match and sites

The top-level **credits_per_hectare** accepts 0.01–100. Every team earns its connected hectares times this rate per simulation second. Surviving teammates divide the proceeds equally. Sectors remain useful for command links, observation, siting and the spaceport. They have no independent cash bonus.

After editing the rate and restarting, press **I** or click credits during a match. Check the connected area, the per-hectare rate and the number of teammates sharing the payment. The **Income** plot shows credits per second. **Land** shows hectares. The receipts figure sums payments for up to 60 seconds of simulation time. It excludes initial funds, refunds and purchases. Amber on the chart marks areas your team holds that have lost their connection. Use **Locate on chart** to see one.

| Keys in `rules` | Valid values | Meaning |
| --- | --- | --- |
| `opening_credits` | 0–100000, whole | Starting wallet per commander |
| `base_claim` | 20–200, whole | Command house starting area rating |
| `foot_claim`, `vehicle_claim`, `bunker_claim` | 10–160 each, whole | Local claim radius scores |
| `corridor_claim` | 16–100, whole | Width rating of the connection to headquarters |
| `scout_bonus`, `fortification_bonus` | 0–60 each, whole | Additional area rating |
| `fortification_price` | 0–10000, whole | One-time fee for a site |
| `fortification_time` | 1–1800, whole | Occupied seconds to complete the job. Engineers progress twice as fast by default |
| `occupied_multiplier`, `fortified_multiplier` | 0.01–1 each | Fraction of incoming game damage retained by an indoor garrison, blended by work progress |
| `rock_multiplier`, `hedge_multiplier`, `fence_multiplier` | 0.01–1 each | Fraction of incoming damage kept by a nearby foot section when the shot or blast crosses the feature |
| `foot_smoke_cooldown`, `tank_smoke_cooldown` | 2–3600 each, whole | Seconds from release order to the next ready canister or volley |
| `foot_smoke_radius`, `tank_smoke_radius` | 2–15 each | Maximum game radius per bank. Infantry throw one, tanks project three |
| `smoke_time` | 4–60, whole | Seconds of expansion, drift and clearing from ground contact |
| `fallback_distance` | 8–70, whole | Preferred retreat length on Shift+Z or computer withdrawal. A blocked path may shorten it |
| `support_gain` | 0–100 | Restoration per support update. Lost personnel stay lost |
| `support_distance` | 0–80 | Reach of nearby medical, recovery and engineer assistance in board units. Zero disables proximity support |
| `engineer_bonus`, `fortify_speed_bonus` | 0–200 each, whole | Percent speed added to construction near engineers and fortification by resident engineers, respectively |
| `kit_price`, `radio_price` | 0–10000 each, whole | One-time section upgrade prices |
| `kit_health_bonus`, `kit_strength_bonus` | 0–200 each, whole | Additional health and strength percentages from kit |
| `radio_view_bonus`, `survey_view_bonus` | 0–100 each, whole | Extra view percentage from a section radio or active team survey |
| `survey_price`, `relay_price`, `repair_price` | 0–10000 each, whole | Prices for the spaceport projects and freight lane repair |
| `fabrication_time`, `transit_time`, `launch_time` | 1–1800 each, whole | Seconds spent on each phase of an uninterrupted project |

Under **Smoke**, edit the six fields together. The defaults give infantry one bank with radius 5.4 and a 45-second reload. A tank releases three with radius 6.8 and a shared 58-second reload. Each cloud lasts 14 game seconds. The preferred retreat is 24 board units. Ordinary engine exhaust, dust and fire have no sight rule. In the project, `design/SMOKE.md` maps the visual curves and the contact rules to their source files.

Under **Garrisons**, the new defaults are 0.52 for a boulder or road block, 0.81 for hedge cover and 0.92 for a field fence. For example, a value of 0.52 leaves 52 points of a 100-point hit before the normal unit calculation. The HUD shows the complementary 48% reduction. A shooter on the same side gets a clear shot. The best eligible feature wins when several overlap. A broken span contributes nothing. Existing sidecars inherit missing keys on load.

A bonus of 50 gives 150% of the original rate. The default engineer bonus finishes an assisted construction in about two thirds of the solo time. The separate fortification bonus is 100, so engineers complete an occupied site in half the ordinary time. Sending two teams does not double the construction boost.

Under `sites`, choose `headquarters`, `barracks`, `motor_pool`, `flight_deck`, `bunker`, `trench`, `cluster`, `wire` or `trap`. They share the health and view bounds above. Buildable structures also accept cost and time. The sector bunker also has `damage`, `reach`, `cooldown` and `penetration` with the same limits as unit fields. Site sight uses the board scale directly. Unit sight is multiplied by five before weather and scenario effects.

The **Field trench** entry has its own `sites.trench.occupied_multiplier` and `sites.trench.fortified_multiplier`. Both accept 0.01–1. The defaults of 0.40 and 0.24 mean a section takes 40% of incoming damage when it moves in and 24% when the work is complete. Partial work interpolates between those values. `rules.fortification_time`, `rules.fortification_price` and `rules.fortify_speed_bonus` also apply to trenches. These ratings affect ordinary combat. Sandbox impact presets remove fixed fractions of health for repeatable testing.

## Source ownership

- `code/book.gd` holds the key order, ranges, model routing, formation counts and the loader. Keep the simulation order ID separate from its visual family. `code/balance_editor.gd` and its comparison grid in `code/menu/roster.gd` share the same ranges, key order and draft.
- `code/sim/front.gd` owns the 96 × 96 ledger, contested cells and connection to living headquarters. `code/sim/earnings.gd` records the local share and `code/desk/income.gd` presents it. `code/sim/quarters.gd` owns occupancy, reservations and fortification progress. `code/sim/production.gd` owns queue, upgrade and build timing.
- Search for the literal **[FICTIONAL]** to locate the invented rules, animation assumptions, effect models and tests. Retain the marker on new simulations. Source data changes require a rebuild. A local sidecar edit does not.
- The complete headless pass is `python -B tests/check.py --release --replay player` from the project root. For the fast data checks, use `python -B tests/check.py --only content balance editor economy`. The installed checker loads your override. The repeatable walkthroughs use a temporary copy with stock settings.
- Run `tests/balance.gd`, `tests/editor.gd` and `tests/simulation.gd` with headless Godot from the project. `python -B tests/packaged_balance.py` verifies the Windows release in a disposable copy under `.work`. It never edits the installed balance file.
