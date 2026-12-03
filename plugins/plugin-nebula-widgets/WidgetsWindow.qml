pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import M3Shapes
import Caelestia.Config
import qs.components
import qs.services
import deeadly137.nebulawidgets

// The widget canvas for one screen. It fills the bottom-layer desktop-widget host and is the
// "host canvas" of vacuited's widget frame (WidgetWrapper): it supplies the safe area clear of the
// bar, snap guides, sibling rectangles for alignment, and the drag state. The host reads
// `inputMask`: only the widgets take input normally, the whole screen while editing.
Item {
    id: window

    property string screenName: ""
    property bool hideWithWindows: true

    readonly property bool isWidgetCanvas: true
    readonly property var screenObj: Quickshell.screens.find(screen => screen.name === window.screenName) ?? null
    readonly property var monitor: screenObj ? Hypr.monitorFor(screenObj) : null
    readonly property bool covered: monitor?.activeWorkspace?.hasFullscreen ?? false
    readonly property bool occupied: !(monitor?.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true)

    // Safe area: the screen minus the bar and the border
    readonly property string barPosition: Hooks.barPosition(Config)
    readonly property int barZone: (screenObj ? ShellState.componentsFor(screenObj)?.bar?.exclusiveZone : undefined) ?? (Tokens.sizes.bar.innerWidth + Math.max(Tokens.padding.small, Config.border.thickness))
    readonly property real edgeInset: Config.border.thickness
    readonly property real safeGap: Tokens.spacing.medium
    readonly property real safeLeft: Math.round((barPosition === "left" ? barZone : edgeInset) + safeGap)
    readonly property real safeTop: Math.round((barPosition === "top" ? barZone : edgeInset) + safeGap)
    readonly property real safeRight: Math.max(safeLeft + 64, Math.round(width - (barPosition === "right" ? barZone : edgeInset) - safeGap))
    readonly property real safeBottom: Math.max(safeTop + 64, Math.round(height - (barPosition === "bottom" ? barZone : edgeInset) - safeGap))
    readonly property real workCenterX: Math.round((safeLeft + safeRight) / 2)
    readonly property real workCenterY: Math.round((safeTop + safeBottom) / 2)

    property bool dragging: false
    property bool resizing: false
    property bool centerXActive: false
    property bool centerYActive: false
    property var guideLines: []
    property var registeredItems: []

    // Faded out while windows are tiled over the desktop (never while editing)
    readonly property real reveal: hideWithWindows && occupied && !Widgets.editing ? 0 : 1

    function setDragging(active: bool): void {
        dragging = active;
        if (!active && !resizing)
            guideLines = [];
    }

    function setResizing(active: bool): void {
        resizing = active;
        if (!active && !dragging)
            guideLines = [];
    }

    function setCenterActive(xActive: bool, yActive: bool): void {
        centerXActive = xActive;
        centerYActive = yActive;
    }

    function setGuideLines(lines: var): void {
        guideLines = lines ?? [];
    }

    function registerItem(item: Item): void {
        if (item && registeredItems.indexOf(item) < 0)
            registeredItems = registeredItems.concat([item]);
    }

    function unregisterItem(item: Item): void {
        registeredItems = registeredItems.filter(other => other !== item);
    }

    function siblingRects(excludeItem: Item): var {
        return registeredItems.filter(it => it && it !== excludeItem && it.visible && it.width > 0 && it.height > 0).map(it => {
            const pt = it.mapToItem(window, 0, 0);
            return {
                x: pt.x,
                y: pt.y,
                width: it.width,
                height: it.height
            };
        });
    }

    property Region fullMask: Region {
        width: window.width
        height: window.height
    }
    property Region emptyMask: Region {}
    // One region per visible widget, so the gaps between widgets stay click-through.
    readonly property list<Region> slotMasks: {
        const revision = maskRevision; // Re-evaluate when a slot moves, resizes, or loads
        const masks = [];
        for (let i = 0; i < repeater.count; i++) {
            const slot = repeater.itemAt(i);
            if (slot?.visible && slot.widgetMask)
                masks.push(slot.widgetMask);
        }
        return revision >= 0 ? masks : [];
    }
    property int maskRevision: 0

    readonly property Region inputMask: Region {
        regions: Widgets.editing ? [window.fullMask] : window.reveal < 0.5 ? [window.emptyMask] : window.slotMasks
    }

    function refreshMasks(): void {
        maskRevision++;
    }

    // The wallpaper behind the widgets, for blur and frosted surfaces. The shell's wallpaper is
    // another window and cannot be sampled, so it is drawn here at screen size and kept out of
    // sight by `hideWallpaper`; the surfaces still sample it through their own effect sources.
    Image {
        id: wallpaper

        anchors.fill: parent
        source: Wallpapers.current
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(window.width, window.height)
    }

    ShaderEffectSource {
        width: 1
        height: 1
        sourceItem: wallpaper
        hideSource: true
        live: false
        opacity: 0
    }

    // Clicking the empty desktop while editing leaves edit mode
    MouseArea {
        anchors.fill: parent
        enabled: Widgets.editing
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            Widgets.closeMenu();
            Widgets.editing = false;
        }
    }

    Loader {
        anchors.fill: parent
        z: 50
        active: Widgets.editing && (window.dragging || window.resizing)

        sourceComponent: WidgetGridLines {
            safeLeft: window.safeLeft
            safeTop: window.safeTop
            safeRight: window.safeRight
            safeBottom: window.safeBottom
            workCenterX: window.workCenterX
            workCenterY: window.workCenterY
            centerXActive: window.centerXActive
            centerYActive: window.centerYActive
            guideLines: window.guideLines
        }
    }

    Component {
        id: imageWidget

        ImageWidget {
            property var cfg: ({})

            shapeName: cfg.shape ?? "Clover4Leaf"
            colorRole: cfg.color ?? "secondary"
            baseSize: cfg.size ?? 200
            path: cfg.source ?? ""
            cropZoom: cfg.zoom ?? 1
            cropX: cfg.panX ?? 0
            cropY: cfg.panY ?? 0
        }
    }

    Component {
        id: textWidget

        TextWidget {
            property var cfg: ({})

            shapeName: cfg.shape ?? "Sunny"
            colorRole: cfg.color ?? "tertiary"
            textScale: cfg.textScale ?? 1
            baseSize: cfg.size ?? 180
            content: cfg.source ?? ""
        }
    }

    Component {
        id: batteryWidget

        BatteryWidget {
            property var cfg: ({})

            shapeName: cfg.shape ?? "Cookie12Sided"
            colorRole: cfg.color ?? "secondary"
            baseSize: cfg.size ?? 200
        }
    }

    Component {
        id: calendarWidget

        CalendarWidget {
            property var cfg: ({})

            shapeName: cfg.shape ?? "Cookie9Sided"
            colorRole: cfg.color ?? "tertiary"
            baseSize: cfg.size ?? 200
            openShapeName: cfg.openShape ?? ""
        }
    }

    Component {
        id: clockWidget

        ClockWidget {
            property var cfg: ({})

            live: !window.covered
            shapeName: cfg.shape ?? "Cookie12Sided"
            colorRole: cfg.color ?? "primary"
            baseSize: cfg.size ?? 220
            showSeconds: cfg.seconds ?? true
            showDate: cfg.date ?? true
            showNumbers: cfg.numbers ?? false
            tickStyle: cfg.tickStyle ?? "hours"
        }
    }

    Component {
        id: deskClockWidget

        DeskClock {
            property var cfg: ({})
            property real slotX: 0
            property real slotY: 0

            conf: cfg
            wallpaper: wallpaper
            absX: slotX
            absY: slotY
            desktopOccluded: window.covered || window.reveal < 0.5
        }
    }

    Repeater {
        id: repeater

        model: Widgets.idModel
        onItemAdded: window.refreshMasks()
        onItemRemoved: window.refreshMasks()

        WidgetWrapper {
            id: slot

            required property string modelData

            readonly property var cfg: Widgets.get(modelData) ?? ({})
            readonly property var kind: Widgets.types[cfg.type] ?? null
            readonly property bool card: kind?.card === true
            readonly property var widgetMask: slotMask

            canvas: window
            visible: cfg.enabled === true && kind !== null && (!cfg.screen || cfg.screen === window.screenName)
            opacity: (cfg.opacity ?? 1) * window.reveal
            z: cfg.z ?? 0
            width: content.item?.implicitWidth ?? 0
            height: content.item?.implicitHeight ?? 0
            initialX: (cfg.x ?? -1) < 0 ? window.workCenterX - width / 2 : cfg.x
            initialY: (cfg.y ?? -1) < 0 ? window.workCenterY - height / 2 : cfg.y
            widgetType: cfg.type ?? ""
            resizable: true
            resizeMode: "diagonal"
            minWidth: card ? 120 : (kind?.minSize ?? 80)
            minHeight: card ? 60 : (kind?.minSize ?? 80)
            maxWidth: card ? 0 : (kind?.maxSize ?? 600)
            maxHeight: card ? 0 : (kind?.maxSize ?? 600)
            outlineShape: card ? -1 : (MaterialShape[cfg.shape ?? "Circle"] ?? -1)
            showSettingsHandle: true
            settingsActive: Widgets.menuId === modelData

            onVisibleChanged: window.refreshMasks()
            onXChanged: window.refreshMasks()
            onYChanged: window.refreshMasks()
            onWidthChanged: window.refreshMasks()
            onHeightChanged: window.refreshMasks()

            onPositionCommitted: (newX, newY) => Widgets.update(modelData, {
                    x: newX,
                    y: newY
                })
            // A shape grows to the new width; a card scales its contents by the same ratio
            onResizeFinished: finalWidth => {
                if (card)
                    Widgets.update(modelData, {
                        scale: Math.round(Math.max(0.5, Math.min(3, (cfg.scale ?? 1) * finalWidth / Math.max(1, width))) * 100) / 100
                    });
                else
                    Widgets.update(modelData, {
                        size: Math.round(finalWidth),
                        x: Math.round(x),
                        y: Math.round(y)
                    });
            }
            onSettingsRequested: Widgets.openMenu(modelData, window.screenName, Qt.rect((window.screenObj?.x ?? 0) + x, (window.screenObj?.y ?? 0) + y, width, height))

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Loader {
                id: content

                anchors.fill: parent
                active: slot.visible
                sourceComponent: slot.cfg.type === "image" ? imageWidget : slot.cfg.type === "text" ? textWidget : slot.cfg.type === "clock" ? clockWidget : slot.cfg.type === "calendar" ? calendarWidget : slot.cfg.type === "battery" ? batteryWidget : slot.cfg.type === "deskclock" ? deskClockWidget : null

                onLoaded: window.refreshMasks()

                // The widgets read their entry (and, for cards, where they sit on the wallpaper)
                Binding {
                    target: content.item
                    property: "cfg"
                    value: slot.cfg
                    when: content.item !== null
                }
                Binding {
                    target: content.item
                    property: "slotX"
                    value: slot.x
                    when: content.item !== null && slot.card
                }
                Binding {
                    target: content.item
                    property: "slotY"
                    value: slot.y
                    when: content.item !== null && slot.card
                }
            }

            // Outside edit mode a right click still opens the widget's settings
            TapHandler {
                enabled: !Widgets.editing
                acceptedButtons: Qt.RightButton
                onTapped: slot.settingsRequested()
            }

            Region {
                id: slotMask

                item: slot
            }
        }
    }
}
