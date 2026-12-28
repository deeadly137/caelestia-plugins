pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import deeadly137.desktoppet

// Per-screen viewport sprite for a single PetAgent from PetWorld.
// Positioned at global pet coordinates minus this screen's origin, so a pet crossing between
// adjacent monitors is rendered seamlessly across both surfaces at once.
Item {
    id: root

    required property var world
    required property PetAgent pet
    required property string screenName
    required property real screenX
    required property real screenY
    required property real screenWidth
    required property real screenHeight
    required property string imgPath

    // Hosting DesktopPet item that aggregates sprite input regions.
    property var maskHost: null

    readonly property real size: world?.petSize ?? 128
    readonly property bool matchesScope: (world?.sharedMonitors ?? false) || pet.homeScreen === screenName
    readonly property bool overlapsScreen: world !== null && matchesScope && pet.placed && (x + width > 0) && (x < screenWidth) && (y + height > 0) && (y < screenHeight)

    readonly property rect hitBoxFrac: {
        const anim = pet.currentAnim;
        if (anim === "climb")
            return pet.facingRight ? Qt.rect(0.0, 0.08, 0.58, 0.88) : Qt.rect(0.42, 0.08, 0.58, 0.88);
        if (anim === "ceiling")
            return Qt.rect(0.06, 0.34, 0.88, 0.60);
        if (anim === "flat" || anim === "land")
            return Qt.rect(0.06, 0.54, 0.88, 0.46);
        if (anim === "walk" || anim === "sit")
            return Qt.rect(0.10, 0.38, 0.80, 0.62);
        return Qt.rect(0.12, 0.26, 0.76, 0.74);
    }

    readonly property Region inputMask: Region {
        item: root.visible ? hitBox : null
    }

    // Local pointer drag & rub-to-pet tracking.
    property bool pressed: false
    property bool hasDragged: false
    property point pressStart
    property point dragOffset
    property real lastWorldX: 0
    property real lastWorldY: 0
    property real dragVx: 0
    property real dragVy: 0

    property real rubLastX: -1
    property int rubDir: 0
    property int rubFlips: 0
    property double rubWindowStart: 0
    property double rubCooldownUntil: 0

    x: pet.x - screenX
    y: pet.y - screenY
    width: size
    height: size
    visible: overlapsScreen

    Component.onCompleted: {
        if (maskHost)
            maskHost.registerSpriteMask(inputMask);
    }

    Component.onDestruction: {
        if (maskHost)
            maskHost.unregisterSpriteMask(inputMask);
    }

    Connections {
        function onPatCounterChanged(): void {
            if (root.visible)
                squishAnim.restart();
        }

        target: root.pet
    }

    Item {
        id: hitBox

        x: root.hitBoxFrac.x * root.width
        y: root.hitBoxFrac.y * root.height
        width: root.hitBoxFrac.width * root.width
        height: root.hitBoxFrac.height * root.height
    }

    MouseArea {
        id: grabArea

        anchors.fill: hitBox
        hoverEnabled: root.world?.interactionsEnabled ?? true
        cursorShape: root.pet.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onPressed: mouse => {
            if (!root.world)
                return;

            if (mouse.button === Qt.RightButton) {
                if (root.world.interactionsEnabled)
                    root.world.openMenu(root.pet, root.screenName, root.x + hitBox.x + hitBox.width / 2, root.y + hitBox.y);
                return;
            }

            const localX = hitBox.x + mouse.x;
            const localY = hitBox.y + mouse.y;
            root.pressed = true;
            root.hasDragged = false;
            root.pressStart = Qt.point(localX, localY);
            root.dragOffset = Qt.point(localX, localY);
            root.lastWorldX = root.pet.x;
            root.lastWorldY = root.pet.y;
            root.dragVx = 0;
            root.dragVy = 0;
        }

        onPositionChanged: mouse => {
            if (!root.world)
                return;

            const localX = hitBox.x + mouse.x;
            const localY = hitBox.y + mouse.y;

            if (root.pressed) {
                const movedX = localX - root.pressStart.x;
                const movedY = localY - root.pressStart.y;
                if (!root.hasDragged && (movedX * movedX + movedY * movedY) >= 36) {
                    root.hasDragged = true;
                    root.world.beginDrag(root.pet);
                }

                if (!root.hasDragged)
                    return;

                const worldX = root.screenX + root.x + localX - root.dragOffset.x;
                const worldY = root.screenY + root.y + localY - root.dragOffset.y;
                root.dragVx = worldX - root.lastWorldX;
                root.dragVy = worldY - root.lastWorldY;
                root.lastWorldX = worldX;
                root.lastWorldY = worldY;
                root.world.moveDrag(root.pet, worldX, worldY, root.dragVx, root.dragVy);
                return;
            }

            // Gentle hover-rub detection: back-and-forth mouse wiggles across the pet give scratches
            // without triggering on ordinary straight pass-through cursor movement.
            if (!root.world.interactionsEnabled || root.pet.dragging)
                return;

            const now = Date.now();
            if (now < root.rubCooldownUntil)
                return;

            if (root.rubLastX < 0) {
                root.rubLastX = localX;
                root.rubWindowStart = now;
                return;
            }

            const dx = localX - root.rubLastX;
            if (Math.abs(dx) < 5)
                return;

            const dir = dx > 0 ? 1 : -1;
            root.rubLastX = localX;
            if (now - root.rubWindowStart > 750) {
                root.rubFlips = 0;
                root.rubWindowStart = now;
                root.rubDir = dir;
                return;
            }

            if (root.rubDir !== 0 && dir !== root.rubDir) {
                root.rubFlips++;
                if (root.rubFlips >= 3) {
                    root.rubFlips = 0;
                    root.rubCooldownUntil = now + 1400;
                    root.world.petCat(root.pet, 2);
                }
            }
            root.rubDir = dir;
        }

        onExited: {
            root.rubLastX = -1;
            root.rubDir = 0;
            root.rubFlips = 0;
        }

        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton || !root.pressed)
                return;
            root.pressed = false;
            if (root.hasDragged) {
                root.hasDragged = false;
                root.world?.endDrag(root.pet, root.dragVx, root.dragVy, false);
            } else {
                root.world?.endDrag(root.pet, 0, 0, true);
            }
        }

        onCanceled: {
            if (root.pressed) {
                root.pressed = false;
                if (root.hasDragged) {
                    root.hasDragged = false;
                    root.world?.endDrag(root.pet, 0, 0, false);
                }
            }
        }
    }

    Image {
        id: spriteImage

        anchors.fill: parent
        source: {
            const fn = root.world ? root.world.catalog.animFrame(root.pet.currentAnim, root.pet.frameIndex) : "";
            return fn ? "file://" + root.imgPath + fn : "";
        }
        sourceSize.width: 128
        sourceSize.height: 128
        fillMode: Image.PreserveAspectFit
        mirror: root.pet.facingRight

        transform: Scale {
            id: squishScale

            origin.x: spriteImage.width / 2
            origin.y: spriteImage.height
            xScale: 1
            yScale: 1
        }
    }

    SequentialAnimation {
        id: squishAnim

        ParallelAnimation {
            NumberAnimation {
                target: squishScale
                property: "xScale"
                to: 1.12
                duration: 90
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: squishScale
                property: "yScale"
                to: 0.86
                duration: 90
                easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: squishScale
                property: "xScale"
                to: 1
                duration: 200
                easing.type: Easing.OutBack
            }
            NumberAnimation {
                target: squishScale
                property: "yScale"
                to: 1
                duration: 200
                easing.type: Easing.OutBack
            }
        }
    }
}
