# Keep Awake

Three keep-awake modes for Caelestia, in place of the utilities drawer's on/off switch (the mode
pill and wording come from [vacuited's shell](https://github.com/vacuited/shell), GPL-3.0):

- **Off**: normal power management.
- **No sleep**: when you are idle the screen still locks, but every other idle action (turning
  the screen off, suspending) is skipped.
- **No lock or sleep**: the shell's own idle inhibitor, so nothing happens while you are idle.
  The bar and the rest of the shell show it exactly as before.

The card takes the stock card's place in the utilities drawer (shown when **Keep awake** is
enabled under Nexus → Panels → Utilities). A quick toggle cycles the three modes.

## IPC

```sh
caelestia shell keepawake getMode      # 0, 1 or 2
caelestia shell keepawake setMode 1
caelestia shell keepawake cycle
caelestia shell keepawake isEnabled
```

The stock `idleInhibitor` target still works and controls the "no lock or sleep" mode.

"No sleep" lasts until the shell restarts; "no lock or sleep" is the shell's own setting.
