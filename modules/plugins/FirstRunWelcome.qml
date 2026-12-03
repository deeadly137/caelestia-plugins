import QtQuick
import Caelestia.Plugins
import qs.services

// On a fresh install Welcome is enabled by default (Plugins::loadConfig) but not installed.
// Only then do we fetch the index and install it like any other plugin, so a new user is
// actually greeted on the first start. Existing configs never hit this path, and no other
// plugin is auto-installed.
QtObject {
    id: firstRun

    property bool tried: false

    readonly property Connections watch: Connections {
        function onLoadingChanged(): void {
            firstRun.maybeInstall();
        }

        target: PluginList
    }

    function maybeInstall(): void {
        if (firstRun.tried || PluginList.loading || Plugins.installing)
            return;
        const entry = Array.from(PluginList.plugins).find(e => e.listedId === "deeadly137/welcome");
        if (!entry)
            return;
        firstRun.tried = true;
        Plugins.installPlugin(entry.repo, entry.path ?? "", "deeadly137/welcome");
    }

    Component.onCompleted: firstRun.maybeInstall()
}
