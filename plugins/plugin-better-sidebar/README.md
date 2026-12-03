# Better Sidebar

Part of the **MiDnight plugin collection**. Adds MiDnight Shell's sidebar tabs next to the shell's
notifications: an **AI Assistant** (Ollama, OpenRouter or OpenClaw, with model pickers, chat history
and optional web search) and an **Arch Linux news** feed. While it is enabled, the utilities panel
no longer opens together with the sidebar (it can still be opened on its own) and the sidebar takes
keyboard focus so you can type into the assistant.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer, which has the hooks and settings migration this plugin uses.
- `python-playwright` (plus `playwright install firefox`) only for celestial mode (web search).
- `grim` for screenshots.

## Commands and memory

Type `/` in the prompt box for commands: `/new`, `/clear` (delete this chat and start a new one),
`/history`, `/model [name]` (switch, or open the picker), `/learn <fact>`, `/memory`,
`/forget <number|all>` and `/help`. What you `/learn` is added to every chat and kept in
`~/.local/share/caelestia/ai/memory.json`. Commands and memory follow
[vacuited's shell](https://github.com/vacuited/shell) (GPL-3.0).

## Screenshots

The screen button next to the prompt box takes a screenshot of the focused monitor (the sidebar
steps out of the way for it) and sends it with your next message, for models that can see images
(e.g. `llava`, `gemma3`, `qwen2.5vl` on Ollama, or vision models on OpenRouter). Press it again to
drop the screenshot before sending. Only that one message carries the image. Needs `grim`.

## Tools (celestial mode)

With celestial mode on, the assistant can search the web, read a page, open an installed app, set a
timer or a reminder, check the weather, and run a few `caelestia` commands (`toggle`, `scheme`,
`wallpaper` only). Reminders arrive as notifications, also with the sidebar closed, and are kept in
`~/.local/share/caelestia/ai/reminders.json` across restarts; one that came due while the shell was
off arrives on the next start, marked as late. The reminder tool follows
[vacuited's shell](https://github.com/vacuited/shell) (GPL-3.0).

Tools never run through a shell: whatever the model passes (or a web page it read slips in) is
handed to the program as plain arguments, so it cannot run commands of its own.

## Settings

`showNews`, `initialSidebarTab` (`notifications`, `ai` or `news`) and the `ai*` provider keys.
Chat history stays in `~/.local/share/caelestia/ai/chats.json`.

## Migration

Replaces the sidebar part of **MiDnight Essentials** (`deeadly137/dimessentials`). On first start
the plugin copies those settings, including API keys and tokens, from the old plugin. The old
settings are left in place; remove MiDnight Essentials once this works.

## License

GPL-3.0-only. See `LICENSE`.
