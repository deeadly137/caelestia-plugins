pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// The maintainer's exclamation mark, in the same single-path cut-line style as the figure.
Item {
    id: root

    property color colour: "black"

    readonly property real designWidth: 40
    readonly property real designHeight: 100
    readonly property string pathData: "M8 6C8 0 32 0 32 6L26.5 64C26 72 14 72 13.5 64Z M10.2 22C14 26.2 26 26.2 29.8 22L29.1 27.4C25.2 31 14.8 31 10.9 27.4Z M30 84C30 89.5228475 25.5228475 94 20 94C14.477152499999999 94 10 89.5228475 10 84C10 78.4771525 14.477152499999999 74 20 74C25.5228475 74 30 78.4771525 30 84Z M26.4 84C26.4 87.5346224 23.5346224 90.4 20 90.4C16.4653776 90.4 13.6 87.5346224 13.6 84C13.6 80.4653776 16.4653776 77.6 20 77.6C23.5346224 77.6 26.4 80.4653776 26.4 84Z M24.4 84C24.4 86.4300529 22.4300529 88.4 20 88.4C17.5699471 88.4 15.6 86.4300529 15.6 84C15.6 81.5699471 17.5699471 79.6 20 79.6C22.4300529 79.6 24.4 81.5699471 24.4 84Z"

    implicitHeight: 60
    implicitWidth: height * designWidth / designHeight

    Shape {
        width: root.designWidth
        height: root.designHeight
        scale: root.height / root.designHeight
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.colour
            fillRule: ShapePath.OddEvenFill
            strokeWidth: -1

            PathSvg {
                path: root.pathData
            }
        }
    }
}
