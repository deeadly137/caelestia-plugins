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

// Update available, drawn after the maintainer's sketch: the figure leans in from the top corner
// on the screen edge opposite the bar (the session-menu side), only the head and shoulders inside
// the screen, with a bouncing exclamation mark beside it. Clicking either opens a popup in that
// corner, where the figure shows from the waist up; the peeking figure ducks out meanwhile.
StyledWindow {
    id: window

    property bool rightEdge: true
    property bool active: false
    property bool popupOpen: false
    property var info: ({})

    // Sketch style: light fill, black cartoon outline. The "fixed" tone stays light in light and
    // dark schemes alike.
    readonly property color fill: Colours.palette.m3primaryFixedDim
    readonly property color ink: Colours.palette.m3shadow

    // The peeking figure. The lean pivots on the head, which stays inside the corner while the
    // body swings down past the screen edge.
    readonly property real figureHeight: 200
    readonly property real figureWidth: figureHeight * 359 / 638
    readonly property real lean: rightEdge ? -30 : 30
    // Head (hat and mask) centre within the figure, measured from the traced path
    readonly property real headX: (rightEdge ? 0.55 : 0.45) * figureWidth
    readonly property real headY: 0.22 * figureHeight
    // Where that head centre sits on screen
    readonly property real headScreenX: rightEdge ? width - figureWidth * 0.5 - 8 : figureWidth * 0.5 + 8
    readonly property real headScreenY: headY + 16
    readonly property real slideOut: figureWidth * 1.6
    // 0 = in place, 1 = out of sight past the edge
    property real hidden: 1

    signal updateRequested
    signal compareRequested
    signal pluginsRequested
    signal dismissed

    function start(): void {
        window.popupOpen = false;
        window.active = true;
        window.hidden = 1;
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
        outro.restart();
    }

    name: "plugins-update-peek"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: window.active
    // Only the corner with the figure takes clicks, the whole screen while the popup is open
    mask: window.popupOpen ? fullMask : cornerMask
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: window.popupOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // The peeking figure ducks out while the popup is open and comes back when it closes
    onPopupOpenChanged: {
        if (window.active && !intro.running && !outro.running)
            window.hidden = window.popupOpen ? 1 : 0;
    }

    Region {
        id: fullMask

        width: window.width
        height: window.height
    }

    Region {
        id: cornerMask

        item: hitArea
    }

    // Outside click closes the popup; the figure comes back
    MouseArea {
        anchors.fill: parent
        enabled: window.popupOpen
        onClicked: window.closePopup()
    }

    // Ducks out while the popup is open, comes back when it closes
    Behavior on hidden {
        enabled: !intro.running && !outro.running

        Anim {
            type: Anim.DefaultSpatial
        }
    }

    // The figure, leaning towards the middle of the screen; its body runs off past the edge
    Mascot {
        id: figure

        property real sway: 0

        x: window.headScreenX - window.headX + (window.rightEdge ? 1 : -1) * window.hidden * window.slideOut
        y: window.headScreenY - window.headY
        height: window.figureHeight
        mirrored: window.rightEdge
        colour: window.fill
        outlineColour: window.ink
        outlineWidth: 3
        transform: Rotation {
            origin.x: window.headX
            origin.y: window.headY
            angle: window.lean + figure.sway
        }

        SequentialAnimation on sway {
            running: window.active && window.hidden === 0
            loops: Animation.Infinite

            NumberAnimation {
                from: 0
                to: window.rightEdge ? 4 : -4
                duration: 1600
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                from: window.rightEdge ? 4 : -4
                to: 0
                duration: 1600
                easing.type: Easing.InOutSine
            }
        }
    }

    Exclaim {
        id: bang

        property real hop: 0
        property real pop: 0

        height: 72
        x: window.rightEdge ? window.headScreenX - window.figureWidth * 0.55 - width : window.headScreenX + window.figureWidth * 0.55
        y: window.headScreenY - height * 0.75 + hop
        colour: window.fill
        outlineColour: window.ink
        outlineWidth: 3
        rotation: window.rightEdge ? -16 : 16
        scale: pop * (1 - window.hidden)
        transformOrigin: Item.Bottom

        // A little bounce to catch the eye
        SequentialAnimation on hop {
            running: window.active && window.hidden === 0
            loops: Animation.Infinite

            NumberAnimation {
                from: 0
                to: -8
                duration: 240
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                from: -8
                to: 0
                duration: 420
                easing.type: Easing.OutBounce
            }
            PauseAnimation {
                duration: 1500
            }
        }
    }

    // Click target: the corner holding the figure and the mark
    Item {
        id: hitArea

        x: window.rightEdge ? bang.x - 6 : 0
        y: 0
        width: window.rightEdge ? window.width - x : bang.x + bang.width + 6
        height: window.headScreenY + window.figureHeight * 0.5
        enabled: !window.popupOpen

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: window.openPopup()
        }
    }

    SequentialAnimation {
        id: intro

        // Slide in from past the edge…
        NumberAnimation {
            target: window
            property: "hidden"
            from: 1
            to: 0
            duration: 700
            easing.type: Easing.OutBack
        }
        // …then the mark pops up
        NumberAnimation {
            target: bang
            property: "pop"
            from: 0
            to: 1
            duration: 420
            easing.type: Easing.OutBack
        }
    }

    SequentialAnimation {
        id: outro

        NumberAnimation {
            target: bang
            property: "pop"
            to: 0
            duration: 160
        }
        NumberAnimation {
            target: window
            property: "hidden"
            to: 1
            duration: 380
            easing.type: Easing.InBack
        }
        ScriptAction {
            script: {
                window.active = false;
                window.dismissed();
            }
        }
    }

    // The popup, in the same top corner
    StyledRect {
        id: popup

        focus: window.popupOpen
        anchors.top: parent.top
        anchors.topMargin: Tokens.padding.large
        anchors.right: window.rightEdge ? parent.right : undefined
        anchors.left: window.rightEdge ? undefined : parent.left
        anchors.rightMargin: window.rightEdge ? Tokens.padding.large : 0
        anchors.leftMargin: window.rightEdge ? 0 : Tokens.padding.large
        implicitWidth: 410
        implicitHeight: popupContent.implicitHeight + Tokens.padding.large * 2
        radius: Tokens.rounding.extraLarge
        color: Colours.tPalette.m3surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.6)
        opacity: window.popupOpen ? 1 : 0
        scale: window.popupOpen ? 1 : 0.94
        transformOrigin: window.rightEdge ? Item.TopRight : Item.TopLeft
        visible: opacity > 0
        enabled: window.popupOpen

        Keys.onEscapePressed: window.closePopup()

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on scale {
            Anim {
                type: Anim.DefaultSpatial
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

            // Header: the figure from the waist up, cut by the bottom of the band
            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 136
                radius: Tokens.rounding.large
                color: Colours.tPalette.m3primaryContainer
                clip: true

                Mascot {
                    id: bust

                    property real rise: window.popupOpen ? 0 : 1

                    x: window.rightEdge ? parent.width - width - Tokens.padding.small : Tokens.padding.small
                    y: 12 + rise * 140
                    height: 180
                    mirrored: window.rightEdge
                    colour: window.fill
                    outlineColour: window.ink
                    outlineWidth: 3
                    rotation: window.rightEdge ? -6 : 6
                    transformOrigin: Item.Bottom

                    Behavior on rise {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }
                }

                Exclaim {
                    id: popupBang

                    x: window.rightEdge ? bust.x - width - 12 : bust.x + bust.width + 12
                    y: bust.y + 4
                    height: 46
                    opacity: 1 - bust.rise
                    colour: window.fill
                    outlineColour: window.ink
                    outlineWidth: 2.5
                    rotation: window.rightEdge ? -14 : 14
                }

                ColumnLayout {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: window.rightEdge ? Tokens.padding.large : bust.width + popupBang.width + Tokens.padding.large * 2
                    anchors.rightMargin: window.rightEdge ? bust.width + popupBang.width + Tokens.padding.large * 2 : Tokens.padding.large
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: window.info.title ?? qsTr("Update available")
                        font: Tokens.font.title.builders.medium.weight(Font.DemiBold).build()
                        color: Colours.palette.m3onPrimaryContainer
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: (window.info.versionLine ?? "").length > 0
                        text: window.info.versionLine ?? ""
                        color: Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.8)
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
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    text: qsTr("Latest changes")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.builders.medium.weight(Font.Medium).build()
                }

                Repeater {
                    model: (window.info.changes ?? []).slice(-4).reverse()

                    RowLayout {
                        id: change

                        required property string modelData

                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        StyledRect {
                            implicitWidth: 6
                            implicitHeight: 6
                            radius: 3
                            color: Colours.palette.m3primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: change.modelData
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // Plugin updates share the popup when there are any
            StyledRect {
                Layout.fillWidth: true
                visible: (window.info.pluginCount ?? 0) > 0
                implicitHeight: pluginRow.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.large
                color: Colours.tPalette.m3surfaceContainerHigh

                RowLayout {
                    id: pluginRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.small
                    anchors.leftMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        text: "extension"
                        color: Colours.palette.m3primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: (window.info.pluginCount ?? 0) === 1 ? qsTr("1 plugin update is ready") : qsTr("%1 plugin updates are ready").arg(window.info.pluginCount ?? 0)
                        color: Colours.palette.m3onSurface
                        wrapMode: Text.WordWrap
                    }

                    TextButton {
                        text: qsTr("Open Nexus")
                        type: TextButton.Tonal
                        onClicked: {
                            window.closePopup();
                            window.pluginsRequested();
                        }
                    }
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
                    visible: (window.info.headSha ?? "").length > 0
                    icon: "system_update"
                    text: qsTr("Update now")
                    type: IconTextButton.Filled
                    onClicked: window.updateRequested()
                }
            }
        }
    }
}
