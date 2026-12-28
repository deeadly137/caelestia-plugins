pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Scheme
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
    // The "What's new" side of the popup
    property bool whatsNew: false
    // Delayed copies of it for the fades: the bubble's contents come in once the figure has
    // jumped, and the Update available texts once the figure is back in the banner
    property bool newsShown: false
    property bool normalShown: true
    property var info: ({})

    // Sketch style: light fill, black cartoon outline. The "fixed" tone stays light in light and
    // dark schemes alike.
    readonly property color fill: Colours.palette.primaryFixedDim
    readonly property color ink: "black"

    // The peeking figure. The lean pivots on the head, which stays inside the corner while the
    // body swings down past the screen edge.
    readonly property real figureHeight: 200
    readonly property real figureWidth: figureHeight * 359 / 638
    readonly property real lean: rightEdge ? -30 : 30
    // Head (hat and mask) centre within the figure, measured from the traced path
    readonly property real headX: (rightEdge ? 0.55 : 0.45) * figureWidth
    readonly property real headY: 0.22 * figureHeight
    // Where that head centre sits on screen
    readonly property real headScreenX: rightEdge ? width - figureWidth * 0.5 : figureWidth * 0.5
    readonly property real headScreenY: headY + 16 + dragOffset
    readonly property real slideOut: figureWidth * 1.6
    // 0 = in place, 1 = out of sight past the edge
    property real hidden: 1
    // How far the avatar was dragged down its edge. It only moves up and down, and stays on screen.
    property real dragY: 0
    readonly property real peekHeight: headY + 16 + figureHeight * 0.5
    readonly property real maxDragY: Math.max(0, height - peekHeight - 8)
    // A saved position can be too low for a smaller screen
    readonly property real dragOffset: Math.max(0, Math.min(dragY, maxDragY))

    signal updateRequested
    signal pluginsRequested
    signal dotsRequested
    signal dismissed
    // The avatar was dragged to a new height (dragY)
    signal moved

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
        window.whatsNew = false;
        normalDelay.stop();
        window.normalShown = true;
    }

    // Goes away without counting as "Later": after Update now
    function leave(): void {
        window.popupOpen = false;
        window.whatsNew = false;
        outro.notify = false;
        outro.restart();
    }

    function dismiss(): void {
        outro.notify = true;
        window.popupOpen = false;
        window.whatsNew = false;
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
    onWhatsNewChanged: {
        if (window.whatsNew) {
            window.normalShown = false;
            normalDelay.stop();
            newsDelay.restart();
        } else {
            window.newsShown = false;
            newsDelay.stop();
            normalDelay.restart();
        }
    }

    Timer {
        id: newsDelay

        interval: 420
        onTriggered: window.newsShown = window.whatsNew
    }

    Timer {
        id: normalDelay

        // After the figure is back in the banner
        interval: 560
        onTriggered: window.normalShown = !window.whatsNew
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

    // Click target: the corner holding the figure and the mark. A click opens the popup; dragging
    // moves the avatar up or down its edge (never sideways, never off screen).
    Item {
        id: hitArea

        x: window.rightEdge ? bang.x - 6 : 0
        y: window.dragOffset
        width: window.rightEdge ? window.width - x : bang.x + bang.width + 6
        height: window.peekHeight
        enabled: !window.popupOpen

        MouseArea {
            id: dragArea

            property real pressY
            property real startDragY
            property bool dragging

            anchors.fill: parent
            cursorShape: dragArea.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            onPressed: event => {
                // In window coordinates, since the area itself moves while dragging
                dragArea.pressY = dragArea.mapToItem(null, event.x, event.y).y;
                dragArea.startDragY = window.dragOffset;
                dragArea.dragging = false;
            }
            onPositionChanged: event => {
                const delta = dragArea.mapToItem(null, event.x, event.y).y - dragArea.pressY;
                if (!dragArea.dragging && Math.abs(delta) > 6)
                    dragArea.dragging = true;
                if (dragArea.dragging)
                    window.dragY = Math.max(0, Math.min(window.maxDragY, dragArea.startDragY + delta));
            }
            onReleased: {
                if (dragArea.dragging)
                    window.moved();
                else
                    window.openPopup();
                dragArea.dragging = false;
            }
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

        // false: leaving after Update now, which is not a dismissal
        property bool notify: true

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
                if (outro.notify)
                    window.dismissed();
            }
        }
    }

    // The popup, in the same top corner. "What's new" turns it around: the letters fade out, the
    // figure jumps out of the banner and lands at the bottom, and the banner becomes a speech
    // bubble with the latest changes.
    StyledRect {
        id: popup

        readonly property real pad: Tokens.padding.large
        readonly property real bannerHeight: 136
        // The figure standing at the bottom in "What's new"
        readonly property real standHeight: 150
        readonly property real bubbleHeight: Math.max(96, changesColumn.implicitHeight + Tokens.padding.large * 2)
        readonly property real newsHeight: pad + bubbleHeight + 26 + standHeight + pad
        readonly property real normalHeight: normalContent.implicitHeight + pad * 2
        // Room above the banner for the hop out of it
        readonly property real headroom: 24

        focus: window.popupOpen
        anchors.top: parent.top
        anchors.topMargin: Tokens.padding.large + Math.max(0, Math.min(window.dragOffset, window.height - popup.implicitHeight - Tokens.padding.large * 2))
        anchors.right: window.rightEdge ? parent.right : undefined
        anchors.left: window.rightEdge ? undefined : parent.left
        anchors.rightMargin: window.rightEdge ? Tokens.padding.large : 0
        anchors.leftMargin: window.rightEdge ? 0 : Tokens.padding.large
        implicitWidth: 410
        implicitHeight: window.whatsNew ? newsHeight : normalHeight
        radius: Tokens.rounding.extraLarge
        color: Colours.tPalette.surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colours.palette.outlineVariant, 0.6)
        opacity: window.popupOpen ? 1 : 0
        scale: window.popupOpen ? 1 : 0.94
        transformOrigin: window.rightEdge ? Item.TopRight : Item.TopLeft
        visible: opacity > 0
        enabled: window.popupOpen

        Keys.onEscapePressed: {
            if (window.whatsNew)
                window.whatsNew = false;
            else
                window.closePopup();
        }

        Behavior on implicitHeight {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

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

        // Update available: message, plugin updates and the buttons, under the banner
        ColumnLayout {
            id: normalContent

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: popup.pad
            spacing: Tokens.spacing.medium
            opacity: window.normalShown ? 1 : 0
            enabled: !window.whatsNew
            visible: opacity > 0

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            // Room for the banner, which is drawn on its own so it can turn into the bubble
            Item {
                Layout.fillWidth: true
                implicitHeight: popup.bannerHeight
            }

            StyledText {
                Layout.fillWidth: true
                visible: (window.info.message ?? "").length > 0
                text: window.info.message ?? ""
                color: Colours.palette.onSurface
                wrapMode: Text.WordWrap
            }

            // Plugin updates share the popup when there are any
            StyledRect {
                Layout.fillWidth: true
                visible: (window.info.pluginCount ?? 0) > 0
                implicitHeight: pluginRow.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.large
                color: Colours.tPalette.surfaceContainerHigh

                RowLayout {
                    id: pluginRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.small
                    anchors.leftMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        text: "extension"
                        color: Colours.palette.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: (window.info.pluginCount ?? 0) === 1 ? qsTr("1 plugin update is ready") : qsTr("%1 plugin updates are ready").arg(window.info.pluginCount ?? 0)
                        color: Colours.palette.onSurface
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

            // Offers to move the dots to another branch
            StyledRect {
                Layout.fillWidth: true
                visible: (window.info.dotsBranch ?? "").length > 0
                implicitHeight: dotsRow.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.large
                color: Colours.tPalette.surfaceContainerHigh

                RowLayout {
                    id: dotsRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.small
                    anchors.leftMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        text: "alt_route"
                        color: Colours.palette.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Your dots are on %1").arg(window.info.dotsBranch ?? "")
                        color: Colours.palette.onSurface
                        wrapMode: Text.WordWrap
                    }

                    TextButton {
                        text: qsTr("Switch to %1").arg(window.info.dotsTarget ?? "")
                        type: TextButton.Tonal
                        onClicked: {
                            window.dotsRequested();
                            window.leave();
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
                    visible: (window.info.changes ?? []).length > 0
                    text: qsTr("What's new")
                    type: TextButton.Tonal
                    onClicked: window.whatsNew = true
                }

                IconTextButton {
                    visible: (window.info.headSha ?? "").length > 0
                    icon: "system_update"
                    text: qsTr("Update now")
                    type: IconTextButton.Filled
                    onClicked: {
                        window.updateRequested();
                        window.leave();
                    }
                }
            }
        }

        // The bubble's tail, pointing down at the figure
        StyledRect {
            width: 22
            height: 22
            x: window.rightEdge ? popup.width - popup.pad - figureSlot.width * 0.55 - width / 2 - 14 : popup.pad + figureSlot.width * 0.55 - width / 2 + 14
            y: popup.pad + banner.height - height / 2 - 2
            rotation: 45
            color: banner.color
            opacity: window.newsShown ? 1 : 0
            scale: window.newsShown ? 1 : 0.3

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
        }

        // The banner: the figure's box in Update available, the speech bubble in What's new
        StyledRect {
            id: banner

            x: popup.pad
            y: popup.pad
            width: popup.width - popup.pad * 2
            height: window.whatsNew ? popup.bubbleHeight : popup.bannerHeight
            radius: Tokens.rounding.large
            color: Colours.tPalette.primaryContainer

            Behavior on height {
                Anim {
                    type: Anim.DefaultSpatial
                }
            }

            ColumnLayout {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: window.rightEdge ? Tokens.padding.large : figureSlot.width + popupBang.width + Tokens.padding.large * 2
                anchors.rightMargin: window.rightEdge ? figureSlot.width + popupBang.width + Tokens.padding.large * 2 : Tokens.padding.large
                spacing: 0
                opacity: window.normalShown ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: window.info.title ?? qsTr("Update available")
                    font: Tokens.font.title.builders.medium.weight(Font.DemiBold).build()
                    color: Colours.palette.onPrimaryContainer
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: (window.info.versionLine ?? "").length > 0
                    text: window.info.versionLine ?? ""
                    color: Qt.alpha(Colours.palette.onPrimaryContainer, 0.8)
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }
            }

            // The latest changes, said by the figure
            ColumnLayout {
                id: changesColumn

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.small
                opacity: window.newsShown ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Here's what's new:")
                    font: Tokens.font.title.builders.small.weight(Font.DemiBold).build()
                    color: Colours.palette.onPrimaryContainer
                }

                Repeater {
                    model: (window.info.changes ?? []).slice(0, 4)

                    RowLayout {
                        id: change

                        required property string modelData

                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        StyledRect {
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 7
                            implicitWidth: 6
                            implicitHeight: 6
                            radius: 3
                            color: Colours.palette.primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: change.modelData
                            color: Colours.palette.onPrimaryContainer
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }

        // The figure's stage: clipped to the banner in Update available, so only the waist up
        // shows, and to the whole popup while it jumps out and stands at the bottom
        Item {
            id: stage

            x: popup.pad
            y: popup.pad - popup.headroom
            width: popup.width - popup.pad * 2
            height: (window.whatsNew || figureMove.running || figureBack.running ? popup.height - popup.pad * 2 : popup.bannerHeight) + popup.headroom
            clip: true

            Mascot {
                id: bust

                property real rise: window.popupOpen ? 0 : 1
                // Added to y: the hop out of the banner
                property real lift: 0
                property real baseX: window.rightEdge ? stage.width - width - Tokens.padding.small : Tokens.padding.small
                property real baseY: popup.headroom + 12

                x: baseX
                y: baseY + lift + rise * 140
                height: 180
                mirrored: window.rightEdge
                colour: window.fill
                outlineColour: window.ink
                outlineWidth: 3
                rotation: window.rightEdge ? -6 : 6
                transformOrigin: Item.Bottom

                states: State {
                    name: "standing"
                    when: window.whatsNew

                    PropertyChanges {
                        bust.baseX: window.rightEdge ? stage.width - bust.width - 6 : 6
                        bust.baseY: popup.newsHeight - popup.pad * 2 + popup.headroom - popup.standHeight
                        bust.height: popup.standHeight
                        bust.rotation: 0
                    }
                }

                transitions: [
                    Transition {
                        id: figureMove

                        to: "standing"

                        SequentialAnimation {
                            // Up out of the box…
                            NumberAnimation {
                                target: bust
                                property: "lift"
                                to: -34
                                duration: 220
                                easing.type: Easing.OutQuad
                            }
                            // …and down to the bottom, landing with a little bounce
                            ParallelAnimation {
                                NumberAnimation {
                                    target: bust
                                    property: "lift"
                                    to: 0
                                    duration: 260
                                    easing.type: Easing.InQuad
                                }
                                NumberAnimation {
                                    target: bust
                                    properties: "baseX,rotation,height"
                                    duration: 420
                                    easing.type: Easing.InOutQuad
                                }
                                NumberAnimation {
                                    target: bust
                                    property: "baseY"
                                    duration: 520
                                    easing.type: Easing.OutBounce
                                }
                            }
                        }
                    },
                    Transition {
                        id: figureBack

                        to: ""

                        SequentialAnimation {
                            NumberAnimation {
                                target: bust
                                property: "lift"
                                to: -30
                                duration: 200
                                easing.type: Easing.OutQuad
                            }
                            ParallelAnimation {
                                NumberAnimation {
                                    target: bust
                                    property: "lift"
                                    to: 0
                                    duration: 300
                                    easing.type: Easing.InOutQuad
                                }
                                NumberAnimation {
                                    target: bust
                                    properties: "baseX,baseY,rotation,height"
                                    duration: 360
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }
                    }
                ]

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
                opacity: (1 - bust.rise) * (window.normalShown ? 1 : 0)
                colour: window.fill
                outlineColour: window.ink
                outlineWidth: 2.5
                rotation: window.rightEdge ? -14 : 14

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }
        }

        // Where the figure stands, for the tail and the buttons beside it
        Item {
            id: figureSlot

            width: popup.standHeight * 359 / 638
        }

        // What's new: back, or update straight away, beside the standing figure
        RowLayout {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: popup.pad
            anchors.left: window.rightEdge ? parent.left : undefined
            anchors.right: window.rightEdge ? undefined : parent.right
            anchors.leftMargin: popup.pad
            anchors.rightMargin: popup.pad
            spacing: Tokens.spacing.small
            opacity: window.newsShown ? 1 : 0
            enabled: window.whatsNew
            visible: opacity > 0

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            TextButton {
                text: qsTr("Back")
                type: TextButton.Tonal
                onClicked: window.whatsNew = false
            }

            IconTextButton {
                visible: (window.info.headSha ?? "").length > 0
                icon: "system_update"
                text: qsTr("Update now")
                type: IconTextButton.Filled
                onClicked: {
                    window.updateRequested();
                    window.leave();
                }
            }
        }
    }
}
