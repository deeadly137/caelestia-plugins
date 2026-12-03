pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.services

// Quick toggle: cycles off → no sleep → no lock or sleep.
IconButton {
    id: root

    readonly property var service: Hooks.value("keepawake.service", null)
    readonly property int mode: root.service?.mode ?? 0

    fillWidth: true
    shapeMorph: true
    isToggle: true
    isRound: true
    checked: root.mode !== 0
    disabled: !root.service
    icon: root.mode === 2 ? "lock_clock" : "coffee"

    onClicked: root.service?.cycle()
}
