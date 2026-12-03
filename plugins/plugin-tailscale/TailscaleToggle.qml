pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.services

// Quick toggle: connects or disconnects Tailscale.
IconButton {
    id: root

    readonly property var ts: Hooks.value("tailscale.state", null)

    fillWidth: true
    shapeMorph: true
    isToggle: true
    isRound: true
    checked: root.ts?.running ?? false
    disabled: !root.ts?.available || root.ts?.busy || root.ts?.needsLogin
    icon: root.ts?.running ? "vpn_lock" : "vpn_key_off"

    onClicked: root.ts?.toggle()
}
