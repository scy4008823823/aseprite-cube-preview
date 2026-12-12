# Cube Preview

[简体中文](README.zh-CN.md)

Cube Preview is an Aseprite extension that lets you see your block texture on a 3D cube as you draw. The preview updates automatically from the current frame’s visible layers after each stroke, undo, redo or frame change.

Choose **Repeat**, **Cross**, **Top / Side / Bottom** or **Custom** to map textures to the cube. Use **Export Slices** to save each face as a separate PNG.

The interface supports English and Simplified Chinese. [Add another language](develop.md).

[Download CubePreview.aseprite-extension](https://github.com/scy4008823823/aseprite-cube-preview/releases/latest/download/CubePreview.aseprite-extension) · [MIT License](LICENSE)

![Drawing a texture, rotating the cube and switching languages](usage.gif)

<details>
<summary>More demos · Rotation, preview styles and full video</summary>

[![Rotating a cube beside its cross layout and switching preview styles](media/cube-preview.gif)](media/cube-preview.mp4?raw=true)

[Full demo (MP4, 36 seconds)](media/cube-preview.mp4?raw=true)

</details>

## Get started

Tested on Windows with Aseprite 1.3.18.6. To download a specific version, open [Releases](https://github.com/scy4008823823/aseprite-cube-preview/releases) and expand **Assets**.

1. In **Edit → Preferences → Extensions**, click **Add Extension** and select `CubePreview.aseprite-extension`. Restart Aseprite.
2. Open a sprite and choose **View → Cube Preview**. Move the floating window beside your canvas.
3. Choose **Language** at the top. English is the default. The extension remembers your choice.
4. For a 16 × 16 block, create a 64 × 48 canvas and select **Cross**. Paint the front face starting at pixel (16, 16). The preview updates without saving.

## Map the faces

| Layout | Canvas arrangement |
| --- | --- |
| Cross | Four columns and three rows. Use the six cells shown below. |
| Repeat | Use the entire canvas on every face. |
| Top / Side / Bottom | Three equal columns, left to right. The middle texture covers all four sides. |
| Custom | Select a rectangle, choose a face and click **Bind Selection**. Use **Clear Face** to remove it. |

```text
         Top
Left     Front    Right    Back
         Bottom
```

The lower left shows face size. A red message indicates the required grid when the canvas cannot divide evenly. Hover over the readout or the lower-right guide to brighten the diagram.

In **Custom**, several faces can share one region. Rectangles stretch to fill a face. Gray faces are unbound or outside the canvas. Bindings last until you close the sprite.

## Import slices

Click **Import Slices** and pick any face PNG, such as `fire_generator_west.png`. The extension finds the other five files in the same folder using the base name and suffixes listed below. If you pick `_up` or `_down` and both sets are complete, choose which set to use.

All six images must be squares of the same size. Import creates a new unsaved transparent sprite and switches the preview to Cross. 16 × 16 faces produce a 64 × 48 canvas, and 32 × 32 faces produce 128 × 96. The default is a single merged layer. Select **One layer per face** for six layers named by direction. Source files stay unchanged.

Import remembers **Flip East/West Horizontally** separately. It defaults to on and applies only to `minecraft_style`. To restore an exported atlas, use the same flip setting for import and export.

## Export slices

Click **Export Slices** at the bottom. Use **…** to choose a folder and enter a base filename such as `machine.png`. Select a suffix scheme and click **Export Slices** again. The six files use the base name plus a suffix, for example `machine_north.png`. The extension remembers the folder and scheme.

If Aseprite asks for file access, check the destination and allow the extension to write the slices.

The preview and export dialogs remember **Flip East/West Horizontally** independently. Both default to on. Each mirrors the east and west textures horizontally, keeping the left face mapped to `_west` and the right face to `_east`. Export applies this option only to `minecraft_style`. Both read the original canvas, so the PNGs are flipped only once even when both switches are on.

| Scheme | Front | Back | Left | Right | Top | Bottom |
| --- | --- | --- | --- | --- | --- | --- |
| minecraft_style | _north | _south | _west | _east | _up | _down |
| Relative | _front | _back | _left | _right | _up | _down |

Slices contain the visible layers of the current frame at their original pixel dimensions, including transparency. The camera, preview shading and background do not affect the files. Bind all six faces before exporting a custom layout. Shared regions produce one PNG per face. Review any existing filenames before choosing **Replace**.

## Inspect the cube

- Left-drag to rotate, middle-drag to pan and scroll to zoom. Double-click or click **Reset View** to restore the camera.
- Use **Auto Rotate** to inspect every side and **Wireframe** to check seams. Disable **Shading** to see original colors.
- Turn off **Checkerboard** to use **Background**. A transparent color reveals the window surface.
- Choose **Smooth** for antialiased edges, **Classic Pixel** for crisp stepped edges or **Game Perspective** for perspective and directional shading. Switching styles preserves rotation, pan and zoom. Smooth and Game Perspective restore full detail when motion stops.

**Game Perspective** uses fixed brightness per face. Weather, nearby blocks and ambient light can change how the texture looks in-game.

## License

Copyright (c) 2026 StoneWound

The [MIT License](LICENSE) permits commercial use, modification and redistribution. Include the copyright and permission notices in all copies or substantial portions of the software.

You can use textures you create with Cube Preview in commercial projects without crediting the plugin author.
