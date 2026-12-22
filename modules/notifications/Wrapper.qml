import QtQuick
import qs.components

Item {
    id: root

    required property ScreenState screenState
    required property bool fullscreen
    required property Item sidebarPanel
    property alias osdPanel: content.osdPanel
    property alias sessionPanel: content.sessionPanel
    property alias utilitiesPanel: content.utilitiesPanel

    visible: height > 0
    // Panels.qml sets this wrapper's anchors.topMargin itself (bar pushes), so the content offset
    // follows this value instead of the anchor
    readonly property real baseTopMargin: content.nonAnimHeight > 0 ? 0 : -5
    anchors.topMargin: baseTopMargin
    implicitWidth: Math.max(sidebarPanel.width, content.implicitWidth)
    implicitHeight: content.implicitHeight

    Content {
        id: content

        anchors.topMargin: -root.baseTopMargin
        screenState: root.screenState
        fullscreen: root.fullscreen
    }

    Behavior on anchors.topMargin {
        Anim {}
    }
}
