# Dashboard Terminal

Part of the **MiDnight plugin collection**. A **Terminal** tab in the dashboard: run shell commands
and read their output without opening a terminal window. The dashboard takes keyboard focus while it
is open so the prompt can be typed into.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer, which has the hooks and settings migration this plugin uses.
- A shell that accepts `-c COMMAND` (`fish` by default).

## Settings

`shell`, the executable used to run commands.

## Migration

Replaces the terminal tab of **MiDnight Essentials**; the `shell` setting is copied on first start.

## License

GPL-3.0-only. See `LICENSE`.
