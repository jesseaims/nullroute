# Custom app icon source

Put an image named `icon_source.png` or `icon_source.jpg` here to use it as the app icon.
`tools/gen_icons.gd` (run by the iOS workflow) center-crops it to a square, flattens any
transparency onto the theme background and scales it to an opaque 1024x1024
`assets/icons/icon.png`. Without a source image, a procedural placeholder is drawn.

`icon_source.*` is git-ignored and must never be committed (the repository is public and the
CI builds use the procedural icon). Files in this folder are excluded from the exported app.
