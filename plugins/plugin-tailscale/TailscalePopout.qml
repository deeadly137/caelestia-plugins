pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Plugins
import qs.components
import qs.components.controls
import qs.services

// Bar popout for the Tailscale status icon: connection switch, this device, exit node, devices,
// network settings and accounts.
ColumnLayout {
    id: root

    required property SettingsObject settings
    property var popouts: null
    property var screen: null

    readonly property var ts: Hooks.value("tailscale.state", null)
    readonly property bool canChange: !!ts && ts.loaded && !ts.busy
    readonly property var shownPeers: (ts?.peers ?? []).filter(p => root.settings.showOffline || p.online)
    property bool counted: false
    property bool exitPicker: false

    // While open, the status refreshes every few seconds
    function watch(on: bool): void {
        if (!root.ts || on === root.counted)
            return;
        root.counted = on;
        root.ts.watchers = Math.max(0, root.ts.watchers + (on ? 1 : -1));
        if (on) {
            root.ts.refresh();
            root.ts.loadAccounts();
        }
    }

    function osIcon(os: string): string {
        switch (os.toLowerCase()) {
        case "windows":
            return "desktop_windows";
        case "macos":
            return "laptop_mac";
        case "ios":
            return "phone_iphone";
        case "android":
            return "phone_android";
        case "linux":
            return "computer";
        default:
            return "devices";
        }
    }

    width: 340
    spacing: Tokens.spacing.small

    onVisibleChanged: root.watch(visible)
    Component.onCompleted: root.watch(visible)
    Component.onDestruction: root.watch(false)

    // Header: title and the connection switch
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.padding.medium
        Layout.rightMargin: Tokens.padding.extraSmall
        spacing: Tokens.spacing.medium

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                text: qsTr("Tailscale")
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
            }

            StyledText {
                Layout.fillWidth: true
                text: root.ts?.tailnet ? `${root.ts.stateLabel} · ${root.ts.tailnet}` : (root.ts?.stateLabel ?? "")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }

        CircularIndicator {
            implicitWidth: 20
            implicitHeight: 20
            running: root.ts?.busy ?? false
            visible: running
        }

        StyledSwitch {
            checked: root.ts?.running ?? false
            enabled: root.canChange && !root.ts.needsLogin
            onToggled: root.ts.setRunning(checked)
        }
    }

    // Problems and what to do about them
    StyledText {
        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        visible: (root.ts?.error ?? "").length > 0
        text: root.ts?.error ?? ""
        color: Colours.palette.m3error
        font: Tokens.font.body.small
        wrapMode: Text.WordWrap
    }

    IconTextButton {
        Layout.fillWidth: true
        visible: root.ts?.needsOperator ?? false
        inactiveColour: Colours.palette.m3primaryContainer
        inactiveOnColour: Colours.palette.m3onPrimaryContainer
        verticalPadding: Tokens.padding.extraSmall
        icon: "admin_panel_settings"
        text: qsTr("Allow control (asks for your password)")
        disabled: !root.canChange
        onClicked: root.ts.allowControl()
    }

    IconTextButton {
        Layout.fillWidth: true
        visible: root.ts?.needsLogin ?? false
        inactiveColour: Colours.palette.m3primaryContainer
        inactiveOnColour: Colours.palette.m3onPrimaryContainer
        verticalPadding: Tokens.padding.extraSmall
        icon: "login"
        text: qsTr("Log in")
        onClicked: root.ts.login()
    }

    // This device
    Item {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        visible: !!root.ts?.thisDevice && !root.ts.needsLogin
        implicitHeight: deviceRow.implicitHeight

        StateLayer {
            radius: Tokens.rounding.small
            onClicked: root.ts.copy(root.ts.thisDevice.ip)
        }

        RowLayout {
            id: deviceRow

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Tokens.spacing.small

            MaterialIcon {
                text: root.osIcon(root.ts?.thisDevice?.os ?? "")
                color: Colours.palette.m3primary
            }

            StyledText {
                Layout.fillWidth: true
                text: qsTr("This device: %1").arg(root.ts?.thisDevice?.name ?? "")
                elide: Text.ElideRight
            }

            StyledText {
                text: root.ts?.thisDevice?.ip ?? ""
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }

            MaterialIcon {
                text: "content_copy"
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.small
            }
        }
    }

    // Exit node
    SectionLabel {
        visible: root.ts?.running ?? false
        text: qsTr("Exit node")
    }

    Item {
        Layout.fillWidth: true
        visible: root.ts?.running ?? false
        implicitHeight: exitRow.implicitHeight

        StateLayer {
            radius: Tokens.rounding.small
            disabled: (root.ts?.exitNodeOptions.length ?? 0) === 0
            onClicked: root.exitPicker = !root.exitPicker
        }

        RowLayout {
            id: exitRow

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Tokens.spacing.small

            MaterialIcon {
                text: root.ts?.exitNode ? "public" : "public_off"
                color: root.ts?.exitNode ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.fillWidth: true
                text: root.ts?.exitNode ? root.ts.exitNode.name : (root.ts?.exitNodeOptions.length ? qsTr("None") : qsTr("No exit nodes in this tailnet"))
                elide: Text.ElideRight
            }

            MaterialIcon {
                visible: (root.ts?.exitNodeOptions.length ?? 0) > 0
                text: root.exitPicker ? "expand_less" : "expand_more"
                color: Colours.palette.m3onSurfaceVariant
            }
        }
    }

    Repeater {
        model: root.exitPicker && root.ts?.running ? [null, ...root.ts.exitNodeOptions] : []

        Item {
            id: option

            required property var modelData
            readonly property bool current: modelData ? modelData.isExitNode : !root.ts.exitNode

            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.large
            implicitHeight: optionRow.implicitHeight

            StateLayer {
                radius: Tokens.rounding.small
                disabled: !root.canChange || option.current || (option.modelData && !option.modelData.online)
                onClicked: {
                    root.ts.setExitNode(option.modelData?.ip ?? "");
                    root.exitPicker = false;
                }
            }

            RowLayout {
                id: optionRow

                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Tokens.spacing.small
                opacity: !option.modelData || option.modelData.online ? 1 : 0.5

                MaterialIcon {
                    text: option.current ? "radio_button_checked" : "radio_button_unchecked"
                    color: option.current ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                }

                StyledText {
                    Layout.fillWidth: true
                    text: option.modelData ? option.modelData.name : qsTr("None")
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: !!option.modelData && !option.modelData.online
                    text: qsTr("offline")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }
            }
        }
    }

    Toggle {
        visible: !!root.ts?.exitNode
        label: qsTr("Allow local network access")
        checked: root.ts?.prefs.ExitNodeAllowLANAccess ?? false
        enabled: root.canChange
        toggle.onToggled: root.ts.setFlag("exit-node-allow-lan-access", checked)
    }

    Toggle {
        visible: root.ts?.running ?? false
        label: qsTr("Offer this device as an exit node")
        checked: root.ts?.advertisingExitNode ?? false
        enabled: root.canChange
        toggle.onToggled: root.ts.setFlag("advertise-exit-node", checked)
    }

    // Devices
    SectionLabel {
        visible: root.ts?.running ?? false
        text: root.settings.showOffline ? qsTr("Devices (%1)").arg(root.shownPeers.length) : qsTr("Online devices (%1)").arg(root.shownPeers.length)
    }

    Repeater {
        model: root.ts?.running ? root.shownPeers.slice(0, 8) : []

        Item {
            id: peer

            required property var modelData

            Layout.fillWidth: true
            implicitHeight: peerRow.implicitHeight

            StateLayer {
                radius: Tokens.rounding.small
                onClicked: root.ts.copy(peer.modelData.ip)
            }

            RowLayout {
                id: peerRow

                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Tokens.spacing.small
                opacity: peer.modelData.online ? 1 : 0.55

                MaterialIcon {
                    text: root.osIcon(peer.modelData.os)
                    color: peer.modelData.online ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: peer.modelData.name + (peer.modelData.isExitNode ? qsTr(" · exit node") : "")
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: {
                            const parts = [peer.modelData.ip, root.ts.lastSeenLabel(peer.modelData)];
                            if (peer.modelData.keyExpired)
                                parts.push(qsTr("key expired"));
                            else if (peer.modelData.online && (peer.modelData.rx + peer.modelData.tx) > 0)
                                parts.push(`↓${root.ts.formatBytes(peer.modelData.rx)} ↑${root.ts.formatBytes(peer.modelData.tx)}`);
                            return parts.join(" · ");
                        }
                        color: peer.modelData.keyExpired ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }
                }

                MaterialIcon {
                    text: "content_copy"
                    color: Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.small
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: (root.ts?.running ?? false) && root.shownPeers.length === 0
        text: root.settings.showOffline ? qsTr("No other devices in this tailnet") : qsTr("No other devices are online")
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }

    StyledText {
        Layout.fillWidth: true
        visible: (root.ts?.running ?? false) && root.shownPeers.length > 8
        text: qsTr("and %1 more").arg(root.shownPeers.length - 8)
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }

    // Network settings
    SectionLabel {
        visible: root.ts?.running ?? false
        text: qsTr("Settings")
    }

    Toggle {
        visible: root.ts?.running ?? false
        label: qsTr("Use Tailscale DNS")
        checked: root.ts?.prefs.CorpDNS ?? false
        enabled: root.canChange
        toggle.onToggled: root.ts.setFlag("accept-dns", checked)
    }

    Toggle {
        visible: root.ts?.running ?? false
        label: qsTr("Accept subnet routes")
        checked: root.ts?.prefs.RouteAll ?? false
        enabled: root.canChange
        toggle.onToggled: root.ts.setFlag("accept-routes", checked)
    }

    Toggle {
        visible: root.ts?.running ?? false
        label: qsTr("Block incoming connections")
        checked: root.ts?.prefs.ShieldsUp ?? false
        enabled: root.canChange
        toggle.onToggled: root.ts.setFlag("shields-up", checked)
    }

    Toggle {
        visible: root.ts?.running ?? false
        label: qsTr("Tailscale SSH server")
        checked: root.ts?.prefs.RunSSH ?? false
        enabled: root.canChange
        toggle.onToggled: root.ts.setFlag("ssh", checked)
    }

    // Accounts (listing them needs operator rights too)
    SectionLabel {
        visible: (root.ts?.accounts.length ?? 0) > 1
        text: qsTr("Accounts")
    }

    Repeater {
        model: (root.ts?.accounts.length ?? 0) > 1 ? root.ts.accounts : []

        Item {
            id: account

            required property var modelData

            Layout.fillWidth: true
            implicitHeight: accountRow.implicitHeight

            StateLayer {
                radius: Tokens.rounding.small
                disabled: account.modelData.current || !root.canChange
                onClicked: root.ts.switchAccount(account.modelData.id)
            }

            RowLayout {
                id: accountRow

                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Tokens.spacing.small

                MaterialIcon {
                    text: account.modelData.current ? "radio_button_checked" : "radio_button_unchecked"
                    color: account.modelData.current ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                }

                StyledText {
                    Layout.fillWidth: true
                    text: `${account.modelData.account} · ${account.modelData.tailnet}`
                    elide: Text.ElideRight
                }
            }
        }
    }

    IconTextButton {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.medium
        inactiveColour: Colours.palette.m3primaryContainer
        inactiveOnColour: Colours.palette.m3onPrimaryContainer
        verticalPadding: Tokens.padding.extraSmall
        icon: "open_in_new"
        text: qsTr("Admin console")
        onClicked: Qt.openUrlExternally("https://login.tailscale.com/admin/machines")
    }

    component SectionLabel: StyledText {
        Layout.topMargin: Tokens.spacing.small
        Layout.fillWidth: true
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.builders.small.weight(Font.Medium).build()
    }

    component Toggle: RowLayout {
        required property string label
        property alias checked: toggle.checked
        property alias toggle: toggle

        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        spacing: Tokens.spacing.medium

        StyledText {
            Layout.fillWidth: true
            text: parent.label
            elide: Text.ElideRight
        }

        StyledSwitch {
            id: toggle

            enabled: parent.enabled
        }
    }
}
