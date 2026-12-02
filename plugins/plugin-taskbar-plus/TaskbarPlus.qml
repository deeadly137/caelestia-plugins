// Bar placement for Taskbar+. `bar.position` is the edge the shell's bar sits on, read through
// `Hooks.barPosition(Config)` everywhere in the shell; `bar.setPosition` is what the Position row
// at the top of Nexus → Panels → Taskbar calls. The choice is this plugin's `barPosition` setting,
// so disabling the plugin returns the bar to the shell's own edge.
import QtQuick
import Caelestia.Plugins
import qs.services

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/taskbarplus"
    readonly property var sides: ["left", "right", "top", "bottom"]

    readonly property Connections settingsWatch: Connections {
        function onChanged(): void {
            root.syncPosition();
        }

        target: root.settings
    }

    function syncPosition(): void {
        const position = String(root.settings.barPosition ?? "");
        if (root.sides.includes(position))
            Hooks.setValue("bar.position", root.owner, position);
        else
            Hooks.clearValue("bar.position", root.owner);
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/taskbarplus");
    }

    Component.onCompleted: {
        root.syncPosition();
        Hooks.setFunction("bar.setPosition", root.owner, side => {
            const position = String(side ?? "");
            if (!root.sides.includes(position))
                return false;
            root.settings.barPosition = position;
            return true;
        });
    }
}
