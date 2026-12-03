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

// The first-run welcome. The maintainer's head peeks up from the bottom of the screen, looks
// around, then jumps: the screen dims around it while it rises, and the card fades in as it lands
// in its spot. Closing drops it back down. Escape or a click outside closes too.
StyledWindow {
    id: window

    // 0 hidden, 1 peeking, 2 jumping, 3 settled, 4 leaving
    property int phase: 0
    property bool cardShown: false
    property bool pendingExplore: false
    readonly property real peekSize: 230
    readonly property real cardSize: avatarSlot.height

    signal explore
    signal dismissed

    function start(): void {
        if (window.phase !== 0)
            return;
        outro.stop();
        intro.restart();
    }

    function close(explore: bool): void {
        if (window.phase === 0 || window.phase === 4)
            return;
        window.pendingExplore = explore;
        intro.stop();
        outro.restart();
    }

    // Where the figure stands in the card (its centre x and top y), in window coordinates
    function slotPoint(): point {
        void card.x;
        void card.y;
        void avatarRow.y;
        return avatarSlot.mapToItem(window.contentItem, avatarSlot.width / 2, 0);
    }

    name: "plugins-welcome"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: window.phase !== 0
    // Click-through while the head only peeks; the whole screen once it jumps
    mask: window.phase >= 2 ? fullMask : emptyMask
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: window.phase === 3 ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Region {
        id: fullMask

        width: window.width
        height: window.height
    }

    Region {
        id: emptyMask
    }

    // Focus on the figure: the screen dims as it jumps
    Rectangle {
        anchors.fill: parent
        color: Colours.palette.m3scrim
        opacity: window.phase === 2 || window.phase === 3 ? 0.45 : 0

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: window.phase === 3
            onClicked: window.close(false)
        }
    }

    StyledRect {
        id: card

        focus: window.phase === 3
        anchors.centerIn: parent
        implicitWidth: 460
        implicitHeight: content.implicitHeight + Tokens.padding.extraLarge * 2
        radius: Tokens.rounding.extraLarge
        color: Colours.tPalette.m3surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.6)
        opacity: window.cardShown ? 1 : 0
        enabled: window.phase === 3

        Keys.onEscapePressed: window.close(false)
        Keys.onReturnPressed: window.close(true)

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        // Swallow clicks so they don't reach the scrim
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: content

            anchors.fill: parent
            anchors.margins: Tokens.padding.extraLarge
            spacing: Tokens.spacing.large

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Welcome to Caelestia Plugins")
                horizontalAlignment: Text.AlignHCenter
                font: Tokens.font.headline.builders.small.weight(Font.DemiBold).build()
                color: Colours.palette.m3onSurface
                wrapMode: Text.WordWrap
            }

            // The figure lands in `avatarSlot`; the bubble and the name are the card's own
            Item {
                id: avatarRow

                Layout.fillWidth: true
                implicitHeight: avatarSlot.height + author.implicitHeight + Tokens.spacing.small

                Item {
                    id: avatarSlot

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: -64
                    width: height * 359 / 638
                    height: 120
                }

                StyledText {
                    id: author

                    anchors.horizontalCenter: avatarSlot.horizontalCenter
                    anchors.top: avatarSlot.bottom
                    anchors.topMargin: Tokens.spacing.small
                    text: "deeadly137"
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.builders.large.weight(Font.Medium).build()
                }

                StyledRect {
                    id: bubble

                    anchors.left: avatarSlot.right
                    anchors.leftMargin: Tokens.spacing.medium
                    anchors.top: avatarSlot.top
                    anchors.topMargin: 14
                    implicitWidth: hello.implicitWidth + Tokens.padding.large * 2
                    implicitHeight: hello.implicitHeight + Tokens.padding.medium * 2
                    radius: Tokens.rounding.large
                    color: Colours.tPalette.m3primaryContainer
                    transformOrigin: Item.BottomLeft
                    scale: window.phase === 3 ? 1 : 0.4
                    opacity: window.phase === 3 ? 1 : 0

                    Behavior on scale {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }

                    StyledText {
                        id: hello

                        anchors.centerIn: parent
                        text: qsTr("Hey, welcome!")
                        font: Tokens.font.title.builders.small.weight(Font.DemiBold).build()
                        color: Colours.palette.m3onPrimaryContainer
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Your shell, with Plugins! Plugins add features to Caelestia without changing the shell itself, and switch off just as easily.")
                color: Colours.palette.m3onSurfaceVariant
                wrapMode: Text.WordWrap
            }

            Feature {
                icon: "extension"
                text: qsTr("Check out the plugins available in Nexus!")
            }

            Feature {
                icon: "notifications_active"
                text: qsTr("When there's an available (or big) update, I will notify you.")
                note: qsTr("but you can ask me to stop inside the Welcome Plugin settings")
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.small
                spacing: Tokens.spacing.small

                Item {
                    Layout.fillWidth: true
                }

                TextButton {
                    text: qsTr("Check later")
                    type: TextButton.Text
                    onClicked: window.close(false)
                }

                IconTextButton {
                    icon: "extension"
                    text: qsTr("Explore plugins")
                    type: IconTextButton.Filled
                    onClicked: window.close(true)
                }
            }
        }
    }

    // The figure. Free while it peeks and jumps, then bound to its slot in the card.
    Mascot {
        id: flyer

        property real size: window.peekSize
        property real cx: window.width / 2
        property real fy: window.height
        property real bob: 0
        property real tilt: 0
        readonly property point slot: window.slotPoint()

        z: 10
        height: size
        x: (window.phase === 3 ? slot.x : cx) - width / 2
        y: (window.phase === 3 ? slot.y : fy) + bob
        colour: Colours.palette.m3primary
        rotation: tilt + (window.phase === 3 ? Math.sin(bob / 3 * Math.PI) * 2 : 0)
        transformOrigin: Item.Bottom

        // A gentle bob once it has settled
        SequentialAnimation on bob {
            running: window.phase === 3
            loops: Animation.Infinite

            NumberAnimation {
                from: 0
                to: -3
                duration: 1400
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                from: -3
                to: 0
                duration: 1400
                easing.type: Easing.InOutSine
            }
        }
    }

    SequentialAnimation {
        id: intro

        ScriptAction {
            script: {
                window.cardShown = false;
                flyer.size = window.peekSize;
                flyer.cx = window.width / 2;
                flyer.fy = window.height;
                flyer.tilt = 0;
                window.phase = 1;
            }
        }

        // Only the head (hat and mask) comes up over the edge
        NumberAnimation {
            target: flyer
            property: "fy"
            to: window.height - window.peekSize * 0.4
            duration: 650
            easing.type: Easing.OutBack
        }

        // A look around
        NumberAnimation {
            target: flyer
            property: "tilt"
            to: -9
            duration: 260
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: flyer
            property: "tilt"
            to: 9
            duration: 420
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: flyer
            property: "tilt"
            to: 0
            duration: 260
            easing.type: Easing.InOutSine
        }

        PauseAnimation {
            duration: 200
        }

        ScriptAction {
            script: window.phase = 2
        }

        // Jump: up past its spot while shrinking to card size…
        ParallelAnimation {
            NumberAnimation {
                target: flyer
                property: "fy"
                to: window.slotPoint().y - 40
                duration: 480
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: flyer
                property: "cx"
                to: window.slotPoint().x
                duration: 480
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                target: flyer
                property: "size"
                to: window.cardSize
                duration: 480
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                target: flyer
                property: "tilt"
                to: -8
                duration: 480
                easing.type: Easing.OutQuad
            }
        }

        // …and the card appears around it as it lands
        ScriptAction {
            script: window.cardShown = true
        }

        ParallelAnimation {
            NumberAnimation {
                target: flyer
                property: "fy"
                to: window.slotPoint().y
                duration: 460
                easing.type: Easing.OutBounce
            }
            NumberAnimation {
                target: flyer
                property: "tilt"
                to: 0
                duration: 460
                easing.type: Easing.OutBack
            }
        }

        ScriptAction {
            script: window.phase = 3
        }
    }

    SequentialAnimation {
        id: outro

        ScriptAction {
            script: {
                const slot = window.slotPoint();
                flyer.cx = slot.x;
                flyer.fy = slot.y;
                window.cardShown = false;
                window.phase = 4;
            }
        }

        // A little hop, then down and out of sight
        NumberAnimation {
            target: flyer
            property: "fy"
            to: window.slotPoint().y - 36
            duration: 180
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: flyer
            property: "fy"
            to: window.height + 20
            duration: 520
            easing.type: Easing.InQuad
        }

        ScriptAction {
            script: {
                window.phase = 0;
                if (window.pendingExplore)
                    window.explore();
                else
                    window.dismissed();
            }
        }
    }

    component Feature: RowLayout {
        id: feature

        property string icon
        property string text
        property string note

        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        StyledRect {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 36
            implicitHeight: 36
            radius: Tokens.rounding.full
            color: Colours.tPalette.m3secondaryContainer

            MaterialIcon {
                anchors.centerIn: parent
                text: feature.icon
                color: Colours.palette.m3onSecondaryContainer
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: feature.text
                color: Colours.palette.m3onSurface
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                visible: feature.note.length > 0
                text: feature.note
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.WordWrap
            }
        }
    }
}
