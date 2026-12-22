pragma ComponentBehavior: Bound

// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0), modules/dashboard/dash/MediaShapes.qml:
// the shapes dancing behind the media card's cover.

import QtQuick
import Quickshell
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import Caelestia.Services
import Caelestia.State
import qs.services

Item {
    id: root

    property bool forceEnabled: false
    // vacuited's dashboard settings (both off there by default)
    property bool syncToBeat: false
    property bool randomColours: false
    readonly property bool activeVisuals: root.visible && root.forceEnabled && !RuntimeState.gameMode

    readonly property list<int> shapeTiers: [MaterialShape.Circle, MaterialShape.Cookie4Sided, MaterialShape.Cookie6Sided, MaterialShape.Cookie7Sided, MaterialShape.Cookie9Sided, MaterialShape.Cookie12Sided]

    readonly property list<string> colorPool: [Colours.palette.primary, Colours.palette.secondary, Colours.palette.tertiary, Colours.palette.primaryContainer, Colours.palette.secondaryContainer, Colours.palette.tertiaryContainer, Colours.palette.error]

    Loader {
        active: root.activeVisuals
        sourceComponent: Component {
            ServiceRef {
                service: Audio.cava
            }
        }
    }

    MaterialShape {
        id: materialShape

        anchors.centerIn: parent
        implicitSize: Math.min(parent.width, parent.height) * 0.8

        shape: root.shapeTiers[0]
        color: Colours.palette.primary

        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }

        function morph() {
            if (root.activeVisuals) {
                if (root.syncToBeat) {
                    materialShape.shape = root.shapeTiers[Math.floor(Math.random() * root.shapeTiers.length)];
                } else {
                    let bassValue = 0;
                    if (Audio.cava && Audio.cava.values && Audio.cava.values.length > 2) {
                        bassValue = (Audio.cava.values[0] + Audio.cava.values[1] + Audio.cava.values[2]) / 3.0;
                    }
                    bassValue = Math.min(1.0, bassValue * 1.3);
                    let tier = Math.floor(bassValue * root.shapeTiers.length);
                    if (tier >= root.shapeTiers.length)
                        tier = root.shapeTiers.length - 1;
                    if (tier < 0)
                        tier = 0;
                    materialShape.shape = root.shapeTiers[tier];
                }

                if (root.randomColours) {
                    materialShape.color = root.colorPool[Math.floor(Math.random() * root.colorPool.length)];
                } else {
                    materialShape.color = Colours.palette.primary;
                }
                materialShape.rotation = Math.random() * 360;
                beatAnim.restart();
            }
        }

        property real speedMultiplier: root.syncToBeat ? (Config.general.mediaGifSpeedAdjustment / 300) : 1.0

        Timer {
            running: root.activeVisuals && (Players.active?.isPlaying ?? false)
            repeat: true
            interval: (60000 / Math.max(1, Audio.beatTracker.bpm > 0 ? Audio.beatTracker.bpm : 120)) * materialShape.speedMultiplier
            onTriggered: materialShape.morph()
        }

        Connections {
            target: Audio.beatTracker
            function onBeat(bpm) {
                materialShape.morph();
            }
        }

        Behavior on rotation {
            NumberAnimation {
                duration: 250 * materialShape.speedMultiplier
                easing.type: Easing.OutElastic
            }
        }

        SequentialAnimation on scale {
            id: beatAnim
            running: false
            NumberAnimation {
                to: 1.15
                duration: 80 * materialShape.speedMultiplier
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                to: 1.0
                duration: 170 * materialShape.speedMultiplier
                easing.type: Easing.InOutQuad
            }
        }
    }
}
