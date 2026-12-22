# Welcome

A warm welcome to Caelestia Plugins, and a heads-up when an update drops.

- **First start:** the maintainer's head peeks up from the bottom of the screen, looks around and
  jumps into a card that introduces plugins and update notices, with **Explore plugins** (opens
  Nexus → Plugins) or **Check later**. It is shown once.
- **Update available:** the maintainer peeks in from the screen edge opposite the bar (the
  session-menu side), leaning towards the middle, with a bouncing exclamation mark. Click it for a
  popup in that top corner: a custom message (from the repo's `news.json`), the latest changes,
  **Update now** (opens a terminal with `caelestia update`), **What's new** (the comparison on
  GitHub) and **Later** (hides the avatar for that version). Only the upper half of the figure
  shows inside the popup.
- **Plugin updates:** the same avatar appears when updates for your installed plugins are
  available, and the popup gets an **Open Nexus** row. Each set of updates is announced once.
- **Unstable dots:** if your Caelestia dots were installed with the CLI and aren't on the `unstable`
  branch, the avatar offers it once, and the popup keeps a **Switch to unstable** button. It opens a
  terminal with `caelestia update --branch unstable`, which shows what will change and asks before doing
  anything. If your CLI is too old for that, it installs `caelestia-cli-git` first. To go back later:
  `caelestia update --branch main`.

Everything can be switched off on the plugin's page, or by disabling the plugin.

```sh
qs -c caelestia ipc call welcome show        # the welcome card again (hide closes it)
qs -c caelestia ipc call welcome testUpdate  # preview the update avatar and popup
qs -c caelestia ipc call welcome testDots    # preview the unstable dots offer
```

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r242** or newer
  (to open Nexus on the Plugins page).
- The installed version is read with `pacman -Q` (Arch package install), and compared with
  `main` on GitHub to detect available updates.

The figure is the maintainer's plague-doctor character, traced to `mascot.svg`.

## License

GPL-3.0-only. See `LICENSE`.
