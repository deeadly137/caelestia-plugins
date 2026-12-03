// Port of midnight-shell's game mode extras. Core caelestia already owns game mode itself
// (`RuntimeState.gameMode`, the `utilities.gameMode.options` Hyprland overrides, toasts and the
// `gameMode` IPC target); this plugin adds what midnight had on top:
//
// - turning game mode on while a window whose class matches the game list is open, and off again
//   when the last one closes (only if this plugin was the one that turned it on, so a manual
//   toggle is never undone);
// - forcing every window opaque while game mode is on. Core restores Hyprland with `reload` when
//   game mode ends, which also drops the rule.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import Caelestia.Plugins
import Caelestia.State
import qs.services
import qs.utils

QtObject {
    id: root

    required property SettingsObject settings

    // True while game mode is on because this plugin turned it on.
    property bool owned: false
    property string matchedClass: ""
    property bool pendingClasses: false
    property int retries: 0

    readonly property bool autoEnable: root.settings?.autoEnable ?? true
    readonly property var patterns: String(root.settings?.gameClasses ?? "").split(",").map(s => s.trim()).filter(s => s.length > 0)
    readonly property bool opaqueWindows: root.settings?.opaqueWindows ?? true

    // Window classes are filled in asynchronously after a window opens, so events are coalesced.
    readonly property Timer evaluateTimer: Timer {
        interval: 300
        onTriggered: root.evaluate()
    }

    readonly property Connections toplevels: Connections {
        function onValuesChanged(): void {
            root.evaluateTimer.restart();
        }

        target: Hyprland.toplevels
    }

    readonly property Connections state: Connections {
        function onGameModeChanged(): void {
            if (!RuntimeState.gameMode)
                root.owned = false;
            else
                root.applyOpaque();
        }

        target: RuntimeState
    }

    readonly property Connections hypr: Connections {
        function onConfigReloaded(): void {
            if (RuntimeState.gameMode)
                root.applyOpaque();
        }

        target: Hypr
    }

    // Returns the first matching class, or "" (with `pendingClasses` set when some window has no
    // class yet: Hyprland fills `lastIpcObject` in after the open event).
    function findGame(): string {
        root.pendingClasses = false;
        if (root.patterns.length === 0)
            return "";
        for (const toplevel of Hyprland.toplevels.values) {
            const ipc = toplevel.lastIpcObject;
            const cls = ipc?.class || ipc?.initialClass || toplevel.wayland?.appId || "";
            if (!cls)
                root.pendingClasses = true;
            else if (Strings.testRegexList(root.patterns, cls))
                return cls;
        }
        return "";
    }

    function evaluate(): void {
        const game = root.autoEnable ? root.findGame() : "";
        root.matchedClass = game;

        if (game && !RuntimeState.gameMode) {
            root.owned = true;
            RuntimeState.gameMode = true;
        } else if (!game && root.owned) {
            root.owned = false;
            RuntimeState.gameMode = false;
        }

        if (!game && root.pendingClasses && root.retries < 10) {
            root.retries++;
            root.evaluateTimer.restart();
        } else {
            root.retries = 0;
        }
    }

    function applyOpaque(): void {
        if (!root.opaqueWindows)
            return;
        Hypr.extras.batchMessage([Hyprland.usingLua ? "eval hl.window_rule({ match = { class = \".*\" }, opaque = true })" : "keyword windowrulev2 opaque, class:.*"]);
    }

    onAutoEnableChanged: evaluateTimer.restart()
    onPatternsChanged: evaluateTimer.restart()
    onOpaqueWindowsChanged: {
        if (RuntimeState.gameMode && root.opaqueWindows)
            root.applyOpaque();
    }

    Component.onCompleted: {
        if (RuntimeState.gameMode)
            root.applyOpaque();
        root.evaluateTimer.restart();
    }
}
