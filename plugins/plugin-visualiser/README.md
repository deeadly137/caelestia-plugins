# GPU Visualiser

An audio visualiser on the desktop, drawn on the GPU, in five styles:

- **aurora**: flowing curtains of light
- **bars**: rounded bars with falling peak caps
- **wave**: layered filled waves with a crest line
- **dots**: dot columns with trails
- **glow**: a soft glow along the screen edge

Bars rise and fall with adjustable attack and decay, peaks hold briefly and then drop, sudden onsets
spark, and bass kicks and detected beats push the whole visualiser. When the music stops it keeps a
gentle ambient motion, fades out, or stops, as you choose. It grows from any screen edge or the
middle, split around a centre gap, full width or mirrored, and takes its colours from the current
scheme.

By default it only shows on workspaces without tiled windows, and never over a fullscreen window.
The shell's own background visualiser (Nexus → Background) is separate: turn it off when using this
one, or you get both.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer.
- The shell's audio visualiser data (cava), as for the built-in visualiser. The number of bars
  follows the shell's `services.visualiserBars` setting (up to 64).

## Settings

Style, position, layout, mirroring, height, opacity, centre gap, rounding, spacing, colour mode,
glow, sensitivity, attack, decay, beat reactivity, idle behaviour and timeout, hiding behind
windows, and per-style options (peak caps, aurora layers/speed/shimmer, wave layers/fill/crest, dot
size/trails, glow spread/all edges).

## Credit

The shaders and the motion are from [vacuited's shell](https://github.com/vacuited/shell)
(GPL-3.0), where the visualiser is a C++ item. Here the motion runs in QML and the bar data reaches
the shaders as uniforms; `shaders/*.frag` are their shaders with only the data lookup changed.
`build-shaders.sh` rebuilds the `.qsb` files with Qt's `qsb`.

## License

GPL-3.0-only. See `LICENSE`.
