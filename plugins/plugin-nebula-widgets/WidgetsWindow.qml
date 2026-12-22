pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.services
import qs.modules.nexus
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

    // Toggles the plugin's blur setting (the quick-edit popover's glass blur switch)
    property var toggleBlur: null
    // vacuited's card type → its component (declared further down)
    readonly property var cardComponents: ({
            "atAGlance": v_atAGlance,
            "weather": v_weather,
            "weatherPill": v_weatherPill,
            "calendar": v_calendar,
            "resources": v_resources,
            "battery": v_battery,
            "usercard": v_usercard,
            "media": v_media,
            "todo": v_todo,
            "notes": v_notes,
            "countdown": v_countdown,
            "timers": v_timers,
            "customImage": v_customImage,
            "sticker": v_sticker,
            "customText": v_customText
        })
    // The card whose quick-edit popover is open (a vacuited card's slot), or null
    property var quickCard: null
    readonly property bool quickOpen: quickCard !== null && Widgets.editing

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

    // vacuited's cards, each reading its slot (`host`) for size, scale, surface and options
    Component {
        id: v_atAGlance

        AtAGlanceWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_weather

        WeatherCard {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_weatherPill

        WeatherPill {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_calendar

        CalendarCardWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_resources

        ResourcesWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_battery

        BatteryCardWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_usercard

        UserCardWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_media

        MediaWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_todo

        TodoWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_notes

        NotesWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
            onOptionsUpdated: patch => host?.mergeOptions(patch)
        }
    }

    Component {
        id: v_countdown

        CountdownWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_timers

        TimersWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            widgetScale: host?.effectiveScale ?? 1
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
        }
    }

    Component {
        id: v_customImage

        CustomImageWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
            onOptionsUpdated: patch => host?.mergeOptions(patch)
        }
    }

    Component {
        id: v_sticker

        StickerWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
            onOptionsUpdated: patch => host?.mergeOptions(patch)
        }
    }

    Component {
        id: v_customText

        CustomTextWidget {
            property var host: null

            wallpaper: wallpaper
            locked: host?.locked ?? true
            sizeMode: host?.resolvedSizeMode ?? "1x1"
            surfaceStyle: host?.resolvedSurface ?? "glass"
            widgetOptions: host?.entryOptions ?? ({})
            onOptionsUpdated: patch => host?.mergeOptions(patch)
        }
    }

    Connections {
        function onEditingChanged(): void {
            if (!Widgets.editing)
                window.quickCard = null;
        }

        target: Widgets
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
            readonly property var contentItem: content.item

            // vacuited's cards: a size mode on the widget grid, a scale in the options (free-form
            // cards keep their own size there instead), a surface style and per-card options
            readonly property string vtype: kind?.vcard ?? ""
            readonly property bool vcard: vtype !== ""
            readonly property string resolvedSizeMode: vcard ? WidgetMetrics.fallbackSizeFor(vtype, cfg.sizeMode || WidgetMetrics.defaultSizeFor(vtype)) : "1x1"
            readonly property string resolvedSurface: cfg.style || Widgets.surfaceStyle
            readonly property var entryOptions: cfg.options ?? ({})
            readonly property bool freeform: vcard && WidgetMetrics.isAspectResizable(vtype)
            readonly property real itemScale: freeform ? 1 : WidgetMetrics.clampItemScale(Number(entryOptions.scale ?? 1))
            readonly property real effectiveScale: Math.max(0.55, Math.min(2.2, Widgets.scale * itemScale))
            readonly property real baseWidth: WidgetMetrics.widthFor(resolvedSizeMode, Widgets.scale)
            readonly property real baseHeight: WidgetMetrics.heightFor(resolvedSizeMode, vtype, Widgets.scale)

            function mergeOptions(patch: var): void {
                Widgets.update(modelData, {
                    options: Object.assign({}, slot.entryOptions, patch)
                });
            }

            function commitSizeMode(mode: string): void {
                const options = Object.assign({}, slot.entryOptions);
                delete options.scale;
                Widgets.update(modelData, {
                    sizeMode: mode,
                    options: options
                });
            }

            function commitItemScale(raw: real): void {
                if (slot.freeform)
                    return;
                const next = WidgetMetrics.clampItemScale(raw);
                const options = Object.assign({}, slot.entryOptions);
                if (Math.abs(next - 1) < 0.005)
                    delete options.scale;
                else
                    options.scale = next;
                Widgets.update(modelData, {
                    options: options
                });
            }

            canvas: window
            visible: cfg.enabled === true && kind !== null && (!cfg.screen || cfg.screen === window.screenName)
            opacity: (cfg.opacity ?? 1) * window.reveal
            z: cfg.z ?? 0
            width: content.item?.implicitWidth ?? 0
            height: content.item?.implicitHeight ?? 0
            initialX: (cfg.x ?? -1) < 0 ? window.workCenterX - width / 2 : cfg.x
            initialY: (cfg.y ?? -1) < 0 ? window.workCenterY - height / 2 : cfg.y
            widgetType: cfg.type ?? ""
            resizable: !vcard || freeform || WidgetMetrics.supportedSizesFor(vtype).length > 0
            resizeMode: vtype === "customText" ? "horizontal" : "diagonal"
            sizeMode: resolvedSizeMode
            supportedSizes: vcard ? WidgetMetrics.supportedSizesFor(vtype) : []
            widgetScale: Widgets.scale
            minWidth: vcard ? (freeform ? Math.round(96 * Widgets.scale) : Math.round(baseWidth * WidgetMetrics.minWidgetScale)) : card ? 120 : (kind?.minSize ?? 80)
            minHeight: vcard ? (freeform ? Math.round(48 * Widgets.scale) : Math.round(baseHeight * WidgetMetrics.minWidgetScale)) : card ? 60 : (kind?.minSize ?? 80)
            maxWidth: vcard ? (freeform ? 0 : Math.round(baseWidth * WidgetMetrics.maxWidgetScale)) : card ? 0 : (kind?.maxSize ?? 600)
            maxHeight: vcard ? (freeform ? 0 : Math.round(baseHeight * WidgetMetrics.maxWidgetScale)) : card ? 0 : (kind?.maxSize ?? 600)
            snapTargetWidth: vcard && !freeform ? baseWidth : 0
            customResizeBadge: vcard && !freeform ? WidgetMetrics.formatScaleLabel(WidgetMetrics.snapItemScale(ghostWidth / Math.max(1, baseWidth))) : ""
            outlineShape: vcard ? WidgetMetrics.resolveShapeEnum(WidgetMetrics.effectiveShapeKey(vtype, resolvedSizeMode, entryOptions.outerShape ?? ""), "Rounded") : card ? -1 : (MaterialShape[cfg.shape ?? "Circle"] ?? -1)
            showSettingsHandle: true
            settingsActive: vcard ? window.quickCard === slot : Widgets.menuId === modelData

            onVisibleChanged: window.refreshMasks()
            onXChanged: window.refreshMasks()
            onYChanged: window.refreshMasks()
            onWidthChanged: window.refreshMasks()
            onHeightChanged: window.refreshMasks()

            onPositionCommitted: (newX, newY) => Widgets.update(modelData, {
                    x: newX,
                    y: newY
                })
            // A shape grows to the new width; a card scales its contents by the same ratio; vacuited's
            // cards snap to a scale step, free-form ones keep the new size in their options
            onResizeFinished: finalWidth => {
                if (vtype === "customImage")
                    mergeOptions({
                        size: Math.max(96, Math.round(finalWidth / Widgets.scale))
                    });
                else if (vtype === "sticker")
                    mergeOptions({
                        size: Math.max(88, Math.round(finalWidth / Widgets.scale))
                    });
                else if (vtype === "customText")
                    mergeOptions({
                        maxWidth: Math.max(140, Math.round(finalWidth / Widgets.scale))
                    });
                else if (vcard)
                    commitItemScale(WidgetMetrics.snapItemScale(finalWidth / Math.max(1, baseWidth)));
                else if (card)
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
            onSizeModeCommitted: mode => commitSizeMode(mode)
            onUnlockedTapped: {
                if (vtype === "customImage" || vtype === "sticker")
                    content.item?.openPicker?.();
            }
            onSettingsRequested: {
                if (!vcard) {
                    Widgets.openMenu(modelData, window.screenName, Qt.rect((window.screenObj?.x ?? 0) + x, (window.screenObj?.y ?? 0) + y, width, height));
                    return;
                }
                // The quick-edit popover lives on the canvas, which only takes input while editing
                Widgets.closeMenu();
                Widgets.editing = true;
                window.quickCard = window.quickCard === slot ? null : slot;
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Loader {
                id: content

                anchors.fill: parent
                active: slot.visible
                sourceComponent: slot.vcard ? (window.cardComponents[slot.vtype] ?? null) : slot.cfg.type === "image" ? imageWidget : slot.cfg.type === "text" ? textWidget : slot.cfg.type === "clock" ? clockWidget : slot.cfg.type === "calendar" ? calendarWidget : slot.cfg.type === "battery" ? batteryWidget : slot.cfg.type === "deskclock" ? deskClockWidget : null

                onLoaded: window.refreshMasks()

                // The widgets read their entry (and, for cards, where they sit on the wallpaper)
                Binding {
                    target: content.item
                    property: "cfg"
                    value: slot.cfg
                    when: content.item !== null && !slot.vcard
                }
                Binding {
                    target: content.item
                    property: "host"
                    value: slot
                    when: content.item !== null && slot.vcard
                }
                Binding {
                    target: content.item
                    property: "slotX"
                    value: slot.x
                    when: content.item !== null && slot.card && !slot.vcard
                }
                Binding {
                    target: content.item
                    property: "slotY"
                    value: slot.y
                    when: content.item !== null && slot.card && !slot.vcard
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

    Loader {
        anchors.fill: parent
        z: 80
        active: window.quickOpen

        sourceComponent: WidgetQuickPopover {
            readonly property var card: window.quickCard

            open: true
            widgetId: card?.modelData ?? ""
            widgetType: card?.vtype ?? ""
            sizeMode: card?.resolvedSizeMode ?? "1x1"
            itemScale: card?.itemScale ?? 1
            supportedSizes: card ? WidgetMetrics.supportedSizesFor(card.vtype) : []
            surfaceStyle: card?.cfg.style ?? ""
            glassBlurEnabled: Widgets.blur
            widgetOptions: card?.entryOptions ?? ({})
            anchorX: card?.x ?? 0
            anchorY: card?.y ?? 0
            anchorWidth: card?.width ?? 164
            anchorHeight: card?.height ?? 164
            safeLeft: window.safeLeft
            safeTop: window.safeTop
            safeRight: window.safeRight
            safeBottom: window.safeBottom

            onClosed: window.quickCard = null
            onSizeModeSelected: mode => card?.commitSizeMode(mode)
            onItemScaleSelected: nextScale => card?.commitItemScale(nextScale)
            onSurfaceStyleSelected: style => Widgets.update(card.modelData, {
                    style: style
                })
            onToggleGlassBlur: window.toggleBlur?.()
            onOptionPatched: patch => card?.mergeOptions(patch)
            onActionTriggered: actionName => {
                const target = card?.contentItem;
                if (actionName === "pickFile")
                    target?.openPicker?.();
                else if (actionName === "jumpToday")
                    target?.jumpToToday?.();
                else if (actionName === "refreshWeather")
                    target?.refresh?.();
            }
            onDuplicateRequested: {
                if (!card || !WidgetMetrics.isMultiInstance(card.vtype))
                    return;
                const step = Math.round(24 * Widgets.scale);
                Widgets.add(card.cfg.type, {
                    screen: window.screenName,
                    sizeMode: card.cfg.sizeMode ?? "",
                    style: card.cfg.style ?? "",
                    options: Object.assign({}, card.entryOptions),
                    x: Math.round(Math.max(window.safeLeft, Math.min(window.safeRight - card.width, card.x + step))),
                    y: Math.round(Math.max(window.safeTop, Math.min(window.safeBottom - card.height, card.y + step)))
                });
            }
            onMoveToNextScreenRequested: {
                const id = card?.modelData ?? "";
                window.quickCard = null;
                if (id)
                    Widgets.moveToNextScreen(id);
            }
            onHideWidgetRequested: {
                const id = card?.modelData ?? "";
                window.quickCard = null;
                if (id)
                    Widgets.update(id, {
                        enabled: false
                    });
            }
            onOpenNexusRequested: WindowFactory.create(null, {}, "wallpaper")
        }
    }
}
