# Focus

A **Focus** tab in the dashboard for studying and deep work:

- **Timer**: Pomodoro cycles (focus, short break, big break after N cycles) or a stopwatch "flow"
  mode, ±5 minute adjustments, presets, optional subjects to tag time with, a chime at the end of a
  phase and automatic Do Not Disturb while you focus.
- **Goals**: a daily goal ring, a streak (with rest days that do not break it) and countdowns to
  exams or milestones.
- **History**: focus time per subject for today, any of the last days, the week or all time, and a
  16-week consistency heatmap.
- **Screen time**: seconds per app per day, a weekly average, and top apps. Locked, sleeping or idle
  time (no input for 5 minutes by default; videos that keep the screen awake still count) is not
  counted.

Everything is stored on this machine, in `~/.local/state/caelestia/` (`focus_ledger.json`,
`focus_session.json`, `screentime.json`; the same files as vacuited's shell, so history carries
over). A running session survives a shell restart.

Settings (lengths, goals, subjects, sounds, countdowns, screen time history) are on the plugin's page
in Nexus → Plugins → Focus. Sounds are freedesktop sound theme names (`complete`, `bell`,
`alarm-clock-elapsed`, …) or an absolute path to an audio file.

The timer can also be driven from a terminal or a keybind:

```sh
qs -c caelestia ipc call pomodoro toggle   # also: reset, skip, extend, reduce, cycleSubject, status
```

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r232** or newer
  (for the lock state).

## Credit

Based on the Focus tab, FocusTimer, FocusLedger and ScreenTime of
[vacuited's shell](https://github.com/vacuited/shell) (GPL-3.0). Changes: it runs as a plugin with
its own settings, the chimes come from the system sound theme, idle time is not counted as screen
time, the app open when the shell starts is counted right away, and clearing screen time history
asks first.

## License

GPL-3.0-only. See `LICENSE`.
