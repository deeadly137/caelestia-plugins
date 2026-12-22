pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services
import deeadly137.nebulawidgets

// Widget manager for Nexus → Wallpaper & style → Widgets. Adding, enabling and removing lives
// here; each widget's options open from a right click (or its tune handle in edit mode).
ColumnLayout {
    id: root

    property string selectedScreen: Config.screen || (Quickshell.screens[0]?.name ?? "")

    spacing: Tokens.spacing.extraSmall / 2

    Connections {
        target: Quickshell

        function onScreensChanged(): void {
            if (!Quickshell.screens.some(s => s.name === root.selectedScreen))
                root.selectedScreen = Config.screen || (Quickshell.screens[0]?.name ?? "");
        }
    }

    StyledRect {
        Layout.fillWidth: true
        Layout.bottomMargin: Tokens.spacing.small
        implicitHeight: editRow.implicitHeight + Tokens.padding.large * 2
        color: Colours.tPalette.surfaceContainer
        radius: Tokens.rounding.medium

        RowLayout {
            id: editRow

            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.medium

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    text: "Edit layout"
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Drag widgets to move them (they snap to each other and the screen centre; hold Shift to place freely), drag the corner handle to resize. Click the empty desktop when you are done."
                    color: Colours.palette.outline
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }
            }

            StyledSwitch {
                checked: Widgets.editing
                onToggled: Widgets.editing = checked
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: Tokens.spacing.small
        visible: Quickshell.screens.length > 1
        spacing: Tokens.spacing.small

        StyledText {
            text: "Monitor"
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.label.small
        }

        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: Quickshell.screens

                IconTextButton {
                    required property ShellScreen modelData

                    icon: "monitor"
                    text: modelData.name
                    type: root.selectedScreen === modelData.name ? IconTextButton.Filled : IconTextButton.Tonal
                    onClicked: root.selectedScreen = modelData.name
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: Widgets.loadError.length > 0
        text: `The widget file could not be read (${Widgets.loadError}), so it is not being changed. Fix or move ~/.local/state/caelestia/nebulawidgets.json and restart the shell.`
        color: Colours.palette.error
        font: Tokens.font.body.small
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: Widgets.idModel

        delegate: StyledRect {
            id: row

            required property string modelData

            readonly property var cfg: Widgets.get(modelData) ?? ({})

            Layout.fillWidth: true
            visible: Quickshell.screens.length <= 1 || !cfg.screen || cfg.screen === root.selectedScreen
            implicitHeight: rowLayout.implicitHeight + Tokens.padding.medium * 2
            color: Colours.tPalette.surfaceContainer
            radius: Tokens.rounding.medium

            RowLayout {
                id: rowLayout

                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.medium
                anchors.rightMargin: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                MaterialShape {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    shape: MaterialShape[row.cfg.shape ?? "Circle"] ?? MaterialShape.Circle
                    color: Widgets.palette(row.cfg.color).fill
                    opacity: row.cfg.enabled === true ? 1 : 0.4
                    animationDuration: Tokens.anim.durations.expressiveSlowEffects
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: Widgets.label(row.cfg)
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: `${Widgets.types[row.cfg.type]?.title ?? row.cfg.type} · ${row.cfg.screen ?? ""}`
                        color: Colours.palette.outline
                        font: Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                }

                IconButton {
                    implicitWidth: 36
                    implicitHeight: 36
                    visible: Quickshell.screens.length > 1
                    type: IconButton.Text
                    icon: "move_down"
                    onClicked: Widgets.moveToNextScreen(row.modelData)
                }

                IconButton {
                    implicitWidth: 36
                    implicitHeight: 36
                    type: IconButton.Text
                    icon: "delete"
                    onClicked: Widgets.remove(row.modelData)
                }

                StyledSwitch {
                    checked: row.cfg.enabled === true
                    onToggled: Widgets.update(row.modelData, { enabled: checked })
                }
            }
        }
    }

    StyledRect {
        Layout.fillWidth: true
        visible: !Widgets.list.some(w => Quickshell.screens.length <= 1 || !w.screen || w.screen === root.selectedScreen)
        implicitHeight: emptyText.implicitHeight + Tokens.padding.large * 2
        color: Colours.tPalette.surfaceContainer
        radius: Tokens.rounding.medium

        StyledText {
            id: emptyText

            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - Tokens.padding.large * 2)
            text: "No widgets yet. Add one below, then right-click it on the desktop to change it."
            color: Colours.palette.outline
            font: Tokens.font.body.small
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }
    }

    StyledText {
        Layout.topMargin: Tokens.spacing.medium
        text: "Add widget"
        font: Tokens.font.title.small
    }

    Flow {
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        spacing: Tokens.spacing.small

        Repeater {
            model: Widgets.available(root.selectedScreen)

            IconTextButton {
                required property var modelData

                icon: modelData.icon
                text: modelData.title
                type: IconTextButton.Tonal
                onClicked: Widgets.add(modelData.key, root.selectedScreen ? { screen: root.selectedScreen } : {})
            }
        }
    }
}
