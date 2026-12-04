# Cube Preview

[简体中文](README.zh-CN.md)

Preview your texture on a cube while drawing in Aseprite. The preview follows the visible layers of the current frame after each stroke, undo, redo or frame change.

![Drawing a texture, rotating the cube and switching languages](usage.gif)

## Get started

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

## Inspect the cube

- Left-drag to rotate, middle-drag to pan and scroll to zoom. Double-click or click **Reset View** to restore the camera.
- Use **Auto Rotate** to inspect every side and **Wireframe** to check seams. Disable **Shading** to see original colors.
- Turn off **Checkerboard** to use **Background**. A transparent color reveals the window surface.
- Choose **Smooth** for antialiased edges, **Classic Pixel** for crisp stepped edges or **Game Perspective** for perspective and directional shading. Changing styles resets the view. Smooth and Game Perspective restore full detail when motion stops.
