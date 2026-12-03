# A quick list of the plugins available in this shell.

-# They are not installed with the shell.
Each plugin can be installed separately from *Nexus → Plugins.*

`index.json` is the index file that the shell uses to fetch plugins.
It basically selects a subdirectory (which would be a plugin), so that the installer shallow-clones the repository moves it into `~/.local/share/caelestia/plugins/<id>`.
Its `collections` list groups plugins in Nexus (with an *Install all* button); a plugin in a collection is still a normal, separate plugin.

-# Organized as: Path → ID → Quick description

## MiDnight plugin collection

MiDnight Shell's features, one plugin per feature area. They replace the old `MiDnight Essentials`, `Wallhaven`, `livewall`, `Clipboard`, `Emoji` and `Keybinds` plugins; their settings are copied over on first start.

`plugin-better-sidebar` → `deeadly137/bettersidebar` → AI assistant and Arch news tabs in the sidebar

`plugin-taskbar-plus` → `deeadly137/taskbarplus` → Bar on any screen edge, notification and peripheral battery icons

`plugin-wallfinder` → `deeadly137/wallfinder` → Wallpaper folder tabs, picker toggle, Wallhaven, video / GIF / Wallpaper Engine wallpapers

`plugin-dashboard-terminal` → `deeadly137/dashterminal` → Terminal tab in the dashboard

`plugin-launcher-plus` → `deeadly137/launcherplus` → Launcher commands: `>clipboard`, `>emoji`, `>keybinds`, and hiding apps

`plugin-window-switcher` → `deeadly137/windowswitcher` → Search open Hyprland windows in the launcher

`plugin-dock` → `deeadly137/dock` → Application dock for the bar with hover previews

`plugin-pipmanager` → `deeadly137/pipmanager` → Picture in Picture auto-align with a utilities card

`plugin-discord-rpc` → `deeadly137/discordrpc` → Discord rich presence over local IPC, QML only

`plugin-auto-gamemode` → `deeadly137/autogamemode` → Game mode on while a game window is open, opaque windows

`plugin-desktop-lyrics` → `deeadly137/desktoplyrics` → Synchronized lyrics on desktop

`plugin-desktop-pet` → `deeadly137/desktoppet` → Shimeji desktop pet

## More plugins

`plugin-nebula-widgets` → `deeadly137/nebulawidgets` → Nebula Shell-style desktop widgets

`plugin-notes` → `deeadly137/notes` → Notes tab in the dashboard (based on ItsXyzzy's Caelestia-Notes-Dashboard)

`plugin-equalizer` → `deeadly137/equalizer` → EasyEffects equalizer tab in the dashboard (based on DevMagician543's caelestia-equalizer)

`plugin-focus` → `deeadly137/focus` → Focus tab: Pomodoro, goals, streaks, heatmap and screen time (based on vacuited's shell)

`plugin-tailscale` → `deeadly137/tailscale` → Tailscale status icon, popout and quick toggle

`plugin-visualiser` → `deeadly137/visualiser` → GPU audio visualiser on the desktop, five styles (based on vacuited's shell)

`plugin-bar-penguin` → `deeadly137/barpenguin` → a penguin in the bar that sleeps, walks or runs with the CPU load

`plugin-power-hub` → `deeadly137/powerhub` → radial power hub in place of the session menu (based on vacuited's shell)

`plugin-keep-awake` → `deeadly137/keepawake` → three keep-awake modes in the utilities drawer, plus a quick toggle (based on vacuited's shell)

`plugin-battery-plus` → `deeadly137/batteryplus` → a battery popout with a charge tank and power profiles (based on vacuited's shell)

`plugin-audio-plus` → `deeadly137/audioplus` → an audio popout with a tall volume slider and per-app volume (based on vacuited's shell)

`plugin-shell-assets` → `deeadly137/shellassets` → change the profile picture, logo, GIFs and placeholder images from Nexus (based on vacuited's shell)

`plugin-welcome` → `deeadly137/welcome` → first-run welcome card and an update avatar with an update popup

`plugins/better-lyrics` ([LonelyOmen/caelestia-plugins](https://github.com/LonelyOmen/caelestia-plugins)) → `xlonely/betterlyrics` → Better Lyrics desktop lyrics

`plugins/astra-strike` ([LonelyOmen/caelestia-plugins](https://github.com/LonelyOmen/caelestia-plugins)) → `xlonely/astra` → Astra Strike, a quick-toggle arcade game (Rust engine built locally)
