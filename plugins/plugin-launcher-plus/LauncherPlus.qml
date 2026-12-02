// Launcher+ adds a hide/show button to every app row in the launcher and filters hidden apps out
// of the list. Hidden apps are this plugin's `hiddenApps` setting, so disabling the plugin shows
// them all again.
pragma ComponentBehavior: Bound

import QtQuick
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
