# Taskbar+

A MiDnight Shell port (tag `midnight`). Puts the bar on any screen edge (left, right, top or
bottom), chosen from the **Position** row at the top of Nexus → Panels → Taskbar, and adds two
status icons: notifications (opens the sidebar) and peripheral batteries (mice, keyboards,
headsets).

Like upstream Caelestia, the shell itself has no bar position setting: without this plugin the bar
is on the left and the Position row is not shown.

## Layout

The **Layout** section at the bottom of the same page lists everything on the bar, including the
entries other plugins add (the Dock, for example). Drag an entry to reorder it or move it to another
part of the bar, and use its switch to hide it. Changes apply right away.

This edits the shell's own `bar.entries` in `~/.config/caelestia/shell.json`, so the layout stays if
you disable the plugin.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r353** or newer.

## Settings

`barPosition`, `showNotifications`, `showPeripheralBattery`, `peripheralBatteryExcluded`.
Disabling the plugin puts the bar back on the left.

## Migration

Replaces the bar part of **MiDnight Essentials**; its settings are copied over on first start.

## License

GPL-3.0-only. See `LICENSE`.
