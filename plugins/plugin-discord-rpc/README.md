# Discord Rich Presence

**Discord Rich Presence** shows what you are doing on Discord: the Steam game you are playing,
a window you chose, or your shell and system. It is a port of MiDnight Shell's ARPC service, but it
talks to Discord's local IPC socket from QML (`Quickshell.Io.Socket`), so it needs no native code
and no shell rebuild.

## Features

- **Steam games** — a running `steam_app_<id>` window is shown with its store name. With a
  SteamGridDB key stored in the keyring the game's icon is used as the large image.
- **Target windows** — the first window whose class matches the target list is shown as its title
  plus "Using <class>".
- **Shell info** — when nothing else matches: OS, kernel and the current colour scheme, with
  Website/GitHub buttons.
- **Manual override** — fixed details/state/images instead of anything detected.
- Works with Discord, Canary/PTB, Vesktop and the Flatpak/Snap builds (it looks for
  `discord-ipc-0`…`9` in the runtime directory and the sandbox paths), reconnects when Discord
  starts later, and clears the presence when the plugin is disabled.
- Updates are debounced and sent at most once every four seconds, below Discord's rate limit.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`); only `custom` entry
  points are used.
- A Discord client with rich presence enabled.
- Optional: `secret-tool` (libsecret) and a SteamGridDB API key for game icons:

  ```sh
  secret-tool store --label "SteamGridDB" service caelestia-shell account steamgriddb
  ```

## Install

Install from Nexus → Plugins, or copy `plugins/plugin-discord-rpc` to
`~/.local/share/caelestia/plugins/deeadly137-discordrpc` and enable `deeadly137/discordrpc` in
`~/.config/caelestia/plugins.json`.

## Settings

| Key | Type | Description |
| --- | --- | --- |
| `clientId` | string | Discord application id. Its art assets can be referenced by key. |
| `steamAutoDetect` | bool | Show running Steam games. |
| `steamBlacklist` | string | Comma-separated app ids or `^regex$` patterns to ignore. |
| `targetWindows` | string | Comma-separated window classes or `^regex$` patterns to show. |
| `shellInfo` | bool | Show OS/kernel/scheme when nothing else matches. |
| `shellImage` | string | Large image (URL or art key) for the shell info presence. |
| `manualOverride` | bool | Always show the fields below. |
| `details`, `state` | string | Manual presence lines. |
| `largeImage`, `smallImage` | string | Manual presence images (URL or art key). |

Lists are comma-separated text because list settings render as a single text row.

## Privacy

The plugin only talks to the local Discord client, plus `store.steampowered.com` (game name and
review summary) and `steamgriddb.com` (icon, only with a stored key) while a Steam game is
running. Window titles of matching target windows are sent to Discord.

## Differences from MiDnight Shell

- No C++ `DiscordIpc` singleton: the IPC framing is done in QML. `Socket.write()` sends text as
  UTF-8, so payloads are padded with JSON whitespace until every length byte is ASCII.
- Settings live in Nexus → Plugins instead of `services.arpc*` in `shell.json`.
- Steam's review endpoint currently redirects to the storefront, so the state falls back to
  "Playing via Steam" (midnight has the same behaviour today).

## License

GPL-3.0-only. See `LICENSE`.
