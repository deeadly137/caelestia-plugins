pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.services

// Bar status icon. Dimmed while stopped; a dot shows an exit node in use (primary) or something
// that needs attention (error: logged out, waiting for approval, an error).
Item {
    id: root

    required property SettingsObject settings
    readonly property var ts: Hooks.value("tailscale.state", null)
    readonly property bool attention: !!ts && (ts.needsLogin || ts.needsApproval || ts.error.length > 0)
    readonly property bool present: !!ts && ts.available && ts.loaded && !(root.settings.hideWhenStopped && !ts.running && !attention)

    visible: present
    implicitWidth: present ? icon.implicitWidth : 0
    implicitHeight: present ? icon.implicitHeight : 0

    MaterialIcon {
        id: icon

        anchors.centerIn: parent
        animate: true
        text: root.ts?.running ? "vpn_lock" : "vpn_key_off"
        color: Colours.palette.secondary
        opacity: root.ts?.running ? 1 : 0.5
    }

    StyledRect {
        anchors.right: icon.right
        anchors.bottom: icon.bottom
        anchors.margins: -1
        visible: root.attention || !!root.ts?.exitNode
        implicitWidth: 6
        implicitHeight: 6
        radius: Tokens.rounding.full
        color: root.attention ? Colours.palette.error : Colours.palette.primary
    }
}
