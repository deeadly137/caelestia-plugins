# Notes

A **Notes** tab in the dashboard: a list of notes on the left, an editor on the right, and a
markdown preview. Notes save as you type and when the dashboard closes, and they persist across
restarts in `~/.local/state/caelestia/notes_tab.json`.

Editor shortcuts: Ctrl+Z / Ctrl+Shift+Z or Ctrl+Y (undo/redo), Ctrl+B (bold), Ctrl+I (italic).

The notes are shared with other plugins through the `notes.state` hook: [Nebula Widgets](../plugin-nebula-widgets)'
notes card shows and edits the same notes while this plugin is enabled.

## Credit

Based on [Caelestia-Notes-Dashboard](https://github.com/ItsXyzzy/Caelestia-Notes-Dashboard) by
**ItsXyzzy** (GPL-3.0). This plugin packages it without patching any shell files and keeps the same
notes file, so notes from the original carry over.

Changes from the original:
- If the notes file exists but cannot be read, the tab says so and does not save, instead of
  replacing it with an empty list on the next keystroke.
- Nothing is saved before the existing file has been read, and a pending save is written when the
  dashboard closes.
- Keyboard focus comes from the plugin system (`drawers.wantsKeyboard`) instead of a patched
  `ContentWindow.qml`.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer.

## License

GPL-3.0-only. See `LICENSE`.
