# Nebula Widgets

Desktop widgets for Caelestia. Nebula's shaped widgets together with the widget frame, desktop
clocks and widget cards of [vacuited's shell](https://github.com/vacuited/shell):

- **Shaped widgets** from [Nebula](https://github.com/LilaccFlowerr/Nebula): analog clock,
  calendar, battery, image and note, each drawn inside a Material shape.
- **Desktop clock** card in five styles (classic, smooth with weather, stacked, pixel, cookie) on a
  glass, blur, frosted or material surface.
- **Widget cards** (2.5): at a glance, weather, weather pill, calendar, resources (CPU, memory,
  GPU, storage, battery), battery, user card, media with cover art and the current lyric line,
  to-do, notes, countdown, Focus timer, image, sticker and text. Each comes in several sizes on
  the widget grid, scales in steps, and has its own surface and options in a **quick-edit
  popover** (right-click it, or its tune handle in edit mode): size, scale, surface, glass blur,
  card-specific options, duplicate, hide.
- **Shared data**: the notes card shows the [Notes](../plugin-notes) plugin's notes while that
  plugin is enabled (and its own otherwise); the countdown card picks from the
  [Focus](../plugin-focus) plugin's countdowns or a date set in its options; the Focus timer card
  drives Focus's timer and needs that plugin. To-dos are the plugin's own.
- **Edit mode**: drag widgets to move them. They snap to the screen centre, the work area edges,
  each other's edges and centres, and an even gap, with guide lines while you drag; hold Shift to
  place freely. Drag the corner handle to resize, or use the tune handle for a widget's options.
  Outside edit mode widgets stay put and are interactive.
- **Fade behind windows**: widgets fade out while windows are tiled over the desktop.

![Nebula Widgets](banner.webp)

The plugin uses the `desktop-widget` entry point. Widgets sit above the wallpaper and below normal
windows. The menu and corner are overlay windows, and input is masked to the widgets so the rest of
the desktop stays clickable.

## Usage

- Add, enable or remove widgets in **Nexus → Wallpaper & style → Widgets**, next to *Colours*.
- Turn on **Edit layout** there, from the corner list, or with
  `qs -c caelestia ipc call nebulawidgets toggleEdit` (also `edit`, `lock`). Click the empty desktop
  to finish.
- Hover the bottom-left corner for a quick widget list, **Add widget** and **Edit layout**. Turn it
  off with the **Corner widget list** switch on the plugin's page.
- Right-click a widget (or its tune handle in edit mode) for its options: shape, size, colour,
  opacity and source for shaped widgets; style, surface, background, seconds, date and scale for the
  desktop clock; moving it to another screen.
- GIF and APNG images animate inside their shape. The calendar expands when clicked.
- Card surfaces, glass blur and card opacity default to the plugin's settings; a card can pick its
  own surface in its quick-edit popover.
- Widgets are saved to `${XDG_STATE_HOME:-~/.local/state}/caelestia/nebulawidgets.json`, to-dos
  (and notes without the Notes plugin) to `nebulawidgets-notes.json` next to it. A file that cannot
  be read is left untouched (the widget page says so) instead of being replaced.

### Upgrading from 0.x

Your widgets carry over. The first time 2.0 saves, the old file is kept as
`nebulawidgets.json.v1.bak`. Widgets no longer move with a plain drag: turn on **Edit layout**.
They also stay on their screen; use **Move to next screen** in a widget's options instead of
dragging across monitors.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer;
  typing into the to-do and notes cards needs **2.5.0.r281** or newer (desktop widgets asking for
  keyboard focus).
- `qt6-m3shapes-git` (already required by the shell).

## Install

Install it from **Nexus → System → Plugins**, or enable
`deeadly137/nebulawidgets` in `~/.config/caelestia/plugins.json` with this repository's
`plugins/plugin-nebula-widgets` in your plugin path.

## Credit

Shaped widgets ported from [Nebula](https://github.com/LilaccFlowerr/Nebula). The widget frame
(`WidgetWrapper`, `WidgetSurface`, `WidgetGridLines`, `WidgetMetrics`), the widget cards and their
quick-edit popover (`*Widget`, `WeatherCard`, `WeatherPill`, `WidgetCardShell`,
`WidgetQuickPopover`, `NebulaCoverArt`, `NebulaMediaShapes`), the desktop clock
(`DeskClock`, `SmoothClock`, `StackedClock`, `PixelClock`, `CookieClock`) and the frosted glass
shader are from [vacuited's shell](https://github.com/vacuited/shell) (GPL-3.0), changed to read
each widget's own options instead of the shell's config.
