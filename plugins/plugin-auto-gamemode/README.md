# Auto Game Mode

**Auto Game Mode** adds MiDnight Shell's game mode extras to Caelestia. Core already provides game
mode itself (the quick toggle, the `gameMode` IPC target, toasts and the Hyprland overrides in
`utilities.gameMode.options`); this plugin decides *when* it is on and makes windows opaque.

## Features

- **Automatic game mode** — game mode turns on while a window whose class matches the game list
  is open, and off again when the last one closes. It only turns off game mode it turned on itself,
  so enabling it by hand during a game is never undone.
- **Opaque windows** — while game mode is on every window is forced opaque. Core's `reload` when
  game mode ends restores the normal rules.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`); only a `custom` entry
  point is used.
- Hyprland (Lua or classic config).

## Install

Install from Nexus → Plugins, or copy `plugins/plugin-auto-gamemode` to
`~/.local/share/caelestia/plugins/deeadly137-autogamemode` and enable `deeadly137/autogamemode`
in `~/.config/caelestia/plugins.json`.

## Settings

| Key | Type | Description |
| --- | --- | --- |
| `autoEnable` | bool | Turn game mode on/off with game windows. |
| `gameClasses` | string | Comma-separated classes or `^regex$` patterns. Default `^steam_app_.*$, ^gamescope$`. |
| `opaqueWindows` | bool | Force windows opaque while game mode is on. |

Which Hyprland options game mode changes (animations, blur, gaps, shadows, rounding, tearing) is
the core `utilities.gameMode.options` map in `shell.json`.

## Notes

- Turning `opaqueWindows` off while game mode is on takes effect the next time game mode ends.
- Disabling the plugin leaves game mode in whatever state it is; toggle it from the utilities
  drawer.

## Differences from MiDnight Shell

- Event-driven (window open/close) instead of a 500 ms poll.
- midnight's per-option switches are core's `options` map here, and its target-window picker page
  is the `gameClasses` setting.
- Hiding the visualiser, desktop lyrics, shimeji and toast transparency during game mode is not
  part of this plugin; those belong to the features themselves.

## License

GPL-3.0-only. See `LICENSE`.
