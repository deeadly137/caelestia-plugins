pragma ComponentBehavior: Bound

// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0), modules/background/components/WidgetCardShell.qml; adapted to
// Nebula Widgets (entry options, plugin settings and the plugin's own stores).
import QtQuick
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import qs.components.effects
import qs.services
import deeadly137.nebulawidgets

Item {
    id: root

    property string widgetType: ""
    property string sizeMode: "1x1"
    property string outerShape: ""
    property var wallpaper: null
    property bool weActive: false
    property string surfaceStyle: Widgets.surfaceStyle
    property bool blurEnabled: Widgets.blur
    property real plateOpacity: Widgets.cardOpacity
    property color materialColor: Colours.palette.surfaceContainer
    property color glassColor: Colours.palette.surface
    property color borderColor: Colours.palette.outlineVariant
    property real borderWidth: 1
    property bool shadowEnabled: true
    property bool forceRounded: false
    property bool showMaskBorder: true
    property real scaleFactor: WidgetMetrics.scale
    property int radius: WidgetMetrics.radiusFor(scaleFactor)

    readonly property string resolvedShapeKey: forceRounded ? "Rounded" : WidgetMetrics.effectiveShapeKey(widgetType, sizeMode, outerShape)
    readonly property int resolvedShapeEnum: resolvedShapeKey === "Rounded" ? -1 : WidgetMetrics.resolveShapeEnum(resolvedShapeKey, "Rounded")
    readonly property bool isShaped: resolvedShapeEnum >= 0
    readonly property var contentInsets: WidgetMetrics.insetsFor(sizeMode, resolvedShapeKey, scaleFactor)
    readonly property int contentPadding: contentInsets.left
    readonly property int topPadding: contentInsets.top
    readonly property int bottomPadding: contentInsets.bottom
    readonly property int sidePadding: contentInsets.left
    readonly property int safeInnerBox: Math.max(24, Math.round(Math.min(width - sidePadding * 2, height - topPadding - bottomPadding)))

    // Surface-aware inner surface & container tinting (translucent on glass/blur/frosted, opaque on material).
    readonly property bool isMaterial: surface.isMaterial
    readonly property bool isTranslucent: !isMaterial
    readonly property color innerSurface: isMaterial ? Colours.palette.surfaceContainerHigh : ((Colours.mode === ColoursImpl.Light) ? Qt.alpha(Colours.palette.surfaceContainerHigh, 0.58) : Qt.tint(Qt.alpha(Colours.palette.secondaryContainer, 0.34), Qt.alpha(Colours.palette.surfaceBright, 0.12)))
    readonly property color innerSurfaceStrong: isMaterial ? Colours.palette.surfaceContainerHighest : ((Colours.mode === ColoursImpl.Light) ? Qt.alpha(Colours.palette.surfaceContainerHighest, 0.72) : Qt.tint(Qt.alpha(Colours.palette.secondaryContainer, 0.50), Qt.alpha(Colours.palette.primary, 0.08)))
    readonly property color innerBorder: Qt.alpha(Colours.palette.outlineVariant, isMaterial ? 0.52 : ((Colours.mode === ColoursImpl.Light) ? 0.34 : 0.40))
    readonly property color trackSurface: Qt.alpha(Colours.palette.onSurface, isMaterial ? 0.16 : 0.20)
    readonly property color primaryContainerTint: containerTone(Colours.palette.primaryContainer, false)
    readonly property color primaryAccentTint: containerTone(Colours.palette.primary, true)
    readonly property color secondaryContainerTint: containerTone(Colours.palette.secondaryContainer, false)
    readonly property color tertiaryContainerTint: containerTone(Colours.palette.tertiaryContainer, false)

    function containerTone(baseColor: color, strong: bool): color {
        if (isMaterial)
            return baseColor;
        return Qt.alpha(baseColor, strong ? ((Colours.mode === ColoursImpl.Light) ? 0.80 : 0.70) : ((Colours.mode === ColoursImpl.Light) ? 0.64 : 0.48));
    }

    default property alias contentData: contentSlot.data
    property alias backdropData: surfaceOverlaySlot.data

    MaterialShape {
        id: shapeMaskSource

        anchors.fill: parent
        visible: false
        layer.enabled: root.isShaped && width > 0 && height > 0
        shape: root.resolvedShapeEnum >= 0 ? root.resolvedShapeEnum : MaterialShape.Circle
        color: "#ffffff"
    }

    WidgetSurface {
        id: surface

        anchors.fill: parent
        wallpaper: root.wallpaper
        weActive: root.weActive
        surfaceStyle: root.surfaceStyle
        blur: root.blurEnabled
        plateOpacity: root.plateOpacity
        radius: root.radius
        shadowEnabled: root.shadowEnabled
        materialColor: root.materialColor
        glassColor: root.glassColor
        borderColor: root.borderColor
        borderWidth: root.borderWidth
        shapeMask: (root.isShaped && width > 0 && height > 0) ? shapeMaskSource : null
        maskShape: root.resolvedShapeEnum
        maskBorder: root.showMaskBorder
    }

    Item {
        id: surfaceOverlaySlot

        anchors.fill: parent
        layer.enabled: root.isShaped && children.length > 0 && width > 0 && height > 0
        layer.smooth: true
        layer.effect: Mask {
            maskSource: shapeMaskSource
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    Item {
        id: contentSlot

        anchors.fill: parent
        clip: !root.isShaped
    }
}
