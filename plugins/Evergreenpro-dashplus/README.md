# Dashboard++

A MiDnight Shell port (tag `midnight`). Replaces the **Dashboard** tab with MiDnight's: the same
layout, with MiDnight's calendar (the sunny blob on today, Pastafarian holidays marked with a dot and a
tooltip), its media GIF or drifting shapes, and the optional Hyprland splash text next to the profile
picture. The tab stays in first place; no tab is added.

## Settings

- `profilePicShape`, the shape of the profile picture (Circle, Square, Pill, Diamond, Clam Shell,
  Pentagon, Gem, Cookie 4/6/7/9/12 sided). Default: Pill, the same as the stock tab.
- `showPastafarianHolidays`, mark the holidays on the calendar. Off also stops the holiday list from being
  fetched. Default: on.
- `showHyprlandSplash`, show Hyprland's `hyprctl splash` text instead of the window manager name.
- `useMediaShapes`, `syncMediaShapesToBeat`, `randomizeMediaShapeColors`, replace the media GIF with
  shapes, move them to the beat, give them random colours.
- `colorizeMediaGif`, tint the media GIF with the primary colour.

## How it works

The plugin does not patch any shell files. It finds the dashboard through `ShellState`, and each time
the dashboard opens (or its tab list changes) points the Dashboard tab's loader at MiDnight's. The stock
tab is built first, so there can be a brief flash of it on opening. Disabling the plugin brings the stock
tab back.

While the holidays are on, the list is fetched from pastafariancalendar.com at start and retried every 30
seconds until it works. `hyprctl splash` is run once at start.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r301** or newer.
- Hyprland, for the splash text option.

## Credit

Based on [MiDnight Shell](https://github.com/dim-ghub/midnight-shell) by **dim-ghub** (GPL-3.0).

## License

GPL-3.0-only. See `LICENSE`.
