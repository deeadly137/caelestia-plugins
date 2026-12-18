import QtQuick

QtObject {
    id: root

    property int treatId: 0
    property string homeScreen: ""
    property string kind: "donut"
    property string anim: "donut"

    // Global logical desktop coordinates of the treat's center-bottom anchor.
    property real x: 0
    property real y: 0
    property real vy: 0
    property bool onGround: false

    // Remaining eating time in seconds; decrements while at least one pet is eating it.
    property real remainingSec: 3.4
    property double createdAt: 0
}
