pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.services

// The "dashboard.tabs" slot: the built-in tabs and the plugin ones, in the user's order. The dashboard
// draws the enabled ones and Nexus edits them.
Singleton {
    id: root

    readonly property string slot: "dashboard.tabs"
    readonly property var switches: ({
            dashboard: "showDashboard",
            media: "showMedia",
            performance: "showPerformance",
            weather: "showWeather"
        })

    // For Nexus, which edits the global config
    readonly property var items: root.itemsFor(GlobalConfig.dashboard)
    readonly property bool hasPluginItems: root.items.some(item => !item.builtin)

    // `config` has the switches of the built-in tabs: `Config.dashboard` for a screen's own
    function itemsFor(config: var): var {
        return Slots.items(root.slot, [
            {
                id: "dashboard",
                icon: "dashboard",
                title: Tr.tr("Dashboard"),
                enabled: config.showDashboard
            },
            {
                id: "media",
                icon: "queue_music",
                title: Tr.tr("Media"),
                enabled: config.showMedia
            },
            {
                id: "performance",
                icon: "speed",
                title: Tr.tr("Performance"),
                enabled: config.showPerformance
            },
            {
                id: "weather",
                icon: "cloud",
                title: Tr.tr("Weather"),
                enabled: config.showWeather
            }
        ]);
    }

    function move(from: int, to: int): void {
        Slots.move(root.slot, root.items, from, to);
    }

    function setEnabled(index: int, enabled: bool): void {
        const item = root.items[index];
        if (item.builtin)
            GlobalConfig.dashboard[root.switches[item.id]] = enabled;
        else
            Slots.setEnabled(root.slot, root.items, index, enabled);
    }
}
