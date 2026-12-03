pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// The maintainer's exclamation mark: a chunky tapered bar and a round dot, drawn like the figure
// in the maintainer's sketch (light fill, dark cartoon outline).
Item {
    id: root

    property color colour: "black"
    property color outlineColour: "black"
    property real outlineWidth: 0

    readonly property real designWidth: 40
    readonly property real designHeight: 100
    readonly property string pathData: "M8 13C8 1.5 32 1.5 32 13L25.4 61.5C24.8 69 15.2 69 14.6 61.5Z M29.5 85C29.5 90.25 25.25 94.5 20 94.5C14.75 94.5 10.5 90.25 10.5 85C10.5 79.75 14.75 75.5 20 75.5C25.25 75.5 29.5 79.75 29.5 85Z"

    implicitHeight: 60
    implicitWidth: height * designWidth / designHeight

    Shape {
        width: root.designWidth
        height: root.designHeight
        scale: root.height / root.designHeight
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        // Outline: the same shape grown by `outlineWidth` pixels, behind the fill
        ShapePath {
            fillColor: root.outlineWidth > 0 ? root.outlineColour : "transparent"
            strokeColor: root.outlineWidth > 0 ? root.outlineColour : "transparent"
            strokeWidth: root.outlineWidth > 0 ? root.outlineWidth * 2 * root.designHeight / Math.max(1, root.height) : -1
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: root.pathData
            }
        }

        ShapePath {
            fillColor: root.colour
            strokeWidth: -1

            PathSvg {
                path: root.pathData
            }
        }
    }
}
