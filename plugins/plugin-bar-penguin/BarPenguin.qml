pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Services
import qs.components
import qs.services
import deeadly137.barpenguin

// The bar entry: a penguin whose mood follows the CPU load. Hover for the popout, click to make it
// hop.
Item {
    id: root

    required property SettingsObject settings
    property var bar: null

    // Load is smoothed once a second; small dead bands around each threshold stop it flickering
    property real load: 0
    property string mood: "sleep"
    readonly property real walkAt: Math.max(0.01, root.settings.walkAbove / 100)
    readonly property real runAt: Math.max(root.walkAt + 0.01, root.settings.runAbove / 100)
    readonly property real deadBand: 0.01

    function update(sample: real): void {
        root.load = root.load * 0.6 + sample * 0.4;
        let next = root.mood;
        if (root.mood === "sleep" && root.load >= root.walkAt + root.deadBand)
            next = root.load >= root.runAt ? "run" : "walk";
        else if (root.mood === "walk" && root.load >= root.runAt)
            next = "run";
        else if (root.mood === "walk" && root.load < root.walkAt - root.deadBand)
            next = "sleep";
        else if (root.mood === "run" && root.load < root.runAt - root.deadBand)
            next = root.load < root.walkAt - root.deadBand ? "sleep" : "walk";
        root.mood = next;
    }

    // The popout shows the same mood as the bar (every screen's penguin sees the same load)
    onMoodChanged: Hooks.setValue("barpenguin.mood", "deeadly137/barpenguin", root.mood)
    Component.onCompleted: Hooks.setValue("barpenguin.mood", "deeadly137/barpenguin", root.mood)
    Component.onDestruction: Hooks.clearValue("barpenguin.mood", "deeadly137/barpenguin")

    implicitWidth: penguin.implicitWidth
    implicitHeight: penguin.implicitHeight

    ServiceRef {
        service: Cpu
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.update(Cpu.percentage)
    }

    Penguin {
        id: penguin

        anchors.centerIn: parent
        size: Math.round(Tokens.sizes.bar.innerWidth * Math.max(0.6, Math.min(1.2, root.settings.size)))
        mood: root.mood
        classic: root.settings.classicColours
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: penguin.hop()
    }
}
