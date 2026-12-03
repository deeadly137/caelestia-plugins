// The plugin's settings page (manifest `settingsUi`): the shell's pictures in one place (from
// vacuited's shell, GPL-3.0). Every row edits an existing option or ~/.face; nothing in core changes.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.utils
import qs.modules.nexus.common
import deeadly137.shellassets

Item {
    id: root

    // Injected by the settings page host; this plugin keeps no settings of its own
    property var settings: null

    // A setting's default as declared by the shell, or `fallback` when it cannot be read
    function defaultOf(node: var, key: string, fallback: string): string {
        const value = node?.descriptorFor?.(key)?.defaultValue;
        return value === undefined || value === null ? fallback : String(value);
    }

    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        width: parent.width
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Profile")
        }

        AssetRow {
            first: true
            last: true
            label: qsTr("Profile picture")
            subtext: qsTr("Shown on the dashboard and the lock screen")
            targetPath: `${Paths.home}/.face`
            fallbackIcon: "person"
        }

        SectionHeader {
            text: qsTr("Logo")
        }

        AssetRow {
            first: true
            label: qsTr("Logo")
            subtext: qsTr("Shown in the bar, on the dashboard and on the lock screen")
            option: "logo"
            value: GlobalConfig.general.logo ?? ""
            defaultValue: ""
            valueLabels: ({
                    "": qsTr("Distro logo"),
                    "caelestia": qsTr("Caelestia logo")
                })
            previewSource: SysInfo.osLogo
            previewOverride: SysInfo.isDefaultLogo ? caelestiaLogo : null
            filters: ["png", "jpg", "jpeg", "webp", "svg"]
            write: value => GlobalConfig.general.logo = value
        }

        ToggleRow {
            last: true
            text: qsTr("Use the Caelestia logo")
            subtext: qsTr("Instead of your distro's logo or a custom image")
            checked: GlobalConfig.general.logo === "caelestia"
            onToggled: GlobalConfig.general.logo = checked ? "caelestia" : ""
        }

        SectionHeader {
            text: qsTr("Animations")
        }

        AssetRow {
            first: true
            previewAnimated: true
            filters: ["gif", "webp", "png", "jpg", "jpeg", "svg"]
            label: qsTr("Session GIF")
            subtext: qsTr("Shown on the session (power) screen")
            option: "sessionGif"
            value: GlobalConfig.paths.sessionGif
            defaultValue: root.defaultOf(GlobalConfig.paths, "sessionGif", "root:/assets/kurukuru.gif")
            previewSource: Paths.absolutePath(GlobalConfig.paths.sessionGif)
            write: value => GlobalConfig.paths.sessionGif = value
        }

        AssetRow {
            last: true
            previewAnimated: true
            filters: ["gif", "webp", "png", "jpg", "jpeg", "svg"]
            label: qsTr("Media GIF")
            subtext: qsTr("Played on the dashboard's media tab")
            option: "mediaGif"
            value: GlobalConfig.paths.mediaGif
            defaultValue: root.defaultOf(GlobalConfig.paths, "mediaGif", "root:/assets/bongocat.gif")
            previewSource: Paths.absolutePath(GlobalConfig.paths.mediaGif)
            write: value => GlobalConfig.paths.mediaGif = value
        }

        SectionHeader {
            text: qsTr("No notifications")
        }

        AssetRow {
            first: true
            label: qsTr("Sidebar picture")
            subtext: qsTr("Shown in the sidebar when there are no notifications")
            option: "noNotifsPic"
            value: GlobalConfig.paths.noNotifsPic
            defaultValue: root.defaultOf(GlobalConfig.paths, "noNotifsPic", "root:/assets/dino.png")
            previewSource: Paths.absolutePath(GlobalConfig.paths.noNotifsPic)
            write: value => GlobalConfig.paths.noNotifsPic = value
        }

        AssetRow {
            last: true
            label: qsTr("Lock screen picture")
            subtext: qsTr("Shown on the lock screen when there are no notifications")
            option: "lockNoNotifsPic"
            value: GlobalConfig.paths.lockNoNotifsPic
            defaultValue: root.defaultOf(GlobalConfig.paths, "lockNoNotifsPic", "root:/assets/dino.png")
            previewSource: Paths.absolutePath(GlobalConfig.paths.lockNoNotifsPic)
            write: value => GlobalConfig.paths.lockNoNotifsPic = value
        }
    }

    Component {
        id: caelestiaLogo

        Logo {}
    }
}
