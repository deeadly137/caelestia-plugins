# caelestia-plugins

A fork of [caelestia-dots/shell](https://github.com/caelestia-dots/shell) with a plugin system.

The shell itself stays as close to upstream as possible. It only gets the hooks plugins need, and
everything extra (MiDnight's features, vacuited's power hub, desktop widgets, and so on) lives in
plugins you can install, turn off or remove from Nexus. Upstream changes are merged in regularly.

It needs [Quickshell](https://quickshell.outfoxxed.me) (git version) and [Hyprland](https://hypr.land),
same as upstream. If you want the whole Caelestia setup and not just the shell, install the
[Caelestia dotfiles](https://github.com/caelestia-dots/caelestia) first and then swap the shell
for this one.

## Installing

### Arch Linux

The AUR package is `caelestia-shell-plugins-git`. It builds the latest commit of this repo and
replaces `caelestia-shell` / `caelestia-shell-git`, so remove those first or let your AUR helper do it.

```sh
paru -S caelestia-shell-plugins-git
```

Don't edit the files the package installs. If you want to change the shell, use a manual install.

### Manual install

Dependencies (`git` is there because Nexus uses it to download plugins):

caelestia-lib, caelestia-cli, quickshell-git, glibc, gcc-libs, ddcutil, brightnessctl, libcava, networkmanager,
lm_sensors, aubio, libpipewire, libqalculate, power-profiles-daemon, ttf-material-symbols-variable,
ttf-rubik-vf, ttf-cascadia-code-nerd, qt6-base, qt6-declarative, qt6-imageformats, qt6-multimedia,
qt6-m3shapes-git, bash, git

Optional: fish (opening launcher calculations in a terminal, and updating from the Welcome plugin) and
libnotify (profile picture change messages and Better Sidebar reminders).

To build you also need cmake, ninja and qt6-shadertools.

```sh
cd ~/.config/quickshell
git clone https://github.com/deeadly137/caelestia-plugins.git caelestia

cd caelestia
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/
cmake --build build
sudo cmake --install build
```

[caelestia-lib](https://github.com/caelestia-dots/lib) is Caelestia's shared C++ library. It is on the
AUR as `caelestia-lib`; anywhere else, build and install it first (its README has the commands).

The CMake flags `INSTALL_QMLDIR` and `INSTALL_QSCONFDIR` change where the QML module and the
Quickshell config go.

To update a manual install, `git pull` in the checkout and run the three cmake commands again.

## Running

Start it with `caelestia shell start -d` (or `qs -c caelestia -n -d`). With the Caelestia dotfiles it
already starts on login.

Keybinds go through Hyprland global shortcuts, and every IPC command works through
`caelestia shell ipc ...`. `caelestia shell ipc` on its own lists them.

## Plugins

Open Nexus and go to Plugins. From there you can browse the index, install, update, turn plugins on
and off and change their settings. Installed plugins check for updates in the background and can
update themselves.

Nothing is installed with the shell. A plugin only does something once you install and enable it, and
disabling one puts the stock shell back the way it was.

- [`plugins/`](plugins) has every first-party plugin, and [`plugins/README.md`](plugins/README.md)
  lists them with a one line description each.
- [`plugins/index.json`](plugins/index.json) is the index Nexus reads. Third-party plugins are added
  there by pull request.
- Installed plugins go to `~/.local/share/caelestia/plugins/<author>-<name>/`. Their on/off state and
  settings are kept in `~/.config/caelestia/plugins.json`.

### Writing a plugin

A plugin is a folder with a `manifest.json` and some QML. The manifest lists entry points (bar entry,
sidebar page, launcher provider, utilities card, desktop widget, Nexus page, overlay and so on) and
the shell loads each one in the right place. Editing a plugin's files reloads it without restarting
the shell.

- [`plugin/README.md`](plugin/README.md) documents the runtime: manifest fields, entry point types,
  settings and hot reload.
- [`examples/plugins`](examples/plugins) has two small example plugins and shows how to load a plugin
  from any folder with `CAELESTIA_PLUGIN_PATH`.
- The plugins in [`plugins/`](plugins) are real examples of every entry point type.

To get a plugin into the index, open a pull request that adds it to `plugins/index.json` and
`plugins/README.md`. The plugin can live in your own repo.

## Configuring

The config is the same as upstream: `~/.config/caelestia/shell.json`, with per-monitor overrides in
`~/.config/caelestia/monitors/<monitor>/shell.json`. Settings shared with the CLI, like the wallpaper
folder (`paths.wallpapersDir`) and smart scheme, are in `~/.config/caelestia/config.json`. Most
options can be changed in Nexus. For the
full list of options see the
[upstream README](https://github.com/caelestia-dots/shell#configuring).

Plugin settings are not in `shell.json`. Change them in Nexus, on each plugin's page.

## Help

Ask in the [Caelestia Discord](https://caelestiashell.com/discord), or open an issue here. Problems
that also happen on the stock shell belong upstream.

## Credits

The shell is [Caelestia](https://github.com/caelestia-dots/shell) by Soramane and its contributors.
Several plugins are ports from [MiDnight Shell](https://github.com/dim-ghub/midnight-shell) by DiM,
[vacuited's shell](https://github.com/vacuited/shell) and [Nebula](https://github.com/LilaccFlowerr/Nebula).
Each plugin's README says where it comes from.

Licensed under GPL-3.0, same as upstream.
