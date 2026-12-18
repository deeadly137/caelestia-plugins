// What the dashboard-tab slot instantiates. The stock Dash has required properties and reads
// `screenState` while it is created, but the slot host assigns both properties after creation.
// So this plain wrapper waits for them, then creates Dash with them.
import QtQuick
import evergreenpro.dashplus

Item {
    id: root

    property var plus
    property var screenState
    property var facePicker

    implicitWidth: loader.item?.implicitWidth ?? 0
    implicitHeight: loader.item?.implicitHeight ?? 0

    Loader {
        id: loader

        anchors.fill: parent
        active: root.screenState !== null && root.screenState !== undefined && root.facePicker !== null && root.facePicker !== undefined

        sourceComponent: Dash {
            plus: root.plus
            screenState: root.screenState
            facePicker: root.facePicker
        }
    }
}
