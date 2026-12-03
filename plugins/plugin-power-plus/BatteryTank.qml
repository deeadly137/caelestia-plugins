// Battery popout from vacuited's shell (GPL-3.0): a tank that fills with the charge, the time left,
// the performance-degraded warning and the power profiles. It replaces the stock popout because
// its `entry` is "battery". vacuited's HP-only "cool" profile is left out.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Plugins
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property SettingsObject settings

    readonly property bool charging: [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(UPower.displayDevice.state)
    readonly property bool isLowBattery: UPower.onBattery && UPower.displayDevice.percentage <= 0.2
    property real animPerc: UPower.displayDevice.percentage

    readonly property color baseFillColour: root.isLowBattery ? Colours.palette.m3error : root.charging ? Colours.palette.m3primary : Colours.palette.m3secondary
    readonly property color baseContainerColour: root.isLowBattery ? Colours.palette.m3errorContainer : root.charging ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh
    readonly property color trackAccentColour: root.isLowBattery ? Colours.palette.m3onErrorContainer : root.charging ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
    readonly property color trackTextColour: root.isLowBattery ? Colours.palette.m3onErrorContainer : root.charging ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
    readonly property color fillAccentColour: root.isLowBattery ? Colours.palette.m3onError : root.charging ? Colours.palette.m3onPrimary : Colours.palette.m3primaryContainer
    readonly property color fillTextColour: root.isLowBattery ? Colours.palette.m3onError : root.charging ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondary

    readonly property string timeLabel: {
        const dev = UPower.displayDevice;
        if (!dev.isLaptopBattery)
            return "";
        if (root.charging && Math.round(dev.percentage * 100) === 100)
            return Tr.tr("Full");

        const secs = UPower.onBattery ? dev.timeToEmpty : dev.timeToFull;
        if (secs <= 0)
            return "";

        if (root.settings?.battery?.clockTime === true) {
            const end = Qt.formatDateTime(new Date(Date.now() + secs * 1000), Units.twelveHourClock ? "h:mm AP" : "HH:mm");
            return (UPower.onBattery ? qsTr("until %1") : qsTr("full at %1")).arg(end);
        }

        const h = Math.floor(secs / 3600);
        const m = Math.floor(secs / 60) % 60;
        const dur = h > 0 ? (m > 0 ? qsTr("%1h %2m").arg(h).arg(m) : qsTr("%1h").arg(h)) : qsTr("%1m").arg(Math.max(1, m));
        return (UPower.onBattery ? qsTr("%1 left") : qsTr("%1 to full")).arg(dur);
    }

    function perfDegradationToString(reason: int): string {
        switch (reason) {
        case PerformanceDegradationReason.HighTemperature:
            return Tr.tr("The device is too hot");
        case PerformanceDegradationReason.LapDetected:
            return Tr.tr("The device is on a lap");
        default:
            return Tr.tr("Unknown reason");
        }
    }

    implicitWidth: Tokens.sizes.bar.batteryWidth * 1.05
    implicitHeight: mainCol.implicitHeight
    width: implicitWidth

    Behavior on animPerc {
        Anim {}
    }

    ColumnLayout {
        id: mainCol

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium

        StyledRect {
            id: tank

            Layout.fillWidth: true
            Layout.preferredHeight: 96

            color: root.baseContainerColour
            radius: Tokens.rounding.large

            // The text on the empty part of the tank
            TankContents {
                id: tankLayout

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium

                accentColour: root.trackAccentColour
                textColour: root.trackTextColour

                Behavior on accentColour {
                    CAnim {}
                }

                Behavior on textColour {
                    CAnim {}
                }
            }

            StyledRect {
                id: fillBg

                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * root.animPerc

                color: root.baseFillColour
                radius: Math.min(parent.radius, width / 2)

                // A shimmer that runs through the charge while charging
                Rectangle {
                    id: pulse

                    visible: root.charging
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * 0.35
                    x: -width

                    gradient: Gradient {
                        orientation: Gradient.Horizontal

                        GradientStop {
                            position: 0
                            color: Qt.alpha(Colours.palette.m3onPrimary, 0)
                        }
                        GradientStop {
                            position: 0.5
                            color: Qt.alpha(Colours.palette.m3onPrimary, 0.22)
                        }
                        GradientStop {
                            position: 1
                            color: Qt.alpha(Colours.palette.m3onPrimary, 0)
                        }
                    }

                    SequentialAnimation {
                        running: root.charging && root.visible
                        loops: Animation.Infinite

                        NumberAnimation {
                            target: pulse
                            property: "x"
                            from: -pulse.width
                            to: fillBg.width
                            duration: Tokens.anim.durations.expressiveSlowEffects * 3
                            easing: Tokens.anim.expressiveSlowEffects
                        }
                        PauseAnimation {
                            duration: Tokens.anim.durations.expressiveSlowEffects
                        }
                    }
                }

                Behavior on color {
                    CAnim {}
                }
            }

            // The same text over the filled part, clipped to it, in the fill's colours
            Item {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * root.animPerc
                clip: true

                TankContents {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: tankLayout.anchors.margins
                    width: tankLayout.width

                    accentColour: root.fillAccentColour
                    textColour: root.fillTextColour

                    Behavior on accentColour {
                        CAnim {}
                    }

                    Behavior on textColour {
                        CAnim {}
                    }
                }
            }

            Behavior on color {
                CAnim {}
            }
        }

        Loader {
            Layout.alignment: Qt.AlignHCenter
            asynchronous: true
            active: PowerProfiles.degradationReason !== PerformanceDegradationReason.None
            visible: active

            sourceComponent: StyledRect {
                implicitWidth: warning.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: warning.implicitHeight + Tokens.padding.large

                color: Colours.palette.m3error
                radius: Tokens.rounding.large

                Column {
                    id: warning

                    anchors.centerIn: parent

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Tokens.spacing.small

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "warning"
                            color: Colours.palette.m3onError
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Tr.tr("Performance degraded")
                            color: Colours.palette.m3onError
                            font: Tokens.font.title.small
                        }

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "warning"
                            color: Colours.palette.m3onError
                        }
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.perfDegradationToString(PowerProfiles.degradationReason)
                        color: Colours.palette.m3onError
                    }
                }
            }
        }

        StyledRect {
            id: profiles

            readonly property string current: {
                if (PowerProfiles.profile === PowerProfile.PowerSaver)
                    return saver.icon;
                if (PowerProfiles.profile === PowerProfile.Performance)
                    return perf.icon;
                return balance.icon;
            }

            Layout.alignment: Qt.AlignHCenter

            implicitWidth: saver.implicitWidth + balance.implicitWidth + perf.implicitWidth + Tokens.padding.extraSmall * 2 + Tokens.spacing.largeIncreased * 2
            implicitHeight: Math.max(saver.implicitHeight, balance.implicitHeight, perf.implicitHeight) + Tokens.padding.small

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.full

            StyledRect {
                id: indicator

                color: Colours.palette.m3primary
                radius: Tokens.rounding.full
                state: profiles.current

                states: [
                    State {
                        name: saver.icon

                        Fill {
                            item: saver
                        }
                    },
                    State {
                        name: balance.icon

                        Fill {
                            item: balance
                        }
                    },
                    State {
                        name: perf.icon

                        Fill {
                            item: perf
                        }
                    }
                ]

                transitions: Transition {
                    AnchorAnim {}
                }
            }

            Profile {
                id: saver

                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: Tokens.padding.extraSmall

                icon: "energy_savings_leaf"
                profile: PowerProfile.PowerSaver
            }

            Profile {
                id: balance

                anchors.verticalCenter: parent.verticalCenter
                anchors.left: saver.right
                anchors.leftMargin: Tokens.spacing.largeIncreased

                icon: "balance"
                profile: PowerProfile.Balanced
            }

            Profile {
                id: perf

                anchors.verticalCenter: parent.verticalCenter
                anchors.left: balance.right
                anchors.leftMargin: Tokens.spacing.largeIncreased

                icon: "rocket_launch"
                profile: PowerProfile.Performance
            }
        }
    }

    component Fill: AnchorChanges {
        required property Item item

        target: indicator
        anchors.left: item.left
        anchors.right: item.right
        anchors.top: item.top
        anchors.bottom: item.bottom
    }

    component Profile: Item {
        id: profileItem

        required property string icon
        required property int profile

        implicitWidth: profileIcon.implicitHeight + Tokens.padding.small
        implicitHeight: profileIcon.implicitHeight + Tokens.padding.small

        StateLayer {
            radius: Tokens.rounding.full
            color: profiles.current === profileItem.icon ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            onClicked: PowerProfiles.profile = profileItem.profile
        }

        MaterialIcon {
            id: profileIcon

            anchors.centerIn: parent

            text: profileItem.icon
            fontStyle: Tokens.font.icon.large
            color: profiles.current === profileItem.icon ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
            fill: profiles.current === profileItem.icon ? 1 : 0

            Behavior on fill {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    component TankContents: ColumnLayout {
        id: contents

        required property color accentColour
        required property color textColour

        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: -Tokens.padding.extraSmall
                text: UPower.displayDevice.isLaptopBattery ? "battery_full" : "bolt"
                color: contents.accentColour
                fontStyle: Tokens.font.icon.medium
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                text: UPower.displayDevice.isLaptopBattery ? qsTr("Battery") : qsTr("Power")
                color: contents.textColour
                font: Tokens.font.title.small
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                text: root.timeLabel
                color: contents.accentColour
                font: Tokens.font.label.large
            }
        }

        Item {
            Layout.fillHeight: true
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: Tokens.spacing.extraSmall

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                text: "bolt"
                color: contents.accentColour
                fontStyle: Tokens.font.icon.large
                fill: 1
                scale: root.charging ? 1 : 0
                opacity: root.charging ? 1 : 0

                Behavior on scale {
                    Anim {
                        type: Anim.FastSpatial
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                visible: UPower.displayDevice.isLaptopBattery
                text: Strings.percentOne(UPower.displayDevice.percentage)
                color: contents.accentColour
                font: Tokens.font.headline.small
            }
        }
    }
}
