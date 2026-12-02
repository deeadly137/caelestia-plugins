# WallFinder

Part of the **MiDnight plugin collection**. Everything about finding and playing wallpapers:

- **Folder tabs** in the launcher's wallpaper picker: the wallpaper directory itself is *Main*,
  each first-level subdirectory is a tab, and Wallpaper Engine workshop items get their own tab.
- **Wallpaper quick toggle** that opens the picker.
- **Wallhaven**: search, preview, download and apply from Nexus → Wallpaper & style → Wallhaven.
  Sketchy and NSFW results need a Wallhaven API key, which is only sent to `wallhaven.cc`.
- **Live wallpapers**: videos through the shell's background renderer, GIF/WebP through a desktop
  overlay, and Wallpaper Engine scenes through `linux-wallpaperengine`, controlled from the
  *Live wallpaper* section of Wallpaper & style. Video wallpapers pause while a fullscreen window
  is visible.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer, which has the hooks and settings migration this plugin uses.
- `curl` for Wallhaven downloads (already a shell dependency).
- `linux-wallpaperengine` only for Wallpaper Engine scenes.

## Settings

Two groups: `wallhaven.*` (API key, categories, purity, sorting, minimum resolution) and `live.*`
(`source`, `engineSource`, `engineSilent`, `engineVolume`, `pauseOnFullscreen`).

## Migration

Replaces **Wallhaven** (`deeadly137/wallhaven`), **livewall** (`deeadly137/livewall`) and the
wallpaper part of **MiDnight Essentials**. Their settings are copied into the two groups on first
start; remove the old plugins afterwards so two live-wallpaper engines do not run at once.

## License

GPL-3.0-only. See `LICENSE`.
