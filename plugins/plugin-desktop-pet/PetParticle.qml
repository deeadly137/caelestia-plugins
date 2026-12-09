import QtQuick

QtObject {
    id: root

    property int particleId: 0
    property string icon: "favorite"
    property string colorRole: "primary"

    // Global logical desktop coordinates.
    property real x: 0
    property real y: 0
    property real vx: 0
    property real vy: -1.4
    property real opacity: 1
    property real scale: 1
    property real age: 0
    property real lifetime: 1.15
}
