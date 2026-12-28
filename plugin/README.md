# Plugin runtime

This directory holds the shell side of the plugin system: discovery, the manifest model, the QML
module that every plugin's files are registered into, and the loader that instantiates entry
points. Author-facing documentation lives in [`../examples/plugins/README.md`](../examples/plugins/README.md);
this file documents the runtime contract those authors can rely on.

## Layout

A plugin is a directory holding a `manifest.json` and its QML files:

```
~/.local/share/caelestia/plugins/<author>-<name>/   # installed and managed by Nexus
~/.config/caelestia/plugins/<any>/                  # hand-copied
$CAELESTIA_PLUGIN_PATH/<any>/                       # development
```

The search roots are, in order, the managed data directory, `~/.config/caelestia/plugins`, the
directories in `CAELESTIA_PLUGIN_PATH` (colon separated) and the `path` list in
`~/.config/caelestia/plugins.json`. A directory counts as a plugin when it contains
`manifest.json`. One level below a root, every subdirectory holding a manifest is a plugin too, so
a repository with several plugins can be dropped in as a whole. The plugin id is `author/name`,
lowercased.

## Manifest

```json
{
    "name": "DesktopPet",
    "author": "deeadly137",
    "version": "1.0.0",
    "description": "A draggable desktop pet.",
    "icon": "pets",
    "api": 1,
    "settings": "settings.qml",
    "entryPoints": [
        { "type": "desktop-widget", "source": "DesktopPet.qml", "properties": { "layer": "top" } }
    ]
}
```

`name`, `author` and `version` are required. `api` is the plugin API version the manifest was
written against; a manifest without it is API 1, and a newer version than the shell implements is
rejected rather than half-loaded. `settings` and `settingsUi` name files relative to the plugin
directory; `icon`, `banner` and `logo` are resolved the same way. Paths may not escape the plugin
directory.

`homepage` (as in PR #1703), `repository` and `license` (an SPDX id such as `GPL-3.0-only`) are
shown on the plugin's Nexus page. `permissions` lists what the plugin uses, from `network`,
`processes`, `files`, `clipboard`, `hyprland`, `audio`, `bluetooth` and `privileged`; it is shown
before install and on the plugin page. It is informational only: every plugin runs with the shell's
own permissions, whatever it declares, so be honest in it.

The plugin browser checks a fetched manifest with the same rules before downloading it (valid
author/name, `api`, `requires`) and refuses an entry whose repository declares a different id than
the index lists. Repositories must be `https://` (absolute local paths are allowed for
development), and an installed plugin may not contain symbolic links that point outside its own
directory. Removing a plugin that is itself a symlink (a linked working copy) only removes the link.

Nexus asks before installing with a dialog naming the plugin and warning that plugins run with the
user's permissions and are not checked by Caelestia. `permissions`, `license` and `homepage` stay
informational manifest fields. A plugin installed from Nexus is offered an update when the index has a higher `version`
than the installed one (`1.0` equals `1.0.0`). Updating clones the new version, validates it the
same way as an install, and only then swaps it in, restoring the installed copy if anything fails;
settings and the enabled state are kept. Bump `version` whenever you publish a change, or users
will not be offered it.

The shell refreshes the index in the background (at start and every 6 hours), so update notices do
not wait for Nexus to be opened. With **Update automatically** on (Nexus → Plugins; `"autoUpdate":
true` in `plugins.json`) updates install by themselves and a toast lists them. Clones ignore the
user's and the system's git config, and a plugin in a subdirectory is fetched with a partial, sparse
clone of just that directory, so updating one plugin from a large repository downloads only its
files.

The index (`plugins/index.json`, schema 2) lists `{id, repo, path}` entries; entries in PR #1703's
listing-manifest shape (`author`, `name`, `repository`, ...) are accepted too. An optional
`featured` list of ids is shown as a banner carousel at the top of Browse.

Nexus → Plugins can be searched (name, author, description, tags) and filtered by category. A
manifest may set `categories` to known ids: `bar`, `desktop`, `dashboard`, `launcher`, `sidebar`,
`utilities` (quick settings), `appearance`, `media`, `productivity`, `gaming`, `fun`, `system`,
`other`. Without it the categories follow the entry point types (a `bar-entry` → Bar, a
`desktop-widget` → Desktop, a `page-extension` → Appearance, only `custom` → System, …).

The plugin's QML files are registered as a module whose URI is the id with `/` replaced by `.`
(`deeadly137/desktoppet` → `deeadly137.desktoppet`), one submodule per subdirectory that holds
types. Files whose base name starts with an uppercase letter become types; everything else is
still loadable as an entry point or through `Qt.createComponent`. JavaScript files are not
supported: their bindings cannot be reloaded, so they are reported as a warning and skipped.

### Entry points

| `type`           | What the shell does with it                                         |
| ---------------- | ------------------------------------------------------------------- |
| `bar-entry`      | Bar item, `properties.name` identifies it                           |
| `bar-popout`     | Popout opened by the bar entry named in `properties.entry`          |
| `status-icon`    | Icon in the bar's status area                                       |
| `quick-toggle`   | Toggle in the utilities drawer                                      |
| `dashboard-tab`  | Tab in the dashboard                                                |
| `sidebar-page`   | Tab in the sidebar, `properties.name` identifies it                  |
| `launcher-provider` | Search results in the launcher, `properties.name` identifies it   |
| `utilities-card` | Card in the utilities drawer, `properties.name` identifies it        |
| `desktop-widget` | Window on the desktop, `properties.layer` is `bottom` or `top`      |
| `page-extension` | Extra controls injected into an existing Nexus page                 |
| `custom`         | Loaded and kept alive, never shown                                  |

`properties` is passed to the loaded object as initial properties before it is completed. It is
also what the shell reads to decide where the entry point belongs (a bar entry's `name`, a
popout's `entry`, a page extension's `page`). A `custom` entry point is instantiated for as long
as the plugin is enabled and is the place for timers, sockets and background work that needs no
place in the UI.

A `page-extension` adds its item to the Nexus page named by `properties.page` (`wallpaper`,
`taskbar`), sorted by `properties.order`. With `properties.subpage` it becomes a sub-page of its own,
opened from a button labelled by `subpageTitle`/`subpageIcon` next to the page's stock sub-page
buttons. On the `wallpaper` page, `subpageButton: "wallpapers"` puts that button next to
Browse/Random on the Wallpapers sub-page instead.

A `desktop-widget` fills a layer window per screen (`properties.layer`: `bottom`, the default,
below windows, or `top`). Its root item may expose `inputMask` (a Quickshell `Region`; without one
the widget is click-through) and `wantsKeyboard` (while `true` the layer takes keyboard focus on
demand, e.g. while text in the widget is edited).

A `sidebar-page` is appended after the stock notifications tab. `properties.name` identifies it,
`properties.title`/`icon` label it and `properties.order` sorts it among other plugin pages. The
page item may declare `property bool available` (default `true`) to hide its tab while the feature
is off, `property bool preferred` to ask for that tab when the sidebar opens, and
`property bool keepAlive` to keep the sidebar loaded while it is hidden (for example while an
answer is still streaming). The host assigns `props`, `screenState`, `popouts` and `utilities`
after the item is loaded, but only to pages that declare them, so declare the ones you use.

A `launcher-provider` is loaded with the launcher and must define
`function query(text: string): var` returning an array of result objects. A result needs a `name`
and may carry `description`/`desc`, `icon`, an `activate(screenState)` function and `keepOpen`
(default `false`, so the launcher closes after activation). An optional `trigger` property
restricts the provider to queries starting with that prefix; a matched trigger sends the remainder
of the query (which may be empty) and shows the results before the stock apps, so Enter runs the
provider. Results from a provider without a trigger are appended after the apps. `limit` caps the
results per query (default 5). The provider is a plain object, not an item, and `properties.name`
identifies it.

A result can have `actions`, an array of `{ icon, run, active, shortcut }` shown as buttons on its row
while it is hovered or selected. `run()` is called on click, or on `shortcut` (`"Ctrl+D"`) for the
selected row, and leaves the launcher open. An `active` one is highlighted and always shown. Shells older
than 2.5.0.r364 ignore `actions`.

Instead of a raw `trigger`, a provider can declare an `action` name (on the object or in the manifest
`properties`). Its trigger is then the launcher's action prefix plus the name (`>clipboard `), the
launcher shows its results instead of the command list once that is typed, and the command list
(`>` alone) shows the action with `actionDescription` and `actionIcon` (falling back to the
manifest `description`/`icon`); choosing it there autocompletes the trigger. Prefer an action: it
follows the user's `launcher.actionPrefix` and is discoverable.

A provider with an `action` or `trigger` can also have a `preview` component and a `footer`
component. `preview` widens the launcher and renders to the right of the provider's results using
its implicit width and at least its implicit height; it must declare `property var result` (set to
the selected result object, or `null`, including any extra fields `query()` put in it) and may
optionally declare `property var screenState`. `footer` renders below the provider's results at the
list's width and may optionally declare `property var screenState`.

A `dashboard-tab` goes after the stock dashboard tabs, sorted by `properties.order` and name, until the user
moves it (see [Slots](#slots)). Its tab
shows `properties.label` (as in PR #1703; `title` is accepted as an alias) and `properties.icon`.

### Slots

A slot is a list where built-in and plugin items live together, in the order the user picks. The only one so
far is `dashboard.tabs` (shells from 2.5.0.r385). With at least one plugin tab enabled, Nexus > Panels >
Dashboard lists all tabs to drag and switch off.

A `dashboard-tab` entry point is in that slot already. A `custom` one joins it with `slot`, the shape used by
[Yamil Jaskolowski's fork](https://gitlab.com/caelestia-debian-build/shell), where slots come from, so the
same plugin works in both:

```json
{
    "type": "custom",
    "source": "Tab.qml",
    "properties": { "slot": "dashboard.tabs", "id": "home", "title": "Home", "icon": "home" }
}
```

The choices are saved in `~/.config/caelestia/slots.json` under `<plugin id>/<id>` (`id`, else `name`), so keep
that stable. A `custom` entry point without a `slot`, or with `"slot": "shell"`, is a service as before; one with
a slot this shell doesn't have is not loaded. `options` is not supported here: use the manifest's `settingsUi`.

A `utilities-card` is appended to the utilities drawer below the stock cards, sorted by
`properties.order` and name. The item gets `props`, `screenState` and `popouts` injected when it
declares them. Set its own `visible` to `false` when it has nothing to show; an invisible card is
left out of the column. `properties.name` identifies it.

A `bar-entry` may declare `bar`, `screen`, `screenState` and `popouts`; the host injects them after
loading. This is what a dock needs: `bar.isHorizontal`, `bar.width`/`bar.height` for its layout, and
`bar.popouts` to open its hover/context popouts. A `bar-popout` may declare `popouts` and `screen`
for the same reason. The popout names `dockhover` and `dockcontext` are reserved for dock use: a
bar entry sets `popouts.dockModel` to the item it wants shown and then opens one of them, and the
popout reads `popouts.dockModel`. Dock popouts do not push the notifications or sidebar panels
aside, so a dock can overlay them.

A `bar-entry` can also define `handleHover(relPos, isHorizontal)`. When present, the bar calls it on
pointer moves over the entry instead of toggling a same-named popout, so a multi-icon entry can map
the position to its own items and drive `popouts` itself. `relPos` is measured along the bar's
layout axis from the entry's leading edge.

A plugin can draw over the whole drawer window (one per screen) without creating its own layer-shell
window. From a `custom` entry point, inject a component into the `drawers.overlay` slot:

```qml
Hooks.inject("drawers.overlay", owner, overlayComponent, {}, 0)
```

The host instantiates the component inside the screen's drawer window, filling it at `z: 10000`, so
it shares the scene with the bar and can dim or highlight anything in it. The component must declare
`screen` and `screenState`; any other properties passed to `inject()` must be declared too. It owns
its visibility and input handling: put a `MouseArea` in it if it should block clicks. While it
blocks input, also keep the drawers open with `Hooks.setValue("drawers.holdOpen", owner, true)` and
register `Hooks.setValue("drawers.overlayInput", owner, true)`, clearing both in `onUnload()`. The
first stops the pointer leaving the panels from closing the dashboard, utilities and sidebar behind
the overlay; the second makes the drawer window's input mask cover the whole screen, otherwise clicks
outside the bar and panel regions fall through to the windows underneath.

Entry points may declare `required property SettingsObject settings`; the loader injects the
plugin's settings object when the property exists. The object may also define
`function onUnload(): void {}`, which is called before it is destroyed on a reload, on disable and
on shell shutdown. Use it to close sockets and unhook whatever the object registered elsewhere.

Two more hook points a `custom` entry point can use:

- `drawers.wantsKeyboard` is a function hook `state => bool`. The drawer window takes keyboard focus
  while **any** registered provider returns true (the shell asks every provider through
  `Hooks.any()`), so a sidebar page and a dashboard tab can each ask for their own drawer.
- `launcher.action.<mode>` is a value hook holding a provider's action name (`clipboard`, `emoji`).
  The shell's `launcher` IPC target opens the launcher on it with the user's action prefix:
  `qs -c caelestia ipc call launcher openClipboard` / `openEmoji` use the `clipboard` / `emoji`
  modes (`>clipboard `), and `open <text>` opens with any text. This is what the MiDnight CLI's
  `caelestia clipboard` and `caelestia emoji -p` call.

- Nexus can be opened on a specific page: `WindowFactory.create(parent, props, page)` takes a
  PageRegistry id (`wallpaper`, `network`, `devices`, `audio`, `updates`, `plugins`, `panels`,
  `apps`, `services`, `language`, `about`), and `qs -c caelestia ipc call nexus openPage <id>`
  does the same from a terminal.

- `session.replaced` is a value hook. While any plugin sets it to true, the stock session menu
  stays closed and takes no space, and its dimmed backdrop is skipped, so a plugin can draw its
  own session menu from a `drawers.overlay` component (open while `screenState.session` is true).

Shell state plugins can read from `qs.services.ShellState`: `sessionLocked` is true while the
shell's lock screen is up (another locker such as hyprlock is not seen), and
`launcherInitialSearch` is one-shot text for the next launcher open.

A plugin's entry points share state through a value hook: the long-lived `custom` entry point
publishes itself (`Hooks.setValue("<area>.state", owner, root)`) and tabs, pages and the
`settingsUi` page read it with `Hooks.value("<area>.state", null)`. Because the object belongs to
the entry point, disabling the plugin stops it, unlike a `pragma Singleton`, which lives until
the shell restarts.

## Settings

`settings.qml` must be a `SettingsObject` root. It is instantiated by the shell, never declared a
singleton, and handed to entry points through the `settings` property. Rows on the generated
settings page come from `SettingMeta` attached objects inside it.

A `SettingsObject`-rooted file cannot use `Component.onCompleted` or `Component.onDestruction`:
attached objects do not exist on a plain `QObject` root, and the file then fails to load, which
leaves every entry point that requires `settings` reading a null object. Do initialization in the
property declarations instead.

Settings values live in `~/.config/caelestia/plugins.json` under `settings.<id>`, so they survive
reinstalling and disabling the plugin.

### Custom settings page

`settingsUi` names a QML file that replaces the generated rows on the plugin's Nexus page. The
Enabled switch, Problems, Details and Remove sections stay around it.

```qml
import QtQuick
import QtQuick.Layouts
import Caelestia.Plugins
import author.name // the plugin's own types, as in any entry point

ColumnLayout {
    required property SettingsObject settings // the same object the entry points get
    property var plugin: null                 // optional: the plugin's manifest
    property var nState: null                 // optional: Nexus state, to open sub-pages
}
```

The page is loaded like an entry point, so it gets the same settings injection, hot reload and
error reporting, and it is sized from its `implicitHeight` to the page width. Write settings
directly (`settings.count = 4`); they are saved and every entry point sees the change.

The page belongs to the plugin's QML module, which only exists while the plugin is enabled. A
disabled plugin shows the generated rows with a note to enable it. If the page fails to load, the
generated rows are shown instead and the error is listed under Problems, so keep `SettingMeta`
on the important settings as a fallback.

### Replacing another plugin

A plugin that takes over from another one (a split, or a rename) can bring its saved settings along:

```json
"migrateSettingsFrom": [
    { "id": "author/oldplugin", "keys": ["apiKey", "theme"] },
    { "id": "author/other", "keys": { "filters.sort": "search.sort" } }
]
```

`keys` is either a list of paths kept as they are, or a map from the old path to the new one (dotted
paths reach into groups). The shell applies it once, when it first discovers the plugin and only
while the plugin has no saved settings of its own: values are copied, the old plugin's settings are
left in place, and when two sources provide the same path the earlier one wins.

## Hot reload

Every plugin has a *generation*, a counter bumped whenever something it exposes changes. All
plugin URLs are absolute and carry it as a query parameter (`file:///…/W.qml?gen=7`). A URL is
never stored: it is derived at the moment it is needed, so bumping the generation and notifying
every live loader repoints all of them onto the new files in one synchronous fan-out. The engine
therefore compiles the file again instead of returning the unit it cached for the previous one.

What a pass does:

- Discovery stats every plugin directory. Manifests are only reparsed when the plugin is part of
  the pass, so an edit to one plugin does not reparse the others.
- Every `.qml` file has an mtime/size/hash stamp. A file whose mtime and size both match, and whose
  import context (module URI, sibling type names, other plugins' root URIs) is unchanged, is served
  from the stamp: no read, no hash, no import check. Names the watcher reported are always read
  again, because two saves inside one millisecond can produce the same mtime and size with
  different content.
- The module fingerprint covers every file's hash, the file set and every directory's URI. Only a
  plugin whose fingerprint moved gets a new generation, and the registry is updated before any
  loader is notified.
- The watch set is diffed against the watcher's current one, so passes do not drop and recreate OS
  level watches.

The watcher coalesces a burst of events (one save can touch the file, its directory and a temp
file) into a single pass after 200 ms. A file change rescans only its owning plugin; a change to
`plugins.json` takes the config path; a change under a search root is a discovery event.

Reloading is invisible where it can be:

- Visual entry points are compiled asynchronously while the current object stays live. When the
  replacement has finished compiling it is created on the GUI thread, the old object's
  `onUnload()` runs and only then is it destroyed. A failed compile leaves the last working version
  on screen and reports the error on the plugin, which Nexus shows in its Problems list.
- `custom` entry points are unloaded first, because two live copies of a background service would
  both run their timers, hooks and IPC targets even for a moment.
- A compile that lands after the plugin has moved on to a newer generation is thrown away and
  redone, so no object ever mixes imports from one generation with a URL from another.

Settings objects follow the objects that read them. A reload only rebuilds the settings object when
`settings.qml` itself changed; when it does, the old object is retired but stays alive until the
last entry point that had it injected is destroyed, so no live binding ever sees a null or freed
settings object. Nothing is freed on a timer.

Explicit reloads (`reloadPlugin(id)`) do not trust stamps: they re-read the plugin's files and give
it a new generation regardless of the fingerprint.

## What Qt cannot undo

The QML engine has no API to unregister a type. Once `deeadly137.desktoppet.ShimejiSprite` has
been registered, that name keeps resolving to the file URL it was registered with for the rest of
the process, no matter what happens to the plugin afterwards.

Consequences:

- Editing a file in place is fine: a new generation re-registers the same names against new URLs.
- Removing or renaming a file is not. The old name stays resolvable and points at a file that no
  longer exists, so QML that imports it fails to compile. The runtime detects the shrunk type set
  and reports it on the plugin, but the only fix is restarting the shell.
- Reinstalling a plugin with the same id and a different set of files therefore needs a shell
  restart. Reinstalling a plugin whose file set is unchanged does not; keeping the install
  directory stable (`~/.local/share/caelestia/plugins/<author>-<name>`) is what makes the URLs the
  same.
- Renaming a plugin renames its module too. Old imports keep resolving to the previous module and
  are reported as a warning; they work again after a restart, once the old names are gone.

Removing a plugin and its registration is deliberately not attempted: there is no way to take the
registration back, and pretending otherwise would leave silently dangling imports.
