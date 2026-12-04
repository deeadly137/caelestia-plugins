import QtQuick
import Quickshell
import Caelestia
import Caelestia.Plugins
import qs.services

// Keeps the plugin list current without Nexus being open, so update notices (Welcome, the Updates
// filter in Nexus → Plugins) show up on their own, and installs plugin updates by themselves when
// "Update automatically" is on (`Plugins.autoUpdate`). Only Nexus-installed plugins are updated;
// a linked or hand-copied plugin belongs to its owner (see PluginList.updateFor).
Scope {
    id: root

    // Set while a batch this daemon started is running, so its result is announced once
    property bool updating: false

    function updatesAvailable(): var {
        return Array.from(Plugins.plugins).map(plugin => PluginList.updateFor(plugin)).filter(update => update !== null);
    }

    function installUpdates(): void {
        if (!Plugins.autoUpdate || root.updating || Plugins.installing || PluginList.batchInstalling)
            return;
        const updates = root.updatesAvailable();
        if (updates.length === 0)
            return;
        root.updating = true;
        PluginList.updateAll(updates, true);
    }

    // PluginList fetches the index when it is first used, which is now; afterwards every 6 hours
    Timer {
        interval: 6 * 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: PluginList.refreshIfStale(60 * 60 * 1000)
    }

    Connections {
        function onLoadingChanged(): void {
            if (!PluginList.loading && PluginList.error.length === 0)
                root.installUpdates();
        }

        function onBatchFinished(installed: int, failures: var): void {
            if (!root.updating)
                return;
            root.updating = false;
            if (failures.length > 0)
                Toaster.toast(qsTr("Some plugin updates failed"), failures.join("\n"), "error");
            else if (installed > 0)
                Toaster.toast(qsTr("Plugins updated"), qsTr("%n plugin(s) updated automatically", "", installed), "update");
        }

        target: PluginList
    }

    // Turning it on applies what is already known to be newer
    Connections {
        function onAutoUpdateChanged(): void {
            root.installUpdates();
        }

        target: Plugins
    }
}
