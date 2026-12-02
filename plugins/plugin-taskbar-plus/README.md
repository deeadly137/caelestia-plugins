# Taskbar+

Part of the **MiDnight plugin collection**. Puts the bar on any screen edge (left, right, top or
bottom), chosen from the **Position** row at the top of Nexus → Panels → Taskbar, and adds two
status icons: notifications (opens the sidebar) and peripheral batteries (mice, keyboards,
headsets).

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer, which has the hooks and settings migration this plugin uses.

## Settings

`barPosition`, `showNotifications`, `showPeripheralBattery`, `peripheralBatteryExcluded`.
Disabling the plugin returns the bar to the shell's own edge.

## Migration

Replaces the bar part of **MiDnight Essentials**; its settings are copied over on first start.

## License

GPL-3.0-only. See `LICENSE`.
