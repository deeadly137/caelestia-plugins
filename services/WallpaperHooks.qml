pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Models
import Caelestia.Scheme
import Caelestia.State
import qs.services

// Plugin hooks around the wallpaper. Upstream keeps the wallpaper itself in the C++ `Wallpapers`
// singleton (Caelestia.Scheme); this fork adds playback masking, external wallpaper providers and
// folder grouping on top of it, all driven by plugins.
Singleton {
    id: root

    // The user's own "Play wallpaper" toggle stays authoritative. A plugin may mask playback (for
    // example while a fullscreen window is visible) through the `wallpapers.paused` hook; removing
    // the plugin restores normal playback without touching the toggle.
    readonly property bool pausedByPlugin: Hooks.value("wallpapers.paused", false) === true
    readonly property bool playing: PersistentState.wallpaperPlaying && !root.pausedByPlugin

    // A plugin can draw the wallpaper outside the shell (for example a Wallpaper Engine process on
    // the background layer). While a provider is registered, the shell's background window goes
    // transparent so the external surface shows through. The value is the owning plugin id; a
    // provider must only clear it when it still owns it.
    property string externalProvider
    readonly property bool externalActive: root.externalProvider !== ""

    // Wallpaper folders exposed by the launcher's wallpaper picker. The stock shell does not group
    // wallpapers; a plugin can supply a grouping through the `wallpapers.*` hooks. Empty categories
    // means the picker shows every wallpaper in a single list.
    readonly property var categories: Hooks.call("wallpapers.categories", [Wallpapers.model.entries]) ?? []
    readonly property var grouped: Hooks.call("wallpapers.grouped", [Wallpapers.model.entries]) ?? ({})

    function categoryFor(w: FileSystemEntry): string {
        const hooked = Hooks.call("wallpapers.categoryFor", [w]);
        if (hooked !== undefined && hooked !== null)
            return hooked;
        return Wallpapers.categoryFor(w);
    }
}
