# Bar Penguin

A little penguin in the bar whose mood follows your CPU:

| Smoothed CPU load | Penguin |
| --- | --- |
| below 5% | sleeps, breathing, with floating z's |
| 5% to 15% | waddles |
| 15% and above | runs, flapping |

The load is smoothed every second, and each threshold has a small dead band so the penguin does not
flicker between moods. Hover it for what it is doing with the CPU load and temperature; click it to
make it hop. It is drawn from shapes in your colour scheme, or in classic black, white and orange,
and adapts to any bar edge.

The entry is added to the end of the bar. To move it, list `{"id": "barpenguin", "enabled": true}`
in `bar.entries.start`, `center` or `end` in `~/.config/caelestia/shell.json`.

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer.

## Settings

Classic colours, the wake-up and running thresholds, and the size relative to the bar.

## Credit

Idea from [TuxWalk](https://github.com/Nazar1Kazakov/tuxwalk) by Nazar1Kazakov. TuxWalk has no
license, so no code or artwork was taken from it; the penguin and its animation are drawn here from
scratch.

## License

GPL-3.0-only. See `LICENSE`.
