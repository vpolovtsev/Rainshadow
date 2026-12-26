# Returning to the field

**[FICTIONAL]** The match keeps health and position. The scene keeps the clothes, movement and equipment of each person. See the [motion study](atlas/falls.html), [performance and asset credits](../reference/groundfall/SOURCES.txt) and [five field recordings](atlas/fieldwork.html).

## Two patrols

The same section lost two members and moved on. Two small observation areas then open separately, in a held test scene. These are native 3840 × 2160 frames from the Windows player. Select an image to inspect its original resolution.

| Before anyone has seen the field | After the first patrol | The next location |
| --- | --- | --- |
| [![Empty patch](atlas/discovery/unseen.webp)](atlas/discovery/unseen.webp) | [![First two](atlas/discovery/first.webp)](atlas/discovery/first.webp) | [![Other three](atlas/discovery/second.webp)](atlas/discovery/second.webp) |
| [![Kit](atlas/discovery/kit.webp)](atlas/discovery/kit.webp) | [![Same two, revisited](atlas/discovery/again.webp)](atlas/discovery/again.webp) | [![Later crater](atlas/discovery/regraded.webp)](atlas/discovery/regraded.webp) |
| Clothes and kit | Returning to the first patch | After the ground changes |

The first visit creates resting poses only where sight reaches. Revisits use the same people. There is no second report or landing noise, no new target, no territory, no income and no marker before discovery. A long camera move can reveal a large area. The display creates at most two new performers in one frame. Older entries can leave drawing range and return.

## At an entrance

| Approaching | Contact | After the door shuts |
| --- | --- | --- |
| [![Approach](atlas/discovery/door-before.webp)](atlas/discovery/door-before.webp) | [![On the steps](atlas/discovery/door-fall.webp)](atlas/discovery/door-fall.webp) | [![The section has entered](atlas/discovery/door-after.webp)](atlas/discovery/door-after.webp) |

[Inspect the porch from the other side](atlas/discovery/porch.webp). An outside member keeps their place on the steps even if the squad is already assigned to a room. This works in either direction. An entirely enclosed loss stays out of view. Open trenches use their own stations.

## Contact and limitations

The planner estimates a footprint from the last pose of the selected fall. It can reflect that motion, turn it slightly or ease it sideways during the landing. Existing people stay where they are. The last ground fit still uses the local grade, twenty bone supports and the actual equipment. For an unseen event the starting formation is reconstructed from the saved section position and uniform identities. Exact unseen strides are unavailable.

In 20 live groups and 52 discovered groups, the same 338 actors made 70 close pairs before placement and 5 afterward. The test compares distances between independent joint samples. It does not test every triangle or simulate pressure between bodies. Straps, sleeves, nearby props, and closely stacked figures can still intersect.

## Repeat

Run `python -B tests/check.py --only groundfall landing_space discovery passages discovery-camera` for the movement and observation checks. Run `python -B pipeline/inspect_player.py discovery-2160 --name field-return` against the player, then `python -B pipeline/atmos/discovery_proofs.py captures/field-return` to refresh these frames.
