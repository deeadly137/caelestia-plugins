// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0), modules/background/DesktopClock.qml. Settings come from the
// widget's entry (`conf`).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import Caelestia.I18n
import qs.components
import qs.services
import deeadly137.nebulawidgets

Item {
    id: root

    // The widget's own entry in Nebula's store (replaces the shell-wide clock config)
    property var conf: ({})
    readonly property real cfgBgOpacity: conf.plateOpacity ?? 0.7
    readonly property bool cfgBgBlur: conf.blur ?? true
    readonly property bool cfgBgEnabled: conf.background ?? true
    readonly property bool cfgShadow: conf.shadow ?? true
    readonly property real cfgShadowOpacity: conf.shadowOpacity ?? 0.7
    readonly property real cfgShadowBlur: conf.shadowBlur ?? 0.4

    required property Item wallpaper
    required property real absX
    required property real absY
    property bool desktopOccluded: false

    property real clockScale: conf.scale ?? 1
    readonly property string clockStyle: conf.style || "classic"
    readonly property var clockOptions: conf
    readonly property string surfaceStyle: {
        const optStyle = clockOptions?.surfaceStyle ?? clockOptions?.style;
        if (optStyle === "glass" || optStyle === "blur" || optStyle === "frosted" || optStyle === "material")
            return optStyle;
        return conf.surface || "glass";
    }
    readonly property bool weActive: wallpaper?.weSurfaceActive ?? wallpaper?.weSurfaceVisible ?? false
    readonly property bool cardBackground: (clockOptions?.showBackground !== undefined)
        ? Boolean(clockOptions.showBackground)
        : root.cfgBgEnabled
    readonly property bool bgEnabled: cardBackground
    readonly property bool blurEnabled: cardBackground && root.cfgBgBlur
    readonly property bool invertColors: conf.invert ?? false
    readonly property bool useLightSet: (Colours.mode === ColoursImpl.Light) ? !invertColors : invertColors
    readonly property color safePrimary: useLightSet ? Colours.palette.primaryContainer : Colours.palette.primary
    readonly property color safeSecondary: useLightSet ? Colours.palette.secondaryContainer : Colours.palette.secondary
    readonly property color safeTertiary: useLightSet ? Colours.palette.tertiaryContainer : Colours.palette.tertiary
    readonly property string clockFont: GlobalConfig.appearance.font.clock || "Sans Serif"
    readonly property string sansFont: GlobalConfig.appearance.font.body.family || "Sans Serif"

    readonly property real visualScale: styleLoader.item?.visualScale ?? 1.0
    readonly property real visualRotation: styleLoader.item?.visualRotation ?? 0.0
    readonly property real unscaledWidth: (styleLoader.item && clockScale > 0)
        ? (styleLoader.item.implicitWidth / clockScale)
        : 230
    readonly property real unscaledHeight: (styleLoader.item && clockScale > 0)
        ? (styleLoader.item.implicitHeight / clockScale)
        : 230

    implicitWidth: styleLoader.item ? styleLoader.item.implicitWidth : 0
    implicitHeight: styleLoader.item ? styleLoader.item.implicitHeight : 0

    Loader {
        id: styleLoader

        anchors.fill: parent
        sourceComponent: {
            if (root.clockStyle === "cookie")
                return cookieComponent;
            if (root.clockStyle === "pixel")
                return pixelComponent;
            if (root.clockStyle === "stacked")
                return stackedComponent;
            if (root.clockStyle === "smooth")
                return smoothComponent;
            return classicComponent;
        }
    }

    Component {
        id: cookieComponent

        CookieClock {
            conf: root.conf
            wallpaper: root.wallpaper
            absX: root.absX
            absY: root.absY
            clockScale: root.clockScale
            surfaceStyle: root.surfaceStyle
            options: root.clockOptions
            desktopOccluded: root.desktopOccluded
        }
    }

    Component {
        id: pixelComponent

        PixelClock {
            conf: root.conf
            wallpaper: root.wallpaper
            absX: root.absX
            absY: root.absY
            clockScale: root.clockScale
            surfaceStyle: root.surfaceStyle
            cardBackground: root.cardBackground
            options: root.clockOptions
        }
    }

    Component {
        id: stackedComponent

        StackedClock {
            conf: root.conf
            wallpaper: root.wallpaper
            absX: root.absX
            absY: root.absY
            clockScale: root.clockScale
            surfaceStyle: root.surfaceStyle
            cardBackground: root.cardBackground
            options: root.clockOptions
        }
    }

    Component {
        id: smoothComponent

        SmoothClock {
            conf: root.conf
            wallpaper: root.wallpaper
            absX: root.absX
            absY: root.absY
            clockScale: root.clockScale
            surfaceStyle: root.surfaceStyle
            cardBackground: root.cardBackground
            options: root.clockOptions
        }
    }

    Component {
        id: classicComponent

        Item {
            id: classicRoot

            readonly property bool showSeconds: Boolean(root.clockOptions?.showSeconds ?? false)
            readonly property bool showDate: Boolean(root.clockOptions?.showDate ?? true)
            // Nebula's colour dots set `color` (primary/secondary/tertiary/surface)
            readonly property string colorRoleOpt: {
                const role = String(root.clockOptions?.colorRole ?? root.clockOptions?.color ?? "");
                return role === "surface" ? "onSurface" : role;
            }
            readonly property bool hasCustomRole: colorRoleOpt !== "" && colorRoleOpt !== "default"
            readonly property color accentPrimary: {
                switch (colorRoleOpt) {
                case "primary":
                    return Colours.palette.primary;
                case "secondary":
                    return Colours.palette.secondary;
                case "tertiary":
                    return Colours.palette.tertiary;
                case "onSurface":
                    return Colours.palette.onSurface;
                case "inverseSurface":
                    return Colours.palette.inverseSurface;
                default:
                    return root.safePrimary;
                }
            }
            readonly property color accentSecondary: hasCustomRole ? Qt.alpha(accentPrimary, 0.85) : root.safeSecondary
            readonly property color accentTertiary: hasCustomRole ? Qt.alpha(accentPrimary, 0.78) : root.safeTertiary

            implicitWidth: layout.implicitWidth + (Tokens.padding.large * 4 * root.clockScale)
            implicitHeight: layout.implicitHeight + (Tokens.padding.extraLargeIncreased * root.clockScale)

            WidgetSurface {
                anchors.fill: parent
                visible: root.cardBackground
                wallpaper: root.wallpaper
                absX: root.absX
                absY: root.absY
                surfaceStyle: root.surfaceStyle
                blur: root.blurEnabled
                plateOpacity: root.cfgBgOpacity
                radius: Tokens.rounding.extraLarge * root.clockScale
                shadowEnabled: root.cfgShadow
                shadowOpacity: root.cfgShadowOpacity
                shadowBlur: root.cfgShadowBlur
            }

            Item {
                id: clockContainer

                anchors.fill: parent
                layer.enabled: !root.cardBackground && root.cfgShadow && !root.weActive
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "black"
                    shadowOpacity: root.cfgShadowOpacity
                    shadowBlur: root.cfgShadowBlur
                }

                RowLayout {
                    id: layout

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.large * root.clockScale

                    RowLayout {
                        spacing: Tokens.spacing.small

                        StyledText {
                            text: Time.hourStr
                            font: Tokens.font.clock.size(Math.round(Tokens.font.headline.medium.pointSize * 3 * root.clockScale)).weight(Font.Bold).family(root.clockFont).build()
                            color: classicRoot.accentPrimary
                        }

                        StyledText {
                            text: ":"
                            font: Tokens.font.clock.size(Math.round(Tokens.font.headline.medium.pointSize * 3 * root.clockScale)).family(root.clockFont).build()
                            color: classicRoot.accentTertiary
                            opacity: 0.8
                            Layout.topMargin: -Tokens.padding.large * 1.5 * root.clockScale
                        }

                        StyledText {
                            text: Time.minuteStr
                            font: Tokens.font.clock.size(Math.round(Tokens.font.headline.medium.pointSize * 3 * root.clockScale)).weight(Font.Bold).family(root.clockFont).build()
                            color: classicRoot.accentSecondary
                        }

                        Loader {
                            active: classicRoot.showSeconds
                            visible: active
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: Tokens.padding.small * root.clockScale

                            sourceComponent: StyledText {
                                text: ":" + String(Time.seconds).padStart(2, "0")
                                font: Tokens.font.clock.size(Math.round(Tokens.font.headline.medium.pointSize * 1.65 * root.clockScale)).weight(Font.Bold).family(root.clockFont).build()
                                color: classicRoot.accentTertiary
                            }
                        }

                        Loader {
                            active: Units.twelveHourClock
                            visible: active
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: Tokens.padding.large * 1.4 * root.clockScale

                            sourceComponent: StyledText {
                                text: Time.amPmStr
                                font: Tokens.font.clock.size(Math.round(Tokens.font.title.medium.pointSize * root.clockScale)).family(root.sansFont).build()
                                color: classicRoot.accentSecondary
                            }
                        }
                    }

                    StyledRect {
                        visible: classicRoot.showDate
                        radius: Tokens.rounding.full
                        color: classicRoot.accentPrimary
                        opacity: 0.8
                        Layout.fillHeight: true
                        Layout.preferredWidth: Math.max(1, Math.round(4 * root.clockScale))
                        Layout.topMargin: Tokens.spacing.large * root.clockScale
                        Layout.bottomMargin: Tokens.spacing.large * root.clockScale
                    }

                    ColumnLayout {
                        visible: classicRoot.showDate
                        spacing: 0

                        StyledText {
                            text: Time.format("MMMM").toUpperCase()
                            font: Tokens.font.clock.size(Math.round(Tokens.font.title.medium.pointSize * root.clockScale)).letterSpacing(4).weight(Font.Bold).family(root.sansFont).build()
                            color: classicRoot.accentSecondary
                        }

                        StyledText {
                            text: Time.format("dd")
                            font: Tokens.font.clock.size(Math.round(Tokens.font.headline.medium.pointSize * root.clockScale)).letterSpacing(2).weight(Font.Medium).family(root.sansFont).build()
                            color: classicRoot.accentPrimary
                        }

                        StyledText {
                            text: Time.format("dddd")
                            font: Tokens.font.clock.size(Math.round(Tokens.font.body.large.pointSize * root.clockScale)).letterSpacing(2).family(root.sansFont).build()
                            color: classicRoot.accentSecondary
                        }
                    }
                }
            }
        }
    }

    Behavior on clockScale {
        Anim {}
    }
}
