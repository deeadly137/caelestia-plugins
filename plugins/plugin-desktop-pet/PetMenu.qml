pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import deeadly137.desktoppet

// Compact Material 3 quick-action menu opened by right-clicking a pet.
// Instantiated on demand on the active screen with HyprlandFocusGrab and Esc dismissal.
StyledWindow {
    id: window

    required property var world

    readonly property PetAgent targetPet: world ? world.petById(world.menuPetId) : null
    readonly property bool canMoveScreen: world !== null && world.sharedMonitors && world.topology.revision >= 0 && world.topology.screens.length > 1

    property Region cardMask: Region {
        item: card
    }

    Config.screen: screen?.name ?? ""
    Tokens.screen: screen?.name ?? ""

    name: "desktop-pet-menu"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: cardMask

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    HyprlandFocusGrab {
        windows: [window]
        active: true
        onCleared: window.world?.closeMenu()
    }

    StyledRect {
        id: card

        readonly property real margin: Tokens.padding.large
        readonly property real desiredX: (window.world?.menuX ?? 0) - implicitWidth / 2
        readonly property real desiredY: (window.world?.menuY ?? 0) - implicitHeight - Tokens.spacing.small

        focus: true
        x: Math.max(margin, Math.min(window.width - implicitWidth - margin, desiredX))
        y: Math.max(margin, Math.min(window.height - implicitHeight - margin, desiredY < margin ? (window.world?.menuY ?? 0) + (window.world?.petSize ?? 128) + Tokens.spacing.small : desiredY))
        implicitWidth: content.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: content.implicitHeight + Tokens.padding.medium * 2

        radius: Tokens.rounding.large
        color: Colours.palette.m3surfaceContainerHigh
        border.width: 1
        border.color: Colours.palette.m3outlineVariant

        Keys.onEscapePressed: window.world?.closeMenu()

        ColumnLayout {
            id: content

            anchors.centerIn: parent
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                MenuButton {
                    Layout.fillWidth: true
                    icon: "favorite"
                    label: qsTr("Pet")
                    iconFilled: true
                    fillColor: Colours.palette.m3primaryContainer
                    contentColor: Colours.palette.m3onPrimaryContainer
                    onActivated: {
                        window.world?.petCat(window.targetPet, 4);
                        window.world?.closeMenu();
                    }
                }

                MenuButton {
                    visible: window.canMoveScreen
                    icon: "arrow_forward"
                    label: qsTr("Next screen")
                    fillColor: Colours.palette.m3secondaryContainer
                    contentColor: Colours.palette.m3onSecondaryContainer
                    onActivated: {
                        window.world?.sendToNextScreen(window.targetPet);
                        window.world?.closeMenu();
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    text: qsTr("Feed")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    Layout.rightMargin: Tokens.spacing.extraSmall
                }

                Repeater {
                    model: window.world ? window.world.catalog.treatKinds : []

                    StyledRect {
                        id: treatBtn

                        required property string modelData

                        implicitWidth: 36
                        implicitHeight: 36
                        radius: Tokens.rounding.medium
                        color: Colours.palette.m3surfaceContainerHighest

                        StateLayer {
                            color: Colours.palette.m3onSurface
                            onClicked: {
                                window.world?.feedNearPet(window.targetPet, treatBtn.modelData);
                                window.world?.closeMenu();
                            }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 24
                            height: 24
                            source: window.world ? window.world.catalog.treatUrl(treatBtn.modelData) : ""
                            sourceSize: Qt.size(48, 48)
                            fillMode: Image.PreserveAspectFit
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                Repeater {
                    model: [
                        {
                            id: "hop",
                            icon: "north",
                            label: qsTr("Hop")
                        },
                        {
                            id: "climb",
                            icon: "stairs",
                            label: qsTr("Climb")
                        },
                        {
                            id: "nap",
                            icon: "bedtime",
                            label: qsTr("Nap")
                        }
                    ]

                    MenuButton {
                        id: actionBtn

                        required property var modelData

                        Layout.fillWidth: true
                        icon: modelData.icon
                        label: modelData.label
                        compact: true
                        fillColor: Colours.palette.m3surfaceContainerHighest
                        contentColor: Colours.palette.m3onSurface
                        iconColor: Colours.palette.m3onSurfaceVariant
                        onActivated: {
                            if (actionBtn.modelData.id === "hop")
                                window.world?.hopPet(window.targetPet, NaN);
                            else if (actionBtn.modelData.id === "climb")
                                window.world?.startClimb(window.targetPet);
                            else if (actionBtn.modelData.id === "nap")
                                window.world?.sitPet(window.targetPet);
                            window.world?.closeMenu();
                        }
                    }
                }
            }
        }
    }

    component MenuButton: StyledRect {
        id: btn

        required property string icon
        required property string label
        property bool iconFilled: false
        property bool compact: false
        property color fillColor: Colours.palette.m3surfaceContainerHighest
        property color contentColor: Colours.palette.m3onSurface
        property color iconColor: contentColor

        signal activated

        implicitWidth: btnRow.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: btnRow.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.medium
        color: fillColor

        StateLayer {
            color: btn.contentColor
            onClicked: btn.activated()
        }

        RowLayout {
            id: btnRow

            anchors.centerIn: parent
            spacing: Tokens.spacing.extraSmall

            MaterialIcon {
                text: btn.icon
                color: btn.iconColor
                fill: btn.iconFilled ? 1 : 0
                fontStyle: btn.compact ? Tokens.font.icon.small : Tokens.font.icon.medium
            }

            StyledText {
                text: btn.label
                color: btn.contentColor
                font: btn.compact ? Tokens.font.label.medium : Tokens.font.label.large
            }
        }
    }
}
