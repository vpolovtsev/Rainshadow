# Five landscapes, one seed

[FICTIONAL] These are generated game spaces. The photo links below inform the artwork. They do not locate the maps in a real place.

Open the [interactive field atlas](atlas/index.html) locally. The first row of buttons changes the camera or damage stage. At **Road plan**, hold **B** or the comparison button for the previous map. The arrow keys cycle views and locations. Click a picture for the full size.

## What to look for

| Field | Road and settlement pattern | Sources for shape and surface |
| --- | --- | --- |
| Village | A winding high street, outlying farmyards and a green. The vents sit on the ridge. | [Oakridge Lynch aerial](https://www.whitakerseager.co.uk/property/the-nook/), [roof ventilators and cupolas](https://www.phmc.state.pa.us/portal/communities/agriculture/field-guide/roof-ridge-cupolas.html), [old stone](https://polyhaven.com/a/old_stone_wall_02) |
| Forest | Forking tracks end at clearings. Shallow timber racks and projecting log ends change the outline. | [Marcus Westberg’s Swedish forest](https://www.sony.co.uk/alphauniverse/stories/making-the-cut), [road footage](https://www.pexels.com/video/aerial-view-of-scenic-forest-road-in-sweden-29836976/), [log house](https://nordenarchitecture.com/projects/log-house-concept), [stacked beams](https://polyhaven.com/a/beam_wall_01) |
| City | Unequal blocks, through streets and half-block courts. Look for the water tanks, braced supports and panel rows. | [Eixample from above](https://www.gebiedsontwikkeling.nu/artikelen/wedergeboorte-van-barcelonas-grid/), [courtyard plans](https://mariuscomper.uk/jardinele-lui-cerda/en/), [red cladding](https://polyhaven.com/a/exterior_wall_cladding_02), [precast concrete](https://polyhaven.com/a/precast_concrete_wall) |
| Desert | Dusty side streets, turns around clay courtyards, roof slats and high vents. | [Al Hamra alley](https://travellect.com/en/poi/old-al-hamra-village), [Omani palm work](https://www.muscatdaily.com/2023/02/01/omani-craftsman-recreates-omani-heritage-with-palm-fronds/), [clay block](https://polyhaven.com/a/clay_block_wall) |
| Tundra | Short residential streets branch from a causeway. Roofed entries frame working doors, with stove pipes on the end walls. | [Iqaluit aerial](https://climatechangenunavut.ca/community/iqaluit), [Iqaluit housing](https://evoqarchitecture.com/en/projects/multi-family-housing-in-iqaluit), [folded metal](https://polyhaven.com/a/corrugated_iron_03), [weathered boards](https://polyhaven.com/a/raw_plank_wall) |

The source images and film are references only. The seven material sets come from [Poly Haven’s CC0 collection](https://polyhaven.com/license). The [material ledger](../reference/hamlet/SOURCES.txt) names each artist, download and SHA-256. Each pair of game arrays stores color, relief height, normal direction, surface roughness and occlusion. The 24 roof and entry variations are original geometry.

## In the player

Choose a landscape, set the map seed to **17091**, select **Clear**, **Day** and **Fixed**, then open **Sandbox**. To compare shell and interior, choose **Heavy**, click a wall once and let the dust settle. Click the surviving section to test its collapse. **P** lets you reset the field.

| Village | Forest | City |
| --- | --- | --- |
| [![Village](atlas/house-Village.webp)](atlas/house-Village.webp) | [![Forest](atlas/house-Forest.webp)](atlas/house-Forest.webp) | [![City](atlas/house-City.webp)](atlas/house-City.webp) |
| **Desert** | **Tundra** | **Opened shell** |
| [![Desert](atlas/house-Desert.webp)](atlas/house-Desert.webp) | [![Tundra](atlas/house-Tundra.webp)](atlas/house-Tundra.webp) | [![Opened shell](atlas/cut-City.webp)](atlas/cut-City.webp) |

## How to reproduce

The earlier plans were captured from the source version of release 52. The newer images come from the release 53 Windows player on an RTX 5090 at native 1920 × 1080, High, 2× MSAA with no temporal upscaling. The showcase camera moves to a representative building. The impact and aftermath retain the same lens position. Pictures use WebP compression with no retouching. Capture and verification run at a fixed simulation rate and do not measure speed.

1. Run `python -B tests/check.py --only networks districts --replay source`. The network check samples five seeds, all player counts and both match formats. The replay aims through the live camera, checks the visible plot and requires that exact shell to open.
2. On a secondary display, run `python -B pipeline/inspect_player.py districts --name release53-districts` with a fresh output name if needed. The inspection tool refuses to launch on the primary display.
3. To republish the selected views, run `python -B pipeline/hamlet/atlas.py --before captures/districts-before53 --after captures/release53-districts`. Pass `--ffmpeg` if needed. Only the review maintainer needs the original captures.

### Rebuilding the art

The game reads the packed assets directly. To change the art, run `python -B pipeline/hamlet/regions.py --fetch` with NumPy and Pillow. This checks the Poly Haven downloads and updates the material ledger. The raw archive stays in `.work/regional/raw`. Next run `python -B pipeline/hamlet/attachments.py` to generate the roof and entry parts. Finally run the portable Godot console with `--headless --path . --script res://pipeline/hamlet/pack.gd -- regions fittings`. Use a staging copy if you need to retain the old assets for comparison.

### Limits

The layouts share a central objective and the same starting base footprints. Several houses share basic shells, window assemblies and roof parts. The new secondary pieces follow the front and rear wall cuts. Damage is staged, and the visibility picker approximates some complicated silhouettes. The old full-map screenshots are included only as the comparison baseline.
