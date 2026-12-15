# Rendering decision · Rainshadow

**Keep the game in Godot 4.8 with Forward+ and Vulkan for the current production pass.** The Windows build can already query hardware geometry for indirect light, contact shadows and reflections while buildings and ground change. Clothing, motion, repeated shapes and the way an object meets its surroundings still give the game away in close views. Changing engines would leave that art work to do.

Open the [reflection comparison](atlas/lighting.html) from a local checkout. Move the divider or press **B** for Screen. The scene buttons select the vehicle at two moments, an empty street, a building before and after an impact, and a controlled test. The [landscape atlas](atlas/index.html) covers variation across the five fields.

[![Wet street, approaching vehicle](atlas/light/arrival-hybrid.webp)](atlas/light/arrival-hybrid.webp)

## In the player

**F5 → Reflections** controls the effect. **Screen** is the default on High. **Hybrid** combines screen-space reflections and a local hardware ray query. The change is easiest to see in rain near a building or a vehicle. **Off** removes both local techniques. Sky lighting remains. Old saved On and Off values map to Screen and Off. A device without ray queries falls back to Screen for a saved Hybrid choice. Fast bypasses the optional passes without erasing the preferences.

**Indirect light** and **Sun shadows** switch independently of reflections. Balanced uses one diffuse direction per covered pixel. Full uses three. A depth and normal filter integrates this incoming light. Standard sun shadows still cover distant terrain. The separate fog control changes scattering in the atmosphere.

| Profile | Geometry edge treatment | Lighting |
| --- | --- | --- |
| Fast | FXAA | Raster with the optional effects bypassed |
| High | 2× MSAA | Independent controls, Balanced indirect by default |
| Cinematic | 4× MSAA | The same controls, finer terrain and surface detail |

The game requests native scale with temporal antialiasing, frame generation and reconstruction off. The camera adds grain only through active night vision. Screen capture compression can still obscure fine motion. Compare with native play.

## How the renderer works

[FICTIONAL] The light transport, surface response, material proxies and view ranges are authored visual approximations.

- [Device support](https://docs.godotengine.org/en/4.8/classes/class_renderingdevice.html) is checked at startup. The [compositor](https://docs.godotengine.org/en/4.8/tutorials/rendering/compositor.html) runs the project’s own compute passes before and after transparent drawing. [Lighting](../code/rays/lighting.gd) takes the live render buffer size. [Transport](../code/rays/transport.gd) reconstructs positions from depth and the current lens. Ordinary CPU-only tests cannot validate these passes.
- [Scene collection](../code/rays/scene.gd) follows moving meshes, opening doors, construction, falling panels and local elevation edits. [Structure](../code/rays/structure.gd) reuses bottom-level geometry across repeated instances. A painted solid appends vertex colors, texture coordinates and material tags after the position data. A negative alpha in the ray material table encodes that solid’s vertex count. The ordinary top-level visibility mask stays intact.
- For visible reflections, the forward renderer already has detailed on-screen color. Hybrid checks secondary hit position and depth. At the screen edge or behind intervening geometry it evaluates local shading with a sun visibility test. It uses the original triangles, [shared regional finish](../code/hamlet/district_palette.gdshaderinc), filtered material arrays and authored paint on supported buildings. [Godot’s texture bridge](https://docs.godotengine.org/en/4.8/classes/class_renderingserver.html) exposes the existing sRGB arrays. The pass reads only its own resolved color pixel and needs no extra full-resolution history.
- This is a hybrid raster renderer. It does not provide complete path tracing. The gloss ray fades with camera and hit distance, excludes rough materials and replaces a bounded estimate of reflected sky. Some small or distant objects, fully transparent layers and foliage are missing from the query scene. Figures use simplified moving shapes. Seats, lit rooms and second reflections have approximations. Expect differences at thin geometry, occlusion boundaries and under transparent smoke. Built-in screen reflections remain part of Hybrid.

## What was checked

The Windows release 54 inspection used a GeForce RTX 5090 at 1920 × 1080, seed 17091, High, rain and fixed daylight. Five scenes were paused for a Screen → Hybrid → Screen comparison. The two Screen captures match across every RGB pixel in each scene. The native test also examined a grid of 32,400 pixels per image. It counted a change when any channel moved more than 0.025 on a scale of zero to one.

| Scene | Samples changed by Hybrid | Control drift |
| --- | ---: | ---: |
| Empty wet street | 881 | 0 |
| Vehicle approaching | 261 | 0 |
| Vehicle passing | 193 | 0 |
| Frontage | 284 | 0 |
| Breach | 229 | 0 |

The controlled sample places a colored test card completely outside the field of view and checks its image on a glossy tile. Removing the card restored the center sample to the sky color. The test card belongs only to the inspection. The [paired frames](atlas/lighting.html) preserve the original RGB pixels. Only the explicitly marked **Changes ×4** view amplifies differences. These fixed-step captures prove a visible change. Frame timing uses a separate uncapped run.

## Frame times

### Shared GPU, native 3840 × 2160

Each cell shows **average FPS / p95 frame interval in milliseconds**. These are four consecutive runs on one RTX 5090 with a background workload. Just before the launches, GPU utilization varied from 56% to 71%. The older packages use their original scenery. All runs use High with real-time updates and 96 measured intervals per view. The close views follow moving subjects. The simple mean FPS and p95 need not describe the same experience.

| Windows package | Command | On foot | Vehicle |
| --- | ---: | ---: | ---: |
| 52, Screen | 71.2 / 20.71 | 46.3 / 23.79 | 33.4 / 37.55 |
| 53, Screen | 80.1 / 16.15 | 37.7 / 34.64 | 41.8 / 30.74 |
| 54, Screen | 77.5 / 16.71 | 41.4 / 28.41 | 42.1 / 29.97 |
| 54, Hybrid | 72.9 / 21.80 | 36.1 / 30.16 | 40.3 / 28.74 |

A separate release 53 stress run with 64 formations visible recorded 50.4 FPS over 600 frames with a p95 of 27.01 ms. The earlier builds also missed the 16.67 ms target under load. These short, shared runs cannot isolate the cost of Hybrid. Compare the same package and camera again on an idle GPU before changing defaults.

Local records are under `.work/release-53/captures/shared54-old52`, `.work/release-54/captures/shared54-old53`, `captures/shared54-native-rt`, `captures/shared54-native-hybrid` and `captures/release53-crowd`. The pre-launch sampling log is `.work/release-54/load-shared54.txt`.

## Why this engine

Unreal Engine 5 is a serious alternative if the production team needs [Lumen’s integrated illumination and reflections](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-technical-details-in-unreal-engine) or [Nanite’s virtualized geometry](https://dev.epicgames.com/documentation/en-us/unreal-engine/nanite-virtualized-geometry-in-unreal-engine) for large scanned asset libraries. The [Lumen performance guide](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-performance-guide-for-unreal-engine) describes console lighting budgets of 4 and 8 ms at 1080p internally with temporal upsampling for 4K output. Rainshadow’s current comparison target is native 3840 × 2160. Those budgets cannot predict performance here.

The Godot version already has working terrain edits, moving construction, broken shells, animation, a playable match and reproducible native captures. Keep the specialized rendering work in the current engine. Owning a complete replacement engine would also mean maintaining the editor, asset import, driver support and profiling infrastructure. No Unreal build of this game was timed. Reconsider a port if a matched scene shows a clear benefit. Use the same populated city, changing terrain, wet street, camera path, image size and motion. Compare p95 frame time, memory, close-up artifacts and the time needed to revise an asset.

## Reproduce

Run `python -B tests/check.py --only coatings lighting wet-drive --replay player` after building. These headless checks exercise data, fallback controls and the scene script. For native work use a secondary display and a fresh capture name. The inspection host refuses the primary display. Run one benchmark at a time.

```powershell
python -B pipeline/inspect_player.py gloss --name verify-gloss
python -B pipeline/inspect_player.py light-720 --name verify-light
python -B pipeline/inspect_player.py native-rt --name verify-high
python -B pipeline/inspect_player.py native-hybrid --name verify-hybrid
python -B pipeline/inspect_player.py native-city-hybrid --name verify-city
python -B pipeline/inspect_player.py native-cinema --name verify-cinema
python -B pipeline/inspect_player.py crowd --name verify-crowd
```

Use `python -B pipeline/lighting_review.py captures/verify-gloss` with Pillow and FFmpeg to regenerate the lighting atlas. The publisher requires a verified packaged replay and rejects control drift or a lossy conversion. Original captures and console output remain in the local capture directory. Run `node tests/atlas.cjs` with Playwright Core and Edge to exercise both offline viewers.
