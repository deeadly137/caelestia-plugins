pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

// Row for a result returned by a `launcher-provider` plugin. The host appends the result object to
// the app list; it carries `name`, an optional `description`/`desc`, an optional `icon`, and an
// optional `thumbnail` image URL (falling back to `icon` while loading or on error). Without a
// description the name sits alone, centred on the icon. `actions` adds buttons to the row, shown
// while it is hovered or selected.
Item {
    id: root

    required property var modelData
    required property var screenState

    property bool current: false

    signal activate
    signal actionTriggered(action: var)

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    HoverHandler {
        id: hover
    }

    StateLayer {
        radius: Tokens.rounding.large
        onClicked: root.activate()
    }

    Item {
        id: rowContent

        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small

        Item {
            id: leading

            readonly property string thumbnailSource: String(root.modelData?.thumbnail ?? "")
            readonly property bool hasThumbnail: thumbnailSource.length > 0 && thumb.status === Image.Ready
            readonly property real slotSize: Math.round(rowContent.height * 0.8)

            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: Math.max(icon.implicitWidth, slotSize)
            implicitHeight: Math.max(icon.implicitHeight, slotSize)

            MaterialIcon {
                id: icon

                anchors.centerIn: parent
                visible: !leading.hasThumbnail
                text: root.modelData?.icon ?? "search"
                color: Colours.palette.onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            }

            ClippingRectangle {
                anchors.centerIn: parent
                width: leading.slotSize
                height: leading.slotSize
                radius: Tokens.rounding.small
                color: Colours.tPalette.surfaceContainerHigh
                visible: leading.hasThumbnail

                Image {
                    id: thumb

                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(96, 96)
                    source: leading.thumbnailSource
                }
            }
        }

        Item {
            anchors.left: leading.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.verticalCenter: leading.verticalCenter

            implicitWidth: parent.width - leading.width - actions.width
            implicitHeight: name.implicitHeight + (desc.visible ? desc.implicitHeight : 0)

            StyledText {
                id: name

                text: root.modelData?.name ?? ""
                font: Tokens.font.body.medium
                width: root.width - leading.width - actions.width - Tokens.rounding.extraLargeIncreased - (actions.width > 0 ? Tokens.spacing.small : 0)
                elide: Text.ElideRight
            }

            StyledText {
                id: desc

                visible: text.length > 0
                text: (root.modelData?.description || root.modelData?.desc) ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.outline

                elide: Text.ElideRight
                width: root.width - leading.width - actions.width - Tokens.rounding.extraLargeIncreased - (actions.width > 0 ? Tokens.spacing.small : 0)

                anchors.top: name.bottom
            }
        }

        Row {
            id: actions

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: root.modelData?.actions ?? []

                delegate: IconButton {
                    id: button

                    required property var modelData

                    // An active action (a star that is on) says something about the row, so it stays
                    readonly property bool shown: root.current || hover.hovered || (modelData.active ?? false)

                    type: IconButton.Text
                    icon: modelData.icon ?? "more_horiz"
                    label.fill: modelData.active ? 1 : 0
                    inactiveOnColour: modelData.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                    opacity: shown ? 1 : 0
                    enabled: shown
                    onClicked: root.actionTriggered(modelData)

                    Shortcut {
                        enabled: root.current && root.screenState.launcher && sequence.length > 0
                        sequence: button.modelData.shortcut ?? ""
                        onActivated: root.actionTriggered(button.modelData)
                    }
                }
            }
        }
    }
}
