pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import deeadly137.welcome

// Update available: the maintainer peeks in from the screen edge opposite the bar (the side the
// session menu lives on, but usable anywhere), tilted towards the middle, with a bouncing
// exclamation mark. Clicking it opens a small popup in that top corner; only the upper half of the
// figure shows inside the popup.
StyledWindow {
    id: window

    property bool rightEdge: true
    property bool active: false
    property bool popupOpen: false
    property var info: ({})

    signal updateRequested
    signal compareRequested
    signal pluginsRequested
    signal dismissed

    function start(): void {
        window.popupOpen = false;
        window.active = true;
        intro.restart();
    }

    function openPopup(): void {
        window.popupOpen = true;
    }

    function closePopup(): void {
        window.popupOpen = false;
    }

    function dismiss(): void {
        window.popupOpen = false;
        window.active = false;
        window.dismissed();
    }

    name: "plugins-update-peek"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: window.active
    mask: window.popupOpen ? fullMask : figureMask
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: window.popupOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Region {
        id: fullMask

        width: window.width
        height: window.height
    }

    Region {
        id: figureMask

        item: peekFigure
    }

    // Outside click closes the popup but keeps the figure
    MouseArea {
        anchors.fill: parent
        enabled: window.popupOpen
        onClicked: window.closePopup()
    }

    // The figure at the edge, head inside the screen, leaning towards the middle
    Item {
        id: peekFigure

        width: 120
        height: 150
        y: 64
        rotation: window.rightEdge ? -12 : 12
        transformOrigin: Item.Center

        anchors.right: window.rightEdge ? parent.right : undefined
        anchors.left: window.rightEdge ? undefined : parent.left
        anchors.rightMargin: window.rightEdge ? -45 : 0
        anchors.leftMargin: window.rightEdge ? 0 : -45

        Mascot {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 130
            colour: Colours.palette.m3primary
            // Beak towards the middle of the screen, without any mirroring transform
            mirrored: window.rightEdge
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: window.openPopup()
        }

        // Gentle bob while waiting
        SequentialAnimation on y {
            running: window.active && !window.popupOpen
            loops: Animation.Infinite

            NumberAnimation {
                from: 64
                to: 60
                duration: 1600
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                from: 60
                to: 64
                duration: 1600
                easing.type: Easing.InOutSine
            }
        }
    }

    // The badge is a sibling, not a child, so the mirrored figure cannot flip it off-screen
    Exclaim {
        id: bang

        height: 64
        rotation: window.rightEdge ? -8 : 8
        anchors.right: window.rightEdge ? peekFigure.left : undefined
        anchors.left: window.rightEdge ? undefined : peekFigure.right
        anchors.rightMargin: window.rightEdge ? 10 : 0
        anchors.leftMargin: window.rightEdge ? 0 : 10
        y: peekFigure.y + 8
        colour: Colours.palette.m3primary
        scale: window.active ? 1 : 0

        Behavior on scale {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        SequentialAnimation on y {
            running: window.active && !window.popupOpen
            loops: Animation.Infinite

            NumberAnimation {
                from: 4
                to: -4
                duration: 600
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                from: -4
                to: 4
                duration: 600
                easing.type: Easing.InOutSine
            }
        }
    }

    SequentialAnimation {
        id: intro

        NumberAnimation {
            target: peekFigure
            property: "y"
            from: -peekFigure.height
            to: 64
            duration: 600
            easing.type: Easing.OutBack
        }
    }

    // The popup in the top corner on the same side
    StyledRect {
        id: popup

        focus: window.popupOpen
        anchors.top: parent.top
        anchors.topMargin: 18
        anchors.right: window.rightEdge ? parent.right : undefined
        anchors.left: window.rightEdge ? undefined : parent.left
        anchors.rightMargin: window.rightEdge ? 18 : 0
        anchors.leftMargin: window.rightEdge ? 0 : 18
        implicitWidth: 400
        implicitHeight: popupContent.implicitHeight + Tokens.padding.large * 2
        radius: Tokens.rounding.extraLarge
        color: Colours.tPalette.m3surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.6)
        opacity: window.popupOpen ? 1 : 0
        visible: opacity > 0
        enabled: window.popupOpen

        Keys.onEscapePressed: window.closePopup()

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: popupContent

            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.medium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.medium

                // Upper half of the figure, rising into the popup
                Item {
                    Layout.preferredWidth: 92
                    Layout.preferredHeight: 100
                    clip: true

                    Mascot {
                        property real rise: window.popupOpen ? 0 : 100

                        anchors.horizontalCenter: parent.horizontalCenter
                        y: rise
                        height: 200
                        colour: Colours.palette.m3primary

                        Behavior on rise {
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: window.info.title ?? qsTr("Update available")
                        font: Tokens.font.title.builders.medium.weight(Font.DemiBold).build()
                        color: Colours.palette.m3onSurface
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: (window.info.versionLine ?? "").length > 0
                        text: window.info.versionLine ?? ""
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        wrapMode: Text.WordWrap
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: (window.info.message ?? "").length > 0
                text: window.info.message ?? ""
                color: Colours.palette.m3onSurface
                wrapMode: Text.WordWrap
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: (window.info.changes ?? []).length > 0
                spacing: 0

                Repeater {
                    model: (window.info.changes ?? []).slice(0, 4)

                    StyledText {
                        required property string modelData

                        Layout.fillWidth: true
                        text: "· " + modelData
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }
                }
            }

            // Plugin updates share the popup when there are any
            RowLayout {
                Layout.fillWidth: true
                visible: (window.info.pluginCount ?? 0) > 0
                spacing: Tokens.spacing.small

                MaterialIcon {
                    text: "extension"
                    color: Colours.palette.m3primary
                }

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("%1 plugin update(s) ready").arg(window.info.pluginCount ?? 0)
                    color: Colours.palette.m3onSurface
                    wrapMode: Text.WordWrap
                }

                TextButton {
                    text: qsTr("Open Nexus")
                    type: TextButton.Tonal
                    onClicked: window.pluginsRequested()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.small
                spacing: Tokens.spacing.small

                TextButton {
                    text: qsTr("Later")
                    type: TextButton.Text
                    onClicked: window.dismiss()
                }

                Item {
                    Layout.fillWidth: true
                }

                TextButton {
                    visible: (window.info.compareUrl ?? "").length > 0
                    text: qsTr("What's new")
                    type: TextButton.Tonal
                    onClicked: window.compareRequested()
                }

                IconTextButton {
                    icon: "system_update"
                    text: qsTr("Update now")
                    type: IconTextButton.Filled
                    onClicked: window.updateRequested()
                }
            }
        }
    }
}
