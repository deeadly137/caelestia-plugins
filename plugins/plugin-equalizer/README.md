# Equalizer

An **Equalizer** tab in the dashboard that controls the EasyEffects output equalizer: drag, scroll or
use the arrow keys on a band (Space resets it), pick one of nine presets (Flat, Bass Boost, Deep Bass,
Treble Boost, Vocal, Electronic, Rock, Classical, Night Listening), or switch the equalizer off to
compare. Changes are grouped and verified through EasyEffects' local control socket, so the tab
always shows the real settings.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer.
- Native **EasyEffects 8.3 or newer** (not the Flatpak) with an **Equalizer** in its Output effects,
  the **LSP LV2 plugins**, and **Python 3**. On Arch: `pacman -S easyeffects lsp-plugins-lv2`.

The plugin installs nothing and does not change EasyEffects' own settings. When something is
missing the tab says what, and it can start EasyEffects in the background or open its window so you
can add the Equalizer effect. To have the equalizer at login, enable EasyEffects' own "Launch at
system startup" option.

## Credit

Based on [caelestia-equalizer](https://github.com/DevMagician543/caelestia-equalizer) by
**DevMagician543** and contributors (GPL-3.0): the controls, animations, presets and the
`easyeffects.py` socket client are theirs. This plugin packages them as a dashboard tab without
patching shell files or running an installer.

## License

GPL-3.0-only. See `LICENSE`.
