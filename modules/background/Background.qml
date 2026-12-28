pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.widgets
import qs.services

Variants {
    model: Screens.screens.filter(s => GlobalConfig.forScreen(s.name).background.enabled)

    StyledWindow {
        id: win

        required property ShellScreen modelData

        screen: modelData
        name: "background"
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        // With an external provider (e.g. Wallpaper Engine) the shell must not paint a background:
        // move the (transparent) window above the provider's background surface and keep the clock
        // and visualiser in front. Same pattern as disabling the wallpaper.
        readonly property bool nativeWallpaper: contentItem.Config.background.wallpaperEnabled && !WallpaperHooks.externalActive

        WlrLayershell.layer: win.nativeWallpaper ? WlrLayer.Background : WlrLayer.Bottom
        color: win.nativeWallpaper ? "black" : "transparent"
        surfaceFormat.opaque: false
        // The background surface has no interactive controls; keep it click-through so moving it
        // onto the bottom layer (for external wallpapers) cannot intercept input from desktop widgets.
        mask: Region {}

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        ShellState.ComponentRef {
            screen: win.screen
            slot: "background"
            component: win
        }

        Item {
            id: behindClock

            anchors.fill: parent

            Loader {
                id: wallpaper

                asynchronous: true

                anchors.fill: parent
                active: Config.background.wallpaperEnabled
                opacity: WallpaperHooks.externalActive ? 0 : 1

                sourceComponent: WallpaperImpl {
                    playing: {
                        if (SessionManager.locked)
                            return false;

                        const mon = Hypr.monitorFor(win.screen);
                        return !Hypr.hasFullscreenWindowOnWs(mon?.activeWorkspace) && !Hypr.hasFullscreenWindowOnWs(Hypr.specialWorkspaceFor(mon));
                    }
                }
            }

            Visualiser {
                anchors.fill: parent
                screen: win.modelData
                wallpaper: wallpaper
            }
        }

        Loader {
            id: clockLoader

            asynchronous: true
            active: Config.background.desktopClock.enabled

            anchors.margins: clockBaseMargin
            anchors.leftMargin: clockBarPosition === "left" ? clockBaseMargin + clockBarZone : clockBaseMargin
            anchors.rightMargin: clockBarPosition === "right" ? clockBaseMargin + clockBarZone : clockBaseMargin
            anchors.topMargin: clockBarPosition === "top" ? clockBaseMargin + clockBarZone : clockBaseMargin
            anchors.bottomMargin: clockBarPosition === "bottom" ? clockBaseMargin + clockBarZone : clockBaseMargin

            readonly property real clockBaseMargin: Tokens.padding.extraLargeIncreased
            readonly property string clockBarPosition: Hooks.barPosition(Config)
            readonly property int clockBarZone: ShellState.componentsFor(win.modelData)?.bar?.exclusiveZone ?? (Tokens.sizes.bar.innerWidth + Math.max(Tokens.padding.small, Config.border.thickness))

            state: Config.background.desktopClock.position
            states: [
                State {
                    name: "top-left"

                    AnchorChanges {
                        target: clockLoader
                        anchors.top: parent.top
                        anchors.left: parent.left
                    }
                },
                State {
                    name: "top-center"

                    AnchorChanges {
                        target: clockLoader
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                },
                State {
                    name: "top-right"

                    AnchorChanges {
                        target: clockLoader
                        anchors.top: parent.top
                        anchors.right: parent.right
                    }
                },
                State {
                    name: "middle-left"

                    AnchorChanges {
                        target: clockLoader
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                    }
                },
                State {
                    name: "middle-center"

                    AnchorChanges {
                        target: clockLoader
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                },
                State {
                    name: "middle-right"

                    AnchorChanges {
                        target: clockLoader
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                    }
                },
                State {
                    name: "bottom-left"

                    AnchorChanges {
                        target: clockLoader
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                    }
                },
                State {
                    name: "bottom-center"

                    AnchorChanges {
                        target: clockLoader
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                },
                State {
                    name: "bottom-right"

                    AnchorChanges {
                        target: clockLoader
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                    }
                }
            ]

            transitions: Transition {
                AnchorAnim {}
            }

            sourceComponent: DesktopClock {
                wallpaper: behindClock
                absX: clockLoader.x
                absY: clockLoader.y
            }
        }
    }
}
