// Launcher+ adds a hide/show button to every app row in the launcher and filters hidden apps out
// of the list. Hidden apps are this plugin's `hiddenApps` setting, so disabling the plugin shows
// them all again.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import Caelestia.Config
import Caelestia.Plugins
import qs.services
import deeadly137.launcherplus

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/launcherplus"
    readonly property var hiddenApps: Array.isArray(root.settings.hiddenApps) ? root.settings.hiddenApps : []

    // Injected into every launcher app row; the host fills in `entry` and `screenState`.
    readonly property Component hideButton: Component {
        LauncherHideButton {}
    }

    // A newly hidden app has to leave the list at once, so the hook consumers re-evaluate.
    readonly property Connections settingsWatch: Connections {
        function onChanged(): void {
            Hooks.bump();
        }

        target: root.settings
    }

    // Hyprland global shortcuts, for binds like `hl.dsp.global("caelestia-plugins:clipboard")`. They
    // skip the CLI, and the app id is not the shell's own so upstream can't take the same name.
    // qmllint disable unresolved-type
    readonly property GlobalShortcut clipboardShortcut: GlobalShortcut {
        // qmllint enable unresolved-type
        appid: "caelestia-plugins"
        name: "clipboard"
        description: "Open the clipboard history in the launcher"
        onPressed: root.openMode("clipboard")
    }

    // qmllint disable unresolved-type
    readonly property GlobalShortcut emojiShortcut: GlobalShortcut {
        // qmllint enable unresolved-type
        appid: "caelestia-plugins"
        name: "emoji"
        description: "Open the emoji picker in the launcher"
        onPressed: root.openMode("emoji")
    }

    // `mode` is one of the actions the clipboard and emoji stores publish
    function openMode(mode: string): void {
        const action = Hooks.value(`launcher.action.${mode}`, "");
        const state = ShellState.forActive();
        if (!action || !state || Hypr.hasFullscreenWindow(Hypr.focusedMonitor))
            return;
        ShellState.launcherInitialSearch = `${GlobalConfig.launcher.actionPrefix}${action} `;
        state.launcher = true;
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/launcherplus");
    }

    Component.onCompleted: {
        Hooks.setFunction("launcher.appVisible", root.owner, entry => !entry || !root.hiddenApps.includes(entry.id));
        Hooks.inject("launcher.itemActions", root.owner, root.hideButton, {
            settings: root.settings
        });
    }
}
