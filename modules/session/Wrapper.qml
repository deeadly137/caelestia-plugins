pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState
    required property bool sidebarVisible
    // A plugin that draws its own session menu (from a `drawers.overlay`) sets the
    // `session.replaced` value hook; the stock menu then stays closed and takes no space.
    readonly property bool replaced: Hooks.value("session.replaced", false) === true
    readonly property real nonAnimWidth: replaced ? 0 : content.implicitWidth

    readonly property bool shouldBeActive: !replaced && screenState.session && Config.session.enabled
    property real offsetScale: shouldBeActive ? 0 : 1
    property real sidebarOffset: sidebarVisible ? 14 : 0

    visible: offsetScale < 1
    anchors.leftMargin: Hooks.barPosition(Config) === "right" ? (-implicitWidth - 5 - sidebarOffset) * offsetScale : 0
    anchors.rightMargin: Hooks.barPosition(Config) !== "right" ? (-implicitWidth - 5 - sidebarOffset) * offsetScale : 0
    implicitWidth: replaced ? 0 : content.implicitWidth
    implicitHeight: replaced ? 0 : content.implicitHeight || 510 // Hard coded fallback for first open
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    Loader {
        id: content

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left

        active: !root.replaced && (root.shouldBeActive || root.visible)

        sourceComponent: Content {
            screenState: root.screenState
        }
    }
}
