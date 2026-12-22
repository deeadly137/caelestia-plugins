# Power+

Battery, keep-awake and the session menu in one plugin, from
[vacuited's shell](https://github.com/vacuited/shell) (GPL-3.0). Each feature has its own switch
in the plugin settings; switching one off gives the shell's own version back.

## Battery popout

A tank that fills with the charge (error colour when low, primary while charging, with a shimmer
while it charges), the time left or to full (or the clock time, as an option), the "performance
degraded" warning and the power profiles. vacuited's HP-only "cool" profile is left out.

## Keep awake

Three modes in the utilities drawer's keep-awake card and a quick toggle:

- **Off**: normal power management.
- **No sleep**: the screen still locks when idle, but screen-off and suspend are skipped.
- **No lock or sleep**: the shell's own idle inhibitor.

```sh
caelestia shell ipc keepawake getMode      # 0, 1 or 2
caelestia shell ipc keepawake setMode 1
caelestia shell ipc keepawake cycle
```

## Power hub

A radial power hub in place of the session menu, with its own options: dial style, confirmation
for power off and reboot, status chips, the Caelestia logo in the centre, a pitch black backdrop,
and **Close apps first**, which logs out, powers off and reboots through
[hyprshutdown](https://github.com/hyprwm/hyprshutdown) so apps close gracefully (the normal
command runs when hyprshutdown is not installed).

## Migration

Replaces **Battery+**, **Keep Awake** and **Power Hub**; their settings are carried over. Remove
the old plugins once this one is enabled, or their features run twice.
