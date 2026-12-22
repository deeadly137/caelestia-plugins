pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.services
import qs.utils
import qs.modules.bar.components.status

StyledRect {
    id: root

    property color colour: Colours.palette.secondary
    readonly property alias items: iconColumn

    readonly property int spacing: Tokens.spacing.medium / 2
    readonly property bool isHorizontal: Hooks.barPosition(Config) === "top" || Hooks.barPosition(Config) === "bottom"

    // Index of the first/last entry that isn't collapsed, for edge margin gating
    readonly property int firstPresent: {
        const values = model.values;
        for (let i = 0; i < values.length; i++)
            if (!collapsed(values[i]))
                return i;
        return -1;
    }
    readonly property int lastPresent: {
        const values = model.values;
        for (let i = values.length - 1; i >= 0; i--)
            if (!collapsed(values[i]))
                return i;
        return -1;
    }

    // Entries that can shrink to nothing, spacing included
    function collapsed(entry: var): bool {
        if (entry.id === "lockStatus")
            return !Hypr.capsLock && !Hypr.numLock;
        return false;
    }

    color: Colours.tPalette.surfaceContainer
    radius: Tokens.rounding.full

    clip: true
    implicitWidth: isHorizontal ? (iconColumn.implicitWidth + Tokens.padding.medium * 2) : Tokens.sizes.bar.innerWidth
    implicitHeight: isHorizontal ? Tokens.sizes.bar.innerWidth : (iconColumn.implicitHeight + Tokens.padding.medium * 2)

    GridLayout {
        id: iconColumn

        anchors.left: parent.left
        anchors.right: isHorizontal ? undefined : parent.right
        anchors.bottom: isHorizontal ? undefined : parent.bottom
        anchors.verticalCenter: isHorizontal ? parent.verticalCenter : undefined
        anchors.bottomMargin: isHorizontal ? 0 : Tokens.padding.medium
        anchors.leftMargin: isHorizontal ? Tokens.padding.medium : 0

        columns: isHorizontal ? -1 : 1
        rows: isHorizontal ? 1 : -1
        flow: isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: ScriptModel {
                id: model

                // Configured icons keep their order; plugin icons are appended in
                // `properties.order` order unless the config already lists their id.
                values: {
                    CUtils.dependency(Plugins.entryPointsRevision);

                    const configured = root.Config.bar.statusIcons.values;
                    const placed = new Set(configured.map(entry => entry.id));

                    const extra = Plugins.entryPoints(EntryPointType.StatusIcon)
                        .filter(entry => !placed.has(entry.properties.name ?? ""))
                        .sort((a, b) => {
                            const byOrder = (a.properties.order ?? 100) - (b.properties.order ?? 100);
                            return byOrder !== 0 ? byOrder : (a.properties.name ?? "").localeCompare(b.properties.name ?? "");
                        })
                        .map(entry => ({
                            id: entry.properties.name,
                            enabled: true
                        }));

                    return configured.filter(entry => entry.enabled).concat(extra);
                }
            }

            DelegateChooser {
                role: "id"

                DelegateChoice {
                    roleValue: "lockStatus"
                    delegate: EntryWrapper {
                        LockStatus {
                            colour: root.colour
                            parentSpacing: root.spacing
                            horizontal: root.isHorizontal
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "audio"
                    delegate: EntryWrapper {
                        margin: Tokens.spacing.extraSmall / 2

                        MaterialIcon {
                            animate: true
                            text: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                            color: root.colour
                            fontStyle: Tokens.font.icon.medium
                            fill: 1
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "microphone"
                    delegate: EntryWrapper {
                        margin: Tokens.spacing.extraSmall / 2
                        name: "audio" // Mic opens audio popout

                        MaterialIcon {
                            animate: true
                            text: Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted)
                            color: root.colour
                            fontStyle: Tokens.font.icon.medium
                            fill: 1
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "kbLayout"
                    delegate: EntryWrapper {
                        StyledText {
                            animate: true
                            text: Hypr.kbLayout
                            color: root.colour
                            font: Tokens.font.mono.medium
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "network"
                    delegate: EntryWrapper {
                        MaterialIcon {
                            animate: true
                            text: Nmcli.activeEthernet ? "cable" : Nmcli.active ? Icons.getNetworkIcon(Nmcli.active.strength ?? 0) : "wifi_off"
                            color: root.colour
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "bluetooth"
                    delegate: EntryWrapper {
                        BluetoothStatus {
                            colour: root.colour
                            horizontal: root.isHorizontal
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "battery"
                    delegate: EntryWrapper {
                        BatteryStatus {
                            colour: root.colour
                        }
                    }
                }
                DelegateChoice {
                    // An id with no built-in icon (a stale id from another shell) simply gets an
                    // empty delegate; plugin status icons resolve by name here.
                    delegate: EntryWrapper {
                        id: pluginStatusWrapper

                        EntryPointLoader {
                            entryPoint: Plugins.entryPoints(EntryPointType.StatusIcon).find(e => e.properties.name === pluginStatusWrapper.modelData.id)
                        }
                    }
                }
            }
        }
    }

    component EntryWrapper: Item {
        required property var modelData
        required property int index
        property int margin: root.spacing / 2
        // A plugin status icon is wrapped in an EntryPointLoader; look through it so an icon that
        // hides itself (feature switched off, no device) also drops its layout spacing.
        readonly property var content: item && item.item !== undefined ? item.item : item
        // Item.visible reads the effective visibility, so the wrapper must not use its own
        // content's visibility to decide whether it is visible: while the bar is hidden (the
        // show/hide animation, fullscreen) the content is effectively invisible, and the binding
        // would write false into the wrapper, which keeps the content invisible for good. Size
        // the wrapper from `present` instead and let the content hide itself.
        readonly property bool present: (content?.present ?? content?.visible ?? true) && !root.collapsed(modelData)
        property real topGap: present && index !== root.firstPresent ? margin : 0
        property real bottomGap: present && index !== root.lastPresent ? margin : 0
        property real leftGap: present && index !== root.firstPresent ? margin : 0
        property real rightGap: present && index !== root.lastPresent ? margin : 0
        default property Item item
        property string name: modelData.id.toLowerCase()

        Layout.topMargin: root.isHorizontal ? 0 : Math.round(topGap)
        Layout.bottomMargin: root.isHorizontal ? 0 : Math.round(bottomGap)
        Layout.leftMargin: root.isHorizontal ? Math.round(leftGap) : 0
        Layout.rightMargin: root.isHorizontal ? Math.round(rightGap) : 0
        Layout.alignment: root.isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter

        implicitWidth: present ? (item?.implicitWidth ?? 0) : 0
        implicitHeight: present ? (item?.implicitHeight ?? 0) : 0

        children: item

        Behavior on topGap {
            Anim {
                type: Anim.SlowEffects
            }
        }

        Behavior on bottomGap {
            Anim {
                type: Anim.SlowEffects
            }
        }

        Behavior on leftGap {
            Anim {
                type: Anim.SlowEffects
            }
        }

        Behavior on rightGap {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }
}
