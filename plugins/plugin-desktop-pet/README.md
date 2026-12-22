# Desktop Pet

A port of midnight-shell's Shimeji desktop pet for Caelestia Shell, extended with shared multi-monitor roaming, petting, treats, and multi-pet social interactions. Pets live on the top layer so they stay above windows, while the input surface is limited to the visible sprite rectangles.

## Features

- **Seamless multi-monitor roaming:** When **Roam across monitors** is enabled, pets share a single global world using Hyprland monitor geometry. A pet walks, flies, and can be dragged smoothly across monitor bezels (rendering across both monitors mid-crossing), drops or steps onto mismatched floor heights, and only climbs outer screen walls instead of getting stuck on inner seams.
- **Petting:** Quick left-click a pet to pat it, or gently rub your cursor back and forth over it for head scratches — it squishes happily and pops floating hearts.
- **Feeding & quick actions:** Right-click any pet to open a compact Material 3 menu to **Pet**, drop a **Feed** treat (**Ice cream**, **Donut**, **Snack**, or **Pizza**), trigger **Hop / Climb / Nap**, or **Send to next screen**. Dropped treats bounce onto the floor and attract nearby pets, who trot over (even across monitors) and eat them with the matching Shimeji animation.
- **Multi-pet interactions:** With 2 or more pets, they greet each other with floating hearts, play chase/tag (the tagged pet hops away), cuddle up for sync naps, and race to share dropped treats.
- **IPC controls:** Trigger actions from scripts or Hyprland keybinds via `qs -c caelestia ipc call desktoppet ...`.

## Requirements

- A plugin-enabled Caelestia Shell build with the `desktop-widget` entry point and top-layer support, such as `caelestia-shell-plugins-git`.
- A standard 46-frame Shimeji pack. A Pusheen pack is bundled under `assets/pusheen`.

## Install

Install from **Nexus → System → Plugins** (recommended), or enable `deeadly137/desktoppet` in `~/.config/caelestia/plugins.json`.

## Settings

| Key | Type | Default | Description |
| --- | --- | --- | --- |
| `path` | string | `assets/pusheen` | Directory or `.zip` containing the frame pack. Relative paths resolve against the plugin directory. |
| `count` | int | `1` | Number of pets (`1–8`). Per screen by default (`sharedMonitors = false`), or total shared across all monitors when `sharedMonitors = true`. |
| `scale` | real | `1` | Size multiplier for the 128 px frame pack (`0.5–2`). |
| `sharedMonitors` | bool | `false` | Share pets across all monitors so they walk and can be tossed between screens (changes `count` from per-screen to a shared total). |
| `interactions` | bool | `true` | Enable click/rub petting, right-click feeding/actions menu, and multi-pet social interactions. |
| `autoHide` | bool | `false` | Only show pets on a screen while its active workspace has no tiled windows. |

## IPC commands

```sh
# Pet all cats
qs -c caelestia ipc call desktoppet pet

# Drop a treat on the focused monitor (icecream, donut, chicken, pizza, or "" for random)
qs -c caelestia ipc call desktoppet feed donut

# Call all pets over to the focused monitor
qs -c caelestia ipc call desktoppet summon

# Make all pets hop
qs -c caelestia ipc call desktoppet hop
```

## Frame pack layout

The pack must contain files named `shime1.png` through `shime46.png` in a single directory (standard 46-frame Shimeji layout: walk, fall, drag poses, idle, climb, ceiling walk, snacks/treats, sit/happy/sad, and jump). If `path` points to a `.zip`, the plugin extracts it beside the archive on first load.

## Behavior

- Global simulation and IPC live in `PetWorld.qml` (a `custom` entry point published via `Hooks`), while each monitor's `DesktopPet.qml` renders only the pets, treats, and particles overlapping that monitor. Disabling or reloading the plugin tears down `PetWorld` and stops its `FrameAnimation` cleanly.
- Treats and particles are backed by `ListModel`s so spawning or expiring an item never rebuilds sibling delegates across screens.
- Each `DesktopPet.qml` exposes an `inputMask` built only from visible sprites on that screen, so clicks everywhere else pass straight through to windows and the desktop.
- When `autoHide` hides a screen, its `inputMask` is emptied cleanly while pets continue roaming in the background.
- The right-click `PetMenu.qml` overlay window is only instantiated on the active screen while open, with `HyprlandFocusGrab` and `Esc` dismissal.

## Plugin details

- Manifest id: `deeadly137/desktoppet`
- Entry points: `custom` (`PetWorld.qml`) and `desktop-widget` (`DesktopPet.qml`, `properties.layer = "top"`)
- Architecture:
  - `PetAgent.qml` — per-pet state model
  - `PetCatalog.qml` — static Shimeji frame tables, treat definitions, and constants
  - `ScreenTopology.qml` — cached multi-monitor geometry, adjacency, and reachability queries
  - `PetPhysics.qml` — pure per-frame kinematics and collision stepper
  - `PetWorld.qml` — entry-point-owned world coordinator, `ListModel` stores, IPC handler, AI/social behaviors, and action facade
  - `DesktopPet.qml`, `ShimejiSprite.qml`, `PetMenu.qml` — per-screen viewport and on-demand M3 overlay menu
  - `settings.qml` — Nexus settings schema

## License

GPL-3.0-only. See `LICENSE`.
