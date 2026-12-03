# Power Hub

Replaces the session menu with a **radial power hub**. Open the session menu as usual (the power
button, your session keybind, or `qs -c caelestia ipc call drawers toggle session`) and instead of the button
column you get:

- a dial that grows from the bar's corner with your session actions (logout, power off, hibernate,
  reboot, as configured in Nexus → Session or `session.commands` in `shell.json`);
- a large clock and date, and the selected action's description in the middle;
- pointer, scroll-wheel and keyboard selection, with power off and reboot needing a second press;
- chips when a screen recording or keep-awake is running.

The centre of the dial shows your session GIF (Nexus → Appearance) or, optionally, the Caelestia
logo. Disable the plugin to get the stock session menu back.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r237** or newer
  (for the `session.replaced` hook).

## Settings

Dial style (rim or halo), confirmation for power off and reboot, status chips, Caelestia logo in
the centre, and a pitch black backdrop.

**Close apps first** runs log out, power off and reboot through
[hyprshutdown](https://github.com/hyprwm/hyprshutdown), which closes every app gracefully and shows
what is still open before Hyprland exits. Your configured `session.commands` still decide what
happens afterwards. Without hyprshutdown installed, the normal command runs.

For testing, start the shell with `CAELESTIA_POWER_DRY_RUN=1`: actions are then only logged.

## Credit

From [vacuited's shell](https://github.com/vacuited/shell) (GPL-3.0), `modules/session`. Changes:
it runs as a plugin overlay instead of replacing shell files, takes its actions from this shell's
session settings, uses the Caelestia logo instead of vacuited's own, and leaves out the parts that
redraw vacuited's taskbar.

## License

GPL-3.0-only. See `LICENSE`.
