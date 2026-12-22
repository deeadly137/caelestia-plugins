# Launcher+

A MiDnight Shell port (tag `midnight`). Everything MiDnight Shell added to the launcher, as
commands after the launcher's action prefix (`>` by default; type `>` to see them all):

- **`>clipboard`**: clipboard history from `cliphist`. Enter copies the entry and closes the
  launcher; images are listed as `Image W×H`. The buttons on each row star it (`Ctrl+S`) or delete it
  from the history (`Ctrl+D`) and need shell **2.5.0.r364** or newer. Starred clips move to the top the
  next time you open the list. The selected image, or the full text of the selected
  clip, is previewed to the right of the list (shell **2.5.0.r358** or newer).
- **`>emoji`**: emoji search by name or tag (`fire`, `heart`), sorted by favourites and how often
  you use them. Enter copies the emoji, and the star button on each row (`Ctrl+S`) adds it to your
  favourites (shell **2.5.0.r364** or newer).
- **`>keybinds`**: a searchable list of your Hyprland keybinds with readable descriptions. Enter
  runs the bind.
- **Hide apps**: a button on every app row hides it from the launcher until you show it again.

Starring and deleting keep the launcher open, so you can do several in a row.

## Opening from a shortcut

The plugin registers two Hyprland global shortcuts, `caelestia-plugins:clipboard` and
`caelestia-plugins:emoji`.

**This plugin edits your `hypr-user.lua`.** With the Caelestia dots, the first time you use `>clipboard`
or `>emoji` it adds a marked block to `~/.config/caelestia/hypr-user.lua` that makes the dots' keys for
them open these lists instead of fuzzel, and shows a message saying so. Those are `kbClipboard` and
`kbClipboardDel` for the clipboard and `kbEmoji` for emoji, with your values from `hypr-vars.lua`. The
previous file is kept as `hypr-user.lua.bak-launcherplus`.

It skips a key that is empty or that you gave another bind, leaves `kbClipboard` or `kbEmoji` alone if
you already bound the matching shortcut yourself, and only works with the dots' Lua config. While the
plugin is disabled the keys open fuzzel again (after a Hyprland reload). To undo it, turn off **Use the
clipboard keys** and **Use the emoji key** in the plugin's settings before uninstalling, or delete the
block.

To bind other keys yourself, use `hypr-user.lua`:

```lua
hl.bind("SUPER + H", hl.dsp.global("caelestia-plugins:clipboard"))
```

Scripts can use the shell's IPC instead: `qs -c caelestia ipc call launcher openClipboard` (or
`openEmoji`). The stock `caelestia clipboard` command opens its own fuzzel picker, not this list.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r353** or newer.
- [`cliphist`](https://github.com/sentriz/cliphist) with a running `wl-paste --watch cliphist store`
  (the shell does not start the watcher), and `wl-clipboard` for `wl-copy`.
- The `caelestia` CLI for emoji data; without it the packaged `emojis.txt` is used.
- `lua` (5.x) for reading Lua Hyprland configs with descriptions; otherwise `hyprctl binds -j`.

## Settings

| Key | Description |
| --- | --- |
| `hiddenApps` | Desktop entry ids hidden from the launcher. |
| `clipboard.action` | Command name, default `clipboard`. |
| `clipboard.historySize`, `clipboard.showImages`, `clipboard.showPreview` | Entries shown per query; include image entries; show the preview. |
| `clipboard.useKeybind` | Point the dots' clipboard keys at this list. |
| `emoji.action`, `emoji.limit` | Command name (`emoji`) and entries shown. |
| `emoji.useKeybind` | Point the dots' emoji key at this list. |
| `keybinds.action`, `keybinds.limit` | Command name (`keybinds`) and entries shown. |

Clipboard favourites are kept in `~/.local/state/caelestia/clipboard/favourites.json` and emoji
favourites and usage counts in `~/.local/state/caelestia/emoji/state.json`.

## Migration

Replaces the **Clipboard**, **Emoji** and **Keybinds** plugins and the hide-apps part of
**MiDnight Essentials**. Their settings are copied into Launcher+ the first time it starts, and the
favourites files above are shared, so nothing is lost. Remove the old plugins afterwards; they would
otherwise register the same commands twice.

## License

GPL-3.0-only. See `LICENSE`.
