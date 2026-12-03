// The keep-awake card with three modes in one pill (from vacuited's shell). It replaces the stock
// card through the `utilities.keepAwake` slot; `service` is the KeepAwake service object.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

StyledRect {
    id: root

    property var service: null

    readonly property int mode: root.service?.mode ?? 0
    readonly property bool active: root.mode !== 0

    // Gap between the row and the "active since" chip under it
    readonly property real chipSpacing: Tokens.spacing.large
    // The height the card settles at, not the one it passes through while the chip animates; the
    // utilities drawer lays itself out from this.
    readonly property real nonAnimHeight: layout.implicitHeight + (root.active ? activeChip.implicitHeight + root.chipSpacing : 0) + Tokens.padding.extraLargeIncreased

    implicitHeight: nonAnimHeight

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    RowLayout {
        id: layout

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        StyledRect {
            implicitWidth: implicitHeight
            implicitHeight: icon.implicitHeight + Tokens.padding.large

            radius: Tokens.rounding.full
            color: root.active ? Colours.palette.m3secondary : Colours.palette.m3secondaryContainer

            MaterialIcon {
                id: icon

                anchors.centerIn: parent
                animate: true
                text: root.mode === 2 ? "lock_clock" : "coffee"
                color: root.active ? Colours.palette.m3onSecondary : Colours.palette.m3onSecondaryContainer
                fontStyle: Tokens.font.icon.large
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: Tr.trCtx("Keep awake", "idle inhibitor")
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: {
                    if (root.mode === 2)
                        return qsTr("Won't lock or sleep");
                    if (root.mode === 1)
                        return qsTr("Locks, won't sleep");
                    return Tr.trCtx("Normal power management", "idle inhibitor");
                }
                animate: true
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }

        // The three modes sit in one pill, with a thumb that slides to the one that is on
        StyledRect {
            id: modePill

            readonly property real inset: Tokens.padding.extraSmall / 2
            readonly property var modes: [
                {
                    mode: 0,
                    icon: "close"
                },
                {
                    mode: 1,
                    icon: "coffee"
                },
                {
                    mode: 2,
                    icon: "lock_clock"
                }
            ]
            readonly property int currentIndex: Math.max(0, modes.findIndex(m => m.mode === root.mode))
            readonly property real stageWidth: modes.length > 0 ? stages.implicitWidth / modes.length : 0

            Layout.alignment: Qt.AlignVCenter
            implicitWidth: stages.implicitWidth + inset * 2
            implicitHeight: stages.implicitHeight + inset * 2
            radius: Tokens.rounding.full
            color: Colours.tPalette.m3surfaceContainerHighest

            StyledRect {
                x: modePill.inset + modePill.currentIndex * modePill.stageWidth
                y: modePill.inset
                width: modePill.stageWidth
                height: modePill.height - modePill.inset * 2
                radius: Tokens.rounding.full
                color: root.active ? Colours.palette.m3secondary : Colours.palette.m3primary

                Behavior on x {
                    Anim {}
                }
            }

            Row {
                id: stages

                anchors.centerIn: parent

                Repeater {
                    model: modePill.modes

                    ModeStage {}
                }
            }
        }
    }

    Loader {
        id: activeChip

        // Loaded with the card rather than when a mode is turned on: an asynchronously loaded chip
        // has no height for a frame or two, which made the card settle at the wrong height first.
        anchors.top: layout.bottom
        anchors.left: parent.left
        anchors.topMargin: root.active ? root.chipSpacing : -implicitHeight
        anchors.leftMargin: Tokens.padding.large

        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.5

        sourceComponent: StyledRect {
            implicitWidth: activeText.implicitWidth + Tokens.padding.medium * 2
            implicitHeight: activeText.implicitHeight + Tokens.padding.small

            radius: Tokens.rounding.full
            color: Colours.palette.m3primary

            StyledText {
                id: activeText

                readonly property real since: root.service?.since ?? 0

                anchors.centerIn: parent
                // TRANSLATORS: %1 = a clock time, e.g. 14:30
                text: since > 0 ? Tr.tr("Active since %1").arg(Tr.formatDateTime(new Date(since), Units.twelveHourClock ? "hh:mm a" : "hh:mm")) : qsTr("Active")
                color: Colours.palette.m3onPrimary
                font: Tokens.font.body.builders.small.size(Math.round(Tokens.font.body.small.pointSize * 0.9)).build()
            }
        }

        Behavior on anchors.topMargin {
            Anim {}
        }

        Behavior on opacity {
            Anim {
                type: Anim.StandardSmall
            }
        }

        Behavior on scale {
            Anim {}
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }

    // One stage of the mode pill: the icon plus a button's hover and press feedback
    component ModeStage: StyledRect {
        id: stage

        required property var modelData

        readonly property bool selected: root.mode === stage.modelData.mode

        implicitWidth: stageIcon.implicitHeight + Tokens.padding.small * 2
        implicitHeight: stageIcon.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.full

        MaterialIcon {
            id: stageIcon

            anchors.centerIn: parent
            text: stage.modelData.icon
            color: stage.selected ? (root.active ? Colours.palette.m3onSecondary : Colours.palette.m3onPrimary) : Colours.palette.m3onSurfaceVariant
            fill: stage.selected ? 1 : 0
            fontStyle: Tokens.font.icon.medium

            Behavior on fill {
                Anim {}
            }
        }

        StateLayer {
            onClicked: root.service?.setMode(stage.modelData.mode)
        }
    }
}
