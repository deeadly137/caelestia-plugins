pragma ComponentBehavior: Bound

import QtQuick
import Caelestia
import Caelestia.Plugins
import qs.components.misc
import qs.services

// Hosts `custom` entry points: objects that live for as long as their plugin is enabled and need
// no place in the visual shell (timers, sockets, polling, background sync). Items work too, they
// are just never shown. Use `layer`/`inputMask` desktop widgets for anything that has to appear.
//
// A loaded object may define `function onUnload(): void { ... }`; EntryPointLoader calls it before
// the object is destroyed on a reload, on disable, or on shell shutdown.
//
// Entry points with a `slot` are drawn by that slot instead, see Slots.
Item {
    id: root

    // On a fresh install Welcome is enabled by default (Plugins::loadConfig) but not installed.
    // Only then do we fetch the index and install it like any other plugin, so a new user is
    // actually greeted on the first start. Existing configs never hit this path, and no other
    // plugin is auto-installed.
    readonly property bool welcomeMissing: {
        CUtils.dependency(Plugins.entryPointsRevision);
        return Plugins.enabled.includes("deeadly137/welcome") && !Array.from(Plugins.plugins).some(p => p.id === "deeadly137/welcome");
    }

    visible: false
    width: 0
    height: 0

    Loader {
        active: root.welcomeMissing
        sourceComponent: FirstRunWelcome {}
    }

    // Keyed, so enabling or disabling one plugin does not restart every other plugin's services.
    Repeater {
        model: EntryPointModel {
            entryPoints: Array.from(Plugins.entryPoints(EntryPointType.Custom)).filter(entry => !Slots.isSlotted(entry))
        }

        delegate: EntryPointLoader {
            required property var modelData

            entryPoint: modelData.entryPoint
        }
    }
}
