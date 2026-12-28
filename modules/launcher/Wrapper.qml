pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.modules.launcher.services
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property var panels

    readonly property bool shouldBeActive: screenState.launcher && Config.launcher.enabled

    property bool contentActive: false
    property string initialSearch: ""
    readonly property bool contentReady: content.item ? content.item.ready : false

    readonly property real maxHeight: {
        let max = screen.height - Config.border.thickness * 2 + Tokens.padding.extraLarge;
        if (screenState.dashboard)
            max -= panels.dashboard.nonAnimHeight;
        return max;
    }

    property real offsetScale: shouldBeActive && contentReady ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive) {
            initialSearch = ShellState.launcherInitialSearch;
            ShellState.launcherInitialSearch = "";
            if (content.item)
                content.item.applyInitialSearch(initialSearch);
            contentActive = true;
            implicitHeight = Qt.binding(() => content.implicitHeight);
        } else {
            implicitHeight = implicitHeight; // Break binding during close anim
            if (!visible)
                contentActive = false;
        }
    }

    onVisibleChanged: {
        if (!visible && !shouldBeActive)
            contentActive = false;
    }

    clip: Hooks.barPosition(Config) === "bottom"
    visible: offsetScale < 1
    anchors.bottomMargin: (Hooks.barPosition(Config) === "bottom" ? 0 : -implicitHeight - 5) * offsetScale
    height: Hooks.barPosition(Config) === "bottom" ? implicitHeight * (1 - offsetScale) : implicitHeight
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 630 // Hard coded fallback for first open
    opacity: 1 - offsetScale

    Component.onCompleted: Qt.callLater(() => Apps) // Load apps on init

    Behavior on offsetScale {
        Anim {}
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        active: root.contentActive

        sourceComponent: Content {
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight
            initialSearch: root.initialSearch
        }
    }
}
