// Audio popout from vacuited's shell (GPL-3.0): output/input devices next to a tall volume slider
// and a volume slider per playing app. It replaces the stock popout because its `entry` is "audio".
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services
import qs.utils

ColumnLayout {
    id: root

    // Injected by the popout host; used for "Open settings"
    property var popouts: null

    readonly property var shownStreams: Audio.streams.filter(stream => !root.isHiddenStream(stream))

    // The shell's own sounds and wallpaper players are not apps the user wants to mix
    function isHiddenStream(stream: PwNode): bool {
        if (!stream)
            return true;

        const fields = [Audio.getStreamName(stream), stream.properties?.["application.name"], stream.name, stream.properties?.["application.process.binary"]].map(value => String(value ?? "").toLowerCase());
        const binary = String(stream.properties?.["application.process.binary"] ?? "").toLowerCase();
        const mediaName = String(stream.properties?.["media.name"] ?? "").toLowerCase();
        const nodeName = String(stream.name ?? "").toLowerCase();

        const internal = fields.some(value => value.includes("quickshell") || value.includes("caelestia"));
        const wallpaper = fields.some(value => value.includes("wallpaper") || value.includes("skwd") || value.includes("mpvpaper")) || mediaName.includes(" - mpv") || (nodeName === "mpv" && binary !== "mpv");
        return internal || wallpaper;
    }

    function streamIcon(stream: PwNode): string {
        const fallback = Quickshell.iconPath("audio-x-generic");
        if (!stream)
            return fallback;

        const iconName = stream.properties?.["application.icon-name"];
        if (iconName && Quickshell.iconPath(iconName, true))
            return Quickshell.iconPath(iconName);

        const names = [stream.properties?.["application.process.binary"], stream.properties?.["application.name"] || stream.description || stream.name];
        for (const name of names) {
            const entry = name ? DesktopEntries.heuristicLookup(name) : null;
            if (entry?.icon && Quickshell.iconPath(entry.icon, true))
                return Quickshell.iconPath(entry.icon);
        }
        return fallback;
    }

    implicitWidth: 340
    spacing: Tokens.spacing.medium

    ButtonGroup {
        id: sinks
    }

    ButtonGroup {
        id: sources
    }

    StyledText {
        Layout.topMargin: Tokens.padding.medium
        Layout.leftMargin: Tokens.padding.small
        text: qsTr("Audio")
        font.weight: 500
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            DeviceList {
                title: qsTr("Output device")
                nodes: Audio.sinks
                current: Audio.sink
                group: sinks
                onSelected: node => Audio.setAudioSink(node)
            }

            DeviceList {
                title: qsTr("Input device")
                nodes: Audio.sources
                current: Audio.source
                group: sources
                onSelected: node => Audio.setAudioSource(node)
            }
        }

        CustomMouseArea {
            function onWheel(event: WheelEvent): void {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            Layout.fillHeight: true
            Layout.preferredWidth: Tokens.sizes.osd.sliderWidth
            implicitWidth: Tokens.sizes.osd.sliderWidth
            acceptedButtons: Qt.NoButton

            FilledSlider {
                anchors.fill: parent

                icon: Icons.getVolumeIcon(value, Audio.muted)
                value: Audio.volume
                to: GlobalConfig.services.maxVolume
                enableIconTap: true

                onIconTapped: Audio.setStreamMuted(Audio.sink, !Audio.muted)
                onMoved: Audio.setVolume(value)
            }
        }
    }

    StyledRect {
        Layout.fillWidth: true
        visible: root.shownStreams.length > 0
        implicitHeight: appLayout.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.medium
        color: Colours.tPalette.surfaceContainer
        clip: true

        ColumnLayout {
            id: appLayout

            width: parent.width - Tokens.padding.medium * 2
            x: Tokens.padding.medium
            y: Tokens.padding.medium
            spacing: Tokens.spacing.medium

            Repeater {
                model: ScriptModel {
                    values: root.shownStreams
                }

                RowLayout {
                    id: streamRow

                    required property PwNode modelData

                    readonly property bool muted: streamRow.modelData?.audio?.muted ?? false

                    Layout.fillWidth: true
                    spacing: Tokens.spacing.medium

                    ColouredIcon {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        source: root.streamIcon(streamRow.modelData)
                        colour: Colours.palette.secondary
                        layer.enabled: Config.bar.tray.recolour
                        opacity: streamRow.muted ? 0.38 : 1

                        TapHandler {
                            onTapped: Audio.setStreamMuted(streamRow.modelData, !streamRow.muted)
                        }
                    }

                    CustomMouseArea {
                        function onWheel(event: WheelEvent): void {
                            const step = GlobalConfig.services.audioIncrement;
                            const volume = streamRow.modelData?.audio?.volume ?? 0;
                            if (event.angleDelta.y > 0)
                                Audio.setStreamVolume(streamRow.modelData, Math.min(GlobalConfig.services.maxVolume, volume + step));
                            else if (event.angleDelta.y < 0)
                                Audio.setStreamVolume(streamRow.modelData, Math.max(0, volume - step));
                        }

                        Layout.fillWidth: true
                        implicitHeight: Tokens.padding.medium * 2
                        acceptedButtons: Qt.NoButton

                        StyledSlider {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            implicitHeight: parent.implicitHeight

                            radius: Tokens.rounding.small
                            value: streamRow.modelData?.audio?.volume ?? 0
                            enabled: !streamRow.muted
                            onInteraction: v => Audio.setStreamVolume(streamRow.modelData, v)
                        }
                    }
                }
            }
        }
    }

    IconTextButton {
        Layout.fillWidth: true
        inactiveColour: Colours.palette.primaryContainer
        inactiveOnColour: Colours.palette.onPrimaryContainer
        verticalPadding: Tokens.padding.small
        text: qsTr("Open settings")
        icon: "settings"

        onClicked: root.popouts?.detachRequested("audio")
    }

    component DeviceList: StyledRect {
        id: list

        required property string title
        required property var nodes
        required property var current
        required property ButtonGroup group

        signal selected(node: PwNode)

        Layout.fillWidth: true
        implicitWidth: listLayout.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: listLayout.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.medium
        color: Colours.tPalette.surfaceContainer
        clip: true

        ColumnLayout {
            id: listLayout

            width: parent.width - Tokens.padding.medium * 2
            x: Tokens.padding.medium
            y: Tokens.padding.medium
            spacing: Tokens.spacing.medium

            StyledText {
                text: list.title
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
            }

            Repeater {
                model: list.nodes

                StyledRadioButton {
                    required property PwNode modelData

                    Layout.fillWidth: true
                    ButtonGroup.group: list.group
                    checked: list.current?.id === modelData.id
                    onClicked: list.selected(modelData)
                    text: modelData.description
                }
            }
        }
    }
}
