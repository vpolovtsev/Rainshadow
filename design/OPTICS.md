# Choosing the camera

Use **F5 → Camera lens** to set the default for play and studies. Press **O** in a match, Sandbox or the F4 viewer to cycle it. The lens button beside Deployment does the same thing in F4. Hold a pose with **Space** in F4 or **K** in Sandbox. Changing lenses keeps the pose and the camera in place.

[Compare the six scenes at 4K](atlas/optics.html). Use the two selectors to put any pair side by side. **Z** opens a detail view. Drag in the small image to look around, then move the divider over a window, a flower or a hand. **B** holds the left image. On a high-density desktop the detail view uses one CSS pixel per source pixel.

| Lens | When to use it | What changes |
| --- | --- | --- |
| Clear | Inspect damage or a clothing seam | All distances in focus, camera motion blur off |
| Field | Follow a moving subject | Short exposure, moderately soft background at close range, deeper focus down a street |
| Cinema | Isolate a person or workpiece | Wider aperture and longer exposure |

**Field** is the default for new and existing installs without a lens entry. **Still** turns off drift and shutter blur independently of focus. **Fast** uses Clear and keeps the saved choice for High or Cinematic. Freezing playback drops the velocity blur. Select Clear as well to examine distant details. Grain remains confined to active night vision.

## What reaches the screen

[FICTIONAL] All camera values are artistic. They affect the picture only. They have no connection to unit ratings or map visibility.

- [Lens settings](../code/optics.gd) hold the film height, f-number, radius ceiling, shutter fraction and travel limit for each look. A thin-lens estimate uses the final vertical field of view, image height and distance to the aim point after the camera clears terrain. [Cambridge in Colour on depth of field](https://www.cambridgeincolour.com/tutorials/depth-of-field.htm) describes how aperture and distance affect focus. [Exposure](https://www.cambridgeincolour.com/tutorials/camera-exposure.htm) illustrates the relationship between motion and shutter time.
- [The camera](../code/camera.gd) applies the radius in pixels. The far side uses the inverse-distance mode of [Godot 4.8 CameraAttributesPractical](https://docs.godotengine.org/en/4.8/classes/class_cameraattributespractical.html). The near side ramps across a limited interval. Hands and nearby leaves can otherwise obscure their surroundings. The conversion of 64 pixels per unit and the two transition modes are in the [renderer](https://github.com/godotengine/godot/blob/4.8/servers/rendering/renderer_rd/effects/bokeh_dof.cpp) and [shader](https://github.com/godotengine/godot/blob/4.8/servers/rendering/renderer_rd/shaders/effects/bokeh_dof.glsl). The effect fades out at steep angles and long range. Cab views keep the glass and controls in focus.
- [Shutter shader](../code/exposure.gd) integrates along the current frame’s screen movement in close follow and moving studies. Field uses 20% of the displacement capped at 0.34% of screen height. Cinema uses 46% capped at 0.9%. Depth and motion checks reduce color transfer at a silhouette. A second pass skips pixels changed by transparent materials. A hard cut skips exposure for one frame. A thin moving edge may still show aliasing. At high frame rates the same movement produces shorter streaks.

At the workbench in the 4K replay the measured focus distance is 2.97 m. The requested radius at infinity is 4.91 px in Field and 15.35 px in Cinema. On the avenue the camera focuses at 10.6 m. Field requests 1.36 px at infinity there. The effect on nearer objects is smaller. The 64 m command check switches off both blur passes.

## Repeat the comparison

[FICTIONAL] The native shots use the Windows player at High, seed 17091, with a fixed 30 Hz animation clock. The cameras use the normal world and F4 controls. The workbench replays the same site times. Scenery time continues between takes. The Sandbox holds map time during the avenue and grass shots. Earlier uses release 63 on the avenue and verge and release 64 for the two work studies. The three named settings use release 65. The review uses WebP encodes. The measurement uses original PNGs on the artist machine.

On a machine with a spare display, run `python -B pipeline/inspect_player.py lenses --name release65-lenses` and repeat with `lenses-2160` and `release65-lenses-2160` as the name. Pick new names to preserve historical frames. The test checks alignment, held playback, Fast, Clear, Still, both parts of the shutter pass and the overhead view. The headless checks are `lens`, `lenses` and `lighting`. Headless runs verify logic only.

[Edge comparison script](../pipeline/lens_study.py) measures the mean absolute RGB difference from Clear at edges inside fixed rectangles. The mask comes from Clear and stays the same across each row. Values are 8-bit channel levels. Lower values mean a closer match to that sharp frame. These figures include lighting, foliage and sampling changes between takes. They do not rate realism, animation quality or frame time.

| Frame and area, 3840 × 2160 | Edge pixels | Earlier | Field | Cinema |
| --- | ---: | ---: | ---: | ---: |
| Lift, head of tool | 9,689 | 13.42 | 5.11 | 11.15 |
| Lift, fingers | 6,036 | 10.19 | 2.90 | 6.90 |
| Contact, head of tool | 16,953 | 7.94 | 4.99 | 9.55 |
| Contact, fingers | 9,520 | 10.71 | 5.80 | 10.01 |
| Avenue, building | 93,488 | 9.55 | 7.30 | 9.48 |

The raised tool stays easier to read through its swing. The upper sleeve in the release 65 Clear frames shows a stretched patch. [Compare the revised cut and surface mapping](atlas/workwear.html) against those frames.
