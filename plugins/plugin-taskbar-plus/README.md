# Taskbar+

Part of the **MiDnight plugin collection**. Adds two status icons to the bar: notifications (opens
the sidebar) and peripheral batteries (mice, keyboards, headsets).

The bar's screen edge is a shell setting: Nexus → Panels → Taskbar → **Position**. Taskbar+ 1.0
owned it; since 1.1 it no longer does, so the edge stays where you put it whether or not this
plugin is enabled.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer, which has the hooks and settings migration this plugin uses.

## Settings

`showNotifications`, `showPeripheralBattery`, `peripheralBatteryExcluded`.

## Migration

Replaces the status icons of **MiDnight Essentials**; their settings are copied over on first start.

## License

GPL-3.0-only. See `LICENSE`.
