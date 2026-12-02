# Better Sidebar

Part of the **MiDnight plugin collection**. Adds MiDnight Shell's sidebar tabs next to the shell's
notifications: an **AI Assistant** (Ollama, OpenRouter or OpenClaw, with model pickers, chat history
and optional web search) and an **Arch Linux news** feed. While it is enabled, the utilities panel
no longer opens together with the sidebar (it can still be opened on its own) and the sidebar takes
keyboard focus so you can type into the assistant.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer, which has the hooks and settings migration this plugin uses.
- `python-playwright` (plus `playwright install firefox`) only for celestial mode (web search).

## Settings

`showNews`, `initialSidebarTab` (`notifications`, `ai` or `news`) and the `ai*` provider keys.
Chat history stays in `~/.local/share/caelestia/ai/chats.json`.

## Migration

Replaces the sidebar part of **MiDnight Essentials** (`deeadly137/dimessentials`). On first start
the plugin copies those settings, including API keys and tokens, from the old plugin. The old
settings are left in place; remove MiDnight Essentials once this works.

## License

GPL-3.0-only. See `LICENSE`.
