// WallFinder's wallpaper service:
//
//   wallpapers.categories / grouped / categoryFor   folder tabs in the launcher's wallpaper picker:
//       "Main" is the wallpaper directory itself, each first-level subdirectory is a tab, and
//       Wallpaper Engine workshop content (steam app 431960) gets its own tab
//   wallpapers.paused   pauses video and animated wallpapers while a fullscreen window is visible
//
// Everything is unregistered in `onUnload()`, so disabling the plugin leaves the stock picker.
pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Plugins
import qs.services
import qs.utils

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/wallfinder"

    // Video/animated wallpaper pause while a fullscreen window is visible. The shell keeps the
    // user's own playback toggle; this only masks playback through the `wallpapers.paused` hook.
    readonly property bool fullscreenActive: {
        const monitors = Hypr.monitors?.values ?? [];
        for (const monitor of monitors) {
            if (monitor?.activeWorkspace?.lastIpcObject?.hasfullscreen)
                return true;

            // A fullscreen game/video can also live on a visible special workspace
            const special = monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
            if (special.length > 0) {
                const workspace = Hypr.workspaces?.values?.find(candidate => candidate.name === special);
                if (workspace?.lastIpcObject?.hasfullscreen)
                    return true;
            }
        }

        return false;
    }
    readonly property bool videoPaused: root.fullscreenActive && (root.settings.live?.pauseOnFullscreen ?? true) === true

    function categoryFor(w: var): string {
        if (!w)
            return "";

        const parentDir = String(w.parentDir ?? "");
        if (parentDir.includes("steamapps/workshop/content/431960"))
            return "Wallpaper Engine";

        let category = parentDir.slice(LibConfig.wallpapersDir.length + 1);
        if (category.includes("/"))
            category = category.slice(0, category.indexOf("/"));
        return category;
    }

    // "Main" is the top-level wallpaper directory, every first-level subdirectory is a group, and
    // Wallpaper Engine workshop content is grouped separately, matching MiDnight.
    function categories(list: var): var {
        const baseDir = LibConfig.wallpapersDir;
        const cats = [];

        for (const w of list) {
            const parentDir = String(w.parentDir ?? "");
            let category;
            if (parentDir.includes("steamapps/workshop/content/431960")) {
                category = "Wallpaper Engine";
            } else if (parentDir === baseDir) {
                continue;
            } else {
                category = parentDir.slice(baseDir.length + 1);
                if (category.includes("/"))
                    category = category.slice(0, category.indexOf("/"));
            }

            if (!cats.includes(category))
                cats.push(category);
        }

        return ["Main"].concat(cats.sort());
    }

    function grouped(list: var): var {
        const baseDir = LibConfig.wallpapersDir;
        const groups = {
            "Main": []
        };

        for (const w of list) {
            const parentDir = String(w.parentDir ?? "");
            let category;
            if (parentDir.includes("steamapps/workshop/content/431960")) {
                category = "Wallpaper Engine";
            } else if (parentDir === baseDir) {
                category = "Main";
            } else {
                category = parentDir.slice(baseDir.length + 1);
                if (category.includes("/"))
                    category = category.slice(0, category.indexOf("/"));
            }

            if (!groups[category])
                groups[category] = [];
            groups[category].push(w);
        }

        return groups;
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/wallfinder");
    }

    onVideoPausedChanged: Hooks.setValue("wallpapers.paused", root.owner, root.videoPaused)

    Component.onCompleted: {
        Hooks.setValue("wallpapers.paused", root.owner, root.videoPaused);
        Hooks.setFunction("wallpapers.categories", root.owner, list => root.categories(list));
        Hooks.setFunction("wallpapers.grouped", root.owner, list => root.grouped(list));
        Hooks.setFunction("wallpapers.categoryFor", root.owner, w => root.categoryFor(w));
    }
}
