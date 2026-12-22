pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import Caelestia.Services
import qs.components
import qs.services
import deeadly137.barpenguin

// Hover popout: what the penguin is doing and why.
RowLayout {
    id: root

    required property SettingsObject settings
    property var popouts: null
    property var screen: null

    readonly property string mood: Hooks.value("barpenguin.mood", "sleep")

    spacing: Tokens.spacing.medium

    ServiceRef {
        service: Cpu
    }

    Penguin {
        Layout.topMargin: Tokens.padding.small
        Layout.bottomMargin: Tokens.padding.small
        size: 48
        mood: root.mood
        classic: root.settings.classicColours
    }

    ColumnLayout {
        Layout.rightMargin: Tokens.padding.small
        spacing: 0

        StyledText {
            text: root.mood === "run" ? qsTr("Running") : root.mood === "walk" ? qsTr("Walking") : qsTr("Sleeping")
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        StyledText {
            text: Cpu.temperature > 0 ? qsTr("CPU %1% · %2°C").arg((Cpu.percentage * 100).toFixed(0)).arg(Math.round(Cpu.temperature)) : qsTr("CPU %1%").arg((Cpu.percentage * 100).toFixed(0))
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.body.small
        }
    }
}
