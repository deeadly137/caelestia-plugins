pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Caelestia
import Caelestia.Components
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.I18n
import Caelestia.Scheme
import Caelestia.State
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus
import qs.modules.bar.popouts as BarPopouts

StyledRect {
    id: root

    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts

    readonly property var quickToggles: {
        CUtils.dependency(Plugins.entryPointsRevision);

        const configured = Config.utilities.quickToggles.values;
        const placed = new Set(configured.map(item => item.id));
        const seenIds = new Set();
        const builtIn = new Set(["wifi", "bluetooth", "mic", "settings", "gameMode", "wallpaperPlaying", "dnd", "vpn"]);
        const provided = new Set(Plugins.entryPoints(EntryPointType.QuickToggle).map(entry => entry.properties.name ?? ""));

        const result = configured.filter(item => {
            if (!item.enabled || seenIds.has(item.id))
                return false;

            // A plugin toggle left in the config after its plugin was removed or disabled would
            // otherwise keep an empty slot in the row. A plugin can also hide its toggle while the
            // feature behind it is switched off (`utilities.toggleHidden(id)`).
            if (!builtIn.has(item.id) && (!provided.has(item.id) || Hooks.any("utilities.toggleHidden", [item.id])))
                return false;

            // TODO: hide wallpaper playing toggle if wallpaper is live

            if (item.id === "vpn")
                return GlobalConfig.utilities.vpn.selectedProvider.length > 0;

            seenIds.add(item.id);
            return true;
        });

        // Plugin toggles without a config entry are appended after the configured ones, in
        // `properties.order` order. Listing an id in the config (enabled or not) takes it over.
        const extra = Plugins.entryPoints(EntryPointType.QuickToggle)
            .filter(entry => !placed.has(entry.properties.name ?? "") && !Hooks.any("utilities.toggleHidden", [entry.properties.name ?? ""]))
            .sort((a, b) => {
                const byOrder = (a.properties.order ?? 100) - (b.properties.order ?? 100);
                return byOrder !== 0 ? byOrder : (a.properties.name ?? "").localeCompare(b.properties.name ?? "");
            })
            .map(entry => ({
                id: entry.properties.name,
                enabled: true
            }));

        return result.concat(extra);
    }
    readonly property int splitIndex: Math.ceil(quickToggles.length / 2)
    readonly property bool needExtraRow: quickToggles.length > 6

    implicitHeight: layout.implicitHeight + Tokens.padding.extraLargeIncreased

    radius: Tokens.rounding.large
    color: Colours.tPalette.surfaceContainer

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        StyledText {
            text: Tr.tr("Quick toggles")
            font: Tokens.font.body.medium
        }

        QuickToggleRow {
            model: root.needExtraRow ? root.quickToggles.slice(0, root.splitIndex) : root.quickToggles
        }

        QuickToggleRow {
            visible: root.needExtraRow
            model: root.needExtraRow ? root.quickToggles.slice(root.splitIndex) : []
        }
    }

    LoggingCategory {
        id: logCat

        name: "caelestia.utilities.toggles"
        defaultLogLevel: LoggingCategory.Info
    }

    component QuickToggleRow: ButtonRow {
        property alias model: repeater.model

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Repeater {
            id: repeater

            delegate: DelegateChooser {
                role: "id"

                DelegateChoice {
                    roleValue: "wifi"
                    delegate: Toggle {
                        icon: "wifi"
                        checked: Nmcli.wifiEnabled
                        onClicked: Nmcli.toggleWifi()
                    }
                }
                DelegateChoice {
                    roleValue: "bluetooth"
                    delegate: Toggle {
                        icon: "bluetooth"
                        checked: Bluetooth.defaultAdapter?.enabled ?? false
                        onClicked: {
                            const adapter = Bluetooth.defaultAdapter;
                            if (adapter)
                                adapter.enabled = !adapter.enabled;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "mic"
                    delegate: Toggle {
                        icon: "mic"
                        checked: !Audio.sourceMuted
                        onClicked: {
                            const audio = Audio.source?.audio;
                            if (audio)
                                audio.muted = !audio.muted;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "settings"
                    delegate: Toggle {
                        icon: "settings"
                        inactiveOnColour: Colours.palette.onSurfaceVariant
                        isToggle: false
                        onClicked: {
                            root.screenState.utilities = false;
                            WindowFactory.create();
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "gameMode"
                    delegate: Toggle {
                        icon: "gamepad"
                        checked: RuntimeState.gameMode
                        onClicked: RuntimeState.gameMode = !RuntimeState.gameMode
                    }
                }
                DelegateChoice {
                    roleValue: "wallpaperPlaying"
                    delegate: Toggle {
                        icon: "smart_display"
                        checked: PersistentState.wallpaperPlaying
                        onClicked: PersistentState.wallpaperPlaying = !PersistentState.wallpaperPlaying
                    }
                }
                DelegateChoice {
                    roleValue: "dnd"
                    delegate: Toggle {
                        icon: "notifications_off"
                        checked: PersistentState.doNotDisturb
                        onClicked: PersistentState.doNotDisturb = !PersistentState.doNotDisturb
                    }
                }
                DelegateChoice {
                    roleValue: "vpn"
                    delegate: Toggle {
                        icon: "vpn_key"
                        checked: VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        enabled: !VPN.connecting && !VPN.disconnecting
                        isToggle: VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        inactiveOnColour: Colours.palette.onSurfaceVariant
                        onClicked: VPN.toggle()
                    }
                }
                DelegateChoice {
                    delegate: EntryPointLoader {
                        required property var modelData

                        // qmllint disable missing-property
                        readonly property bool fillWidth: item?.fillWidth ?? true
                        readonly property bool shapeMorph: item?.shapeMorph ?? true
                        readonly property real shapeMorphExpansion: item?.shapeMorphExpansion ?? 0
                        // qmllint enable missing-property

                        entryPoint: {
                            const id = modelData.id;
                            const entry = Plugins.entryPoints(EntryPointType.QuickToggle).find(e => e.properties.name === id);
                            if (!entry)
                                console.warn(logCat, "No plugin entry point found for", id);
                            return entry;
                        }
                    }
                }
            }
        }
    }

    component Toggle: IconButton {
        inactiveColour: Colours.layer(Colours.palette.surfaceContainerHighest, 2)
        fillWidth: true
        isToggle: true
        isRound: true
        shapeMorph: true
    }
}
