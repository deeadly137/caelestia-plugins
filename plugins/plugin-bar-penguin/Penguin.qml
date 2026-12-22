pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Scheme
import qs.components
import qs.services

// A front-facing penguin drawn from rounded rectangles on a 32×32 grid and scaled to `size`.
// `mood` is "sleep", "walk" or "run"; `hop()` makes it jump once.
Item {
    id: root

    property string mood: "sleep"
    property bool classic: false
    property real size: 32

    readonly property real u: size / 32
    readonly property color bodyColour: classic ? "#1d1d22" : Colours.palette.primaryContainer
    readonly property color bellyColour: classic ? "#f4f4f0" : Colours.palette.onPrimaryContainer
    readonly property color beakColour: classic ? "#f2a72a" : Colours.palette.tertiary
    readonly property color outline: classic ? Qt.alpha(Colours.palette.outline, 0.9) : "transparent"

    // Waddle: one cycle per `period` ms; side-to-side tilt and alternating feet
    readonly property int period: mood === "run" ? 320 : 760
    readonly property real tilt: mood === "run" ? 11 : 7
    property real phase: 0
    readonly property real swing: Math.sin(phase * 2 * Math.PI)
    property real breath: 0
    property real hopOffset: 0

    function hop(): void {
        hopAnim.restart();
    }

    implicitWidth: size
    implicitHeight: size

    NumberAnimation on phase {
        running: root.mood !== "sleep" && root.visible
        from: 0
        to: 1
        duration: root.period
        loops: Animation.Infinite
    }

    SequentialAnimation on breath {
        running: root.mood === "sleep" && root.visible
        loops: Animation.Infinite

        NumberAnimation {
            to: 1
            duration: 1800
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            to: 0
            duration: 1800
            easing.type: Easing.InOutSine
        }
    }

    SequentialAnimation {
        id: hopAnim

        NumberAnimation {
            target: root
            property: "hopOffset"
            to: -6
            duration: 150
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "hopOffset"
            to: 0
            duration: 220
            easing.type: Easing.OutBounce
        }
    }

    Item {
        id: figure

        width: 32
        height: 32
        scale: root.u
        transformOrigin: Item.TopLeft
        y: (root.hopOffset + (root.mood === "sleep" ? 0 : -Math.abs(root.swing) * (root.mood === "run" ? 1.6 : 0.8))) * root.u

        // Everything but the feet tilts around the feet
        Item {
            anchors.fill: parent
            rotation: root.mood === "sleep" ? 0 : root.swing * root.tilt
            transformOrigin: Item.Bottom
            transform: Scale {
                origin.x: 16
                origin.y: 30
                yScale: root.mood === "sleep" ? 0.9 + root.breath * 0.04 : 1
                xScale: root.mood === "sleep" ? 1.04 : 1
            }

            // Flippers: down while walking, raised and flapping while running
            Part {
                x: 4
                y: 13
                w: 4.5
                h: 11
                colour: root.bodyColour
                transformOrigin: Item.Top
                rotation: root.mood === "run" ? 55 + root.swing * 20 : (root.mood === "walk" ? 18 + root.swing * 6 : 10)
            }
            Part {
                x: 23.5
                y: 13
                w: 4.5
                h: 11
                colour: root.bodyColour
                transformOrigin: Item.Top
                rotation: root.mood === "run" ? -55 + root.swing * 20 : (root.mood === "walk" ? -18 + root.swing * 6 : -10)
            }

            Part {
                x: 6.5
                y: 4
                w: 19
                h: 25.5
                colour: root.bodyColour
                border.width: root.classic ? 0.6 : 0
                border.color: root.outline
            }
            Part {
                x: 10
                y: 12
                w: 12
                h: 16.5
                colour: root.bellyColour
            }

            // Eyes: open while awake, closed lines while asleep
            Repeater {
                model: [12, 17]

                Item {
                    id: eye

                    required property real modelData

                    x: eye.modelData
                    y: 7.5
                    width: 3.6
                    height: 4.6

                    Part {
                        visible: root.mood !== "sleep"
                        w: parent.width
                        h: parent.height
                        colour: root.bellyColour

                        Part {
                            x: 1.4 + (root.mood === "run" ? 0.4 : root.swing * 0.3)
                            y: 1.6
                            w: 1.7
                            h: 2.2
                            colour: root.bodyColour
                        }
                    }

                    Part {
                        visible: root.mood === "sleep"
                        y: 2.6
                        w: parent.width
                        h: 0.9
                        colour: root.bellyColour
                    }
                }
            }

            Part {
                x: 13
                y: 12.5 + (root.mood === "sleep" ? 0.4 : 0)
                w: 6
                h: 3
                colour: root.beakColour
            }
        }

        // Feet stay on the ground and take turns lifting
        Part {
            x: 8.5
            y: 28.5 - (root.mood === "sleep" ? 0 : Math.max(0, root.swing) * (root.mood === "run" ? 2.2 : 1.3))
            w: 7
            h: 3
            colour: root.beakColour
        }
        Part {
            x: 16.5
            y: 28.5 - (root.mood === "sleep" ? 0 : Math.max(0, -root.swing) * (root.mood === "run" ? 2.2 : 1.3))
            w: 7
            h: 3
            colour: root.beakColour
        }

        // Floating z's while asleep
        Repeater {
            model: 3

            StyledText {
                id: zed

                required property int index
                property real t: 0

                x: 24 + zed.t * 5
                y: 6 - zed.t * 9
                visible: root.mood === "sleep"
                opacity: zed.t < 0.15 ? zed.t / 0.15 : 1 - (zed.t - 0.15) / 0.85
                text: "z"
                color: Colours.palette.onSurfaceVariant
                font.pixelSize: 6 + zed.t * 3
                font.weight: Font.DemiBold

                SequentialAnimation on t {
                    running: root.mood === "sleep" && root.visible
                    loops: Animation.Infinite

                    PauseAnimation {
                        duration: zed.index * 900
                    }
                    NumberAnimation {
                        from: 0
                        to: 1
                        duration: 2700
                    }
                    PauseAnimation {
                        duration: (2 - zed.index) * 900
                    }
                }
            }
        }
    }

    component Part: Rectangle {
        property real w: 1
        property real h: 1
        property color colour: "black"

        width: w
        height: h
        radius: Math.min(w, h) / 2
        color: colour
        antialiasing: true
    }
}
