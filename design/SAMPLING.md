# Anti-aliasing in motion

**[FICTIONAL]** These are camera and display choices. They have no effect on simulation time, visibility or orders.

## In the game

Open **F5 → Anti-aliasing**. Switch while looking across a roof, a treeline or a shiny vehicle in movement. The label above the graphics choices shows the active method. **High** and **Cinematic** remember the same preference. **Fast** uses FXAA and suspends the three buttons. Restore defaults returns to High and TAA. A saved display file from an earlier build inherits TAA without losing its other choices.

| Method | What to watch for |
| --- | --- |
| TAA | The default. Much steadier thin lines and distant texture in these pans. Can soften moving faces and leave short trails behind fast or transparent objects. |
| FSR 2 | A sharper temporal image, with more variation on fine textures. Costs extra GPU time and memory. |
| MSAA | Samples geometry edges twice on High and four times on Cinematic. Each frame stands alone. This preserves surface detail while leaving highlights and subpixel textures prone to shimmer. |
| FXAA | The lightweight full-frame filter for Fast. |

The render scale stays at 1.0. In [Godot's viewport](https://docs.godotengine.org/en/stable/classes/class_viewport.html#enum-viewport-scaling3dmode), FSR 2 at 1.0 is a native temporal resolve. Both temporal modes combine samples across frames. [Godot’s anti-aliasing guide](https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html) describes the tradeoffs. No mode inserts synthetic frames.

[Sampling](../code/sampling.gd) releases one temporal mode before it enables the other. A partial mip bias adjustment reduces the engine's extra texture sharpening under TAA on distant surfaces. A small contrast correction in [the colour pass](../art/emulsion.gdshader) uses a cross and four surrounding samples. A local range limit protects silhouettes. This pass runs before the controls and only TAA needs the correction. The night vision amplifier alone adds grain.

## Release 78 measurements

[Open the native crop comparison](atlas/sampling.html) from the checkout. The lossless strips show the original pixels during each sweep. Each panel uses the same frame number. The metrics below use the whole 1440 × 810 readback.

| Output and view | Method | Still MAE | Pan MAE | Flicker | Moving slope |
| --- | --- | ---: | ---: | ---: | ---: |
| 4K lodge | 2× MSAA | 0.000 | 1.955 | 4.837 | 3.482 |
| | TAA | 0.295 | 0.667 | 1.371 | 3.141 |
| | FSR 2 | 0.399 | 0.934 | 1.786 | 3.480 |
| 4K field | 2× MSAA | 0.000 | 1.750 | 3.982 | 5.104 |
| | TAA | 0.328 | 0.828 | 1.683 | 4.569 |
| | FSR 2 | 0.593 | 1.137 | 2.285 | 5.173 |
| 1080p lodge | 2× MSAA | 0.001 | 3.555 | 7.595 | 5.337 |
| | TAA | 0.389 | 1.633 | 4.283 | 4.186 |
| | FSR 2 | 1.769 | 2.215 | 4.618 | 5.175 |
| 1080p field | 2× MSAA | 0.000 | 3.407 | 6.524 | 5.982 |
| | TAA | 0.410 | 1.161 | 2.363 | 5.099 |
| | FSR 2 | 0.913 | 1.667 | 3.057 | 5.816 |

TAA reduced measured 4K flicker by 72% at the lodge and 58% across the field. The moving slope measurements fell by 10% and 10% respectively. At 1080p, especially around the lodge, the softness was greater. With a stationary camera in this held field, MSAA produced the most repeatable pixels. The two temporal modes still sample different subpixel locations at rest.

The source comparison without contrast recovery measured 1.163 and 1.430 for 4K flicker, and 2.951 and 4.192 for moving slope. A tighter single-pixel filter recovered less contrast with more flicker in the field. The final broad filter trades some temporal stability for more visible detail. Use MSAA for pixel-level comparisons of isolated art layers.

### Uncapped gameplay on the RTX 5090

Times below are median / 95th percentile frame intervals in ms. All six packaged runs used 3840 × 2160, ray queries throughout each 96-frame interval, the Field lens and one fresh process per row. The camera follows live actors after the command shot. High uses Balanced indirect light and Screen reflections. Cinematic here uses Full indirect light and Hybrid reflections. The menu allows other combinations. All three methods render at native resolution.

| Profile | Method | Command | On foot | Column |
| --- | --- | ---: | ---: | ---: |
| High | 2× MSAA | 6.52 / 7.26 | 12.59 / 13.40 | 12.28 / 13.44 |
| High | TAA | 5.85 / 6.56 | 10.84 / 12.62 | 11.15 / 11.55 |
| High | FSR 2 | 6.53 / 7.38 | 12.53 / 13.34 | 12.02 / 13.71 |
| Cinematic | 4× MSAA | 8.85 / 9.94 | 16.10 / 17.44 | 15.03 / 15.87 |
| Cinematic | TAA | 8.02 / 8.81 | 14.19 / 15.32 | 12.96 / 13.83 |
| Cinematic | FSR 2 | 8.27 / 8.87 | 14.70 / 15.99 | 13.99 / 15.28 |

The Cinematic commands are `native-cinema-edges`, `native-cinema` and `native-cinema-fidelity`. These are short opening scenes with four visible game nodes. Longer battles, crowds, camera cuts, the Cinema lens and destruction spikes need separate testing. The captures are under `captures/timed78-*` and `captures/release78-sampling-*` in the local development workspace.

## Repeating the camera test

From a Windows checkout with a built player and a secondary display, use a new name for every capture. The desktop stays in place. These examples run serially.

```powershell
python -B tests/check.py --only sampling lighting shaders --replay player
python -B pipeline/inspect_player.py sampling-2160 --name pan-2160 --reserve-mb 4608
python -B pipeline/sampling.py captures/pan-2160
python -B pipeline/inspect_player.py sampling-1080 --name pan-1080 --reserve-mb 4608
python -B pipeline/sampling.py captures/pan-1080
```

[The replay](../code/inspection/sampling.gd) checks the option buttons, the active renderer parameters and the field clock. It holds the Sandbox still with a Clear lens. It records a centred 1440 × 810 section of the native image, without resizing, for 10 still frames and 30 moving frames. The camera turns around a fixed eye by about 0.74 image pixels per frame at the centre. This lets the analysis separate visible changes from the pan itself. The two views use a lodge and a wider angle over the road and trees.

[The measurement](../pipeline/sampling.py) needs NumPy and OpenCV. The program reads raw RGB and reconstructs each rotation from the recorded camera basis. All modes have to cover the same angles. It aligns each image to frame zero with cubic interpolation, drops the border and computes luma on the 0–255 display scale. Still and moving MAE are mean absolute changes between adjacent frames. Flicker is the mean over moving frames of the RMS difference between the middle frame and the average of its two neighbours. Lower is steadier. The slope column is the mean absolute horizontal Sobel response before alignment. It helps distinguish a real reduction in shimmer from simply losing detail. The measurements include jitter, interpolation and lighting changes. They do not measure ghosting behind moving objects.

For performance use the separate uncapped `native-edges`, `native-rt` and `native-fidelity` replays. Writing images every frame would distort that comparison. Earlier performance studies are tied to their original releases and settings.
