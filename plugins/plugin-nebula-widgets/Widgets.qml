pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils
import deeadly137.nebulawidgets

// Shared widget store. Widgets are persisted separately from the plugin settings so the list can
// grow without turning into one giant generated settings row.
Singleton {
    id: root

    readonly property string storePath: `${Paths.state}/nebulawidgets.json`
    readonly property bool ready: loaded && !loading

    readonly property var types: ({
        battery: { title: "Battery", description: "Fills like water as you charge", icon: "battery_full", shape: "Cookie12Sided", size: 200, minSize: 120, maxSize: 480, color: "secondary" },
        calendar: { title: "Calendar", description: "Today, tap to open the month", icon: "calendar_month", shape: "Cookie9Sided", size: 200, minSize: 140, maxSize: 420, color: "tertiary" },
        clock: { title: "Clock", description: "An analog clock in a shape", icon: "schedule", shape: "Cookie12Sided", size: 220, minSize: 100, maxSize: 600, color: "primary" },
        image: { title: "Image", description: "Any picture, in a shape", picker: true, icon: "image", shape: "Clover4Leaf", size: 200, minSize: 80, maxSize: 600, color: "secondary" },
        text: { title: "Text", description: "A note on your desktop", icon: "sticky_note_2", shape: "Sunny", size: 180, minSize: 80, maxSize: 600, color: "tertiary" },
        // A card rather than a shape: style, surface and scale live in its entry
        deskclock: { title: "Desktop clock", description: "A digital clock in five styles", icon: "nest_clock_farsight_digital", shape: "", size: 0, minSize: 0, maxSize: 0, color: "default", card: true },
        // vacuited's widget cards (`vcard` is their type there): size modes on the widget grid,
        // a surface style and per-card options, edited in the quick-edit popover
        atAGlance: { title: "At a glance", description: "Time, weather, media and a reminder in one card", icon: "view_agenda", card: true, vcard: "atAGlance", single: true },
        weather: { title: "Weather", description: "Conditions, hourly curve and the week ahead", icon: "partly_cloudy_day", card: true, vcard: "weather", single: true },
        weatherPill: { title: "Weather pill", description: "A compact temperature and conditions pill", icon: "sunny", card: true, vcard: "weatherPill", single: true },
        calendarCard: { title: "Calendar card", description: "A month calendar card", icon: "calendar_view_month", card: true, vcard: "calendar", single: true },
        resources: { title: "Resources", description: "CPU, memory, GPU and temperatures", icon: "memory", card: true, vcard: "resources" },
        batteryCard: { title: "Battery card", description: "Charge, time left and power draw", icon: "battery_charging_full", card: true, vcard: "battery", single: true },
        usercard: { title: "User card", description: "Your picture, name, uptime and session buttons", icon: "person", card: true, vcard: "usercard", single: true },
        media: { title: "Media", description: "Cover art, controls and the current lyric line", icon: "music_note", card: true, vcard: "media", single: true },
        todo: { title: "To-do", description: "A checklist you can type into", icon: "checklist", card: true, vcard: "todo", single: true },
        notes: { title: "Notes", description: "Your notes; the Notes plugin's when it is enabled", icon: "sticky_note_2", card: true, vcard: "notes", single: true },
        countdown: { title: "Countdown", description: "Days left to a date, or to the Focus plugin's countdowns", icon: "hourglass_top", card: true, vcard: "countdown" },
        timers: { title: "Focus timer", description: "The Focus plugin's Pomodoro and stopwatch", icon: "timer", card: true, vcard: "timers", single: true },
        customImage: { title: "Image card", description: "Any picture, in a card", icon: "image", card: true, vcard: "customImage" },
        sticker: { title: "Sticker", description: "A picture without a card behind it", icon: "sentiment_satisfied", card: true, vcard: "sticker" },
        customText: { title: "Text card", description: "Your own text, in a card", icon: "title", card: true, vcard: "customText" }
    })

    readonly property var clockStyles: ["classic", "smooth", "stacked", "pixel", "cookie"]
    readonly property var surfaceStyles: ["glass", "blur", "frosted", "material"]

    // Edit mode: widgets can be moved and resized; otherwise they are fixed and interactive.
    property bool editing: false
    // Global widget scale (plugin setting), read by WidgetMetrics
    property real scale: 1
    // Plugin settings for the cards' surfaces
    property bool blur: true
    property real cardOpacity: 0.7
    property string surfaceStyle: "glass"
    // Cards with a text field in use; the desktop layer takes keyboard focus while above 0
    property int textEditingCount: 0
    // Set when the widget file exists but cannot be read; nothing is saved then, so it is not lost.
    property string loadError: ""
    // The file was a 0.x list (a copy is kept as nebulawidgets.json.v1.bak)
    property bool migrated: false

    readonly property var shapes: ["Circle", "Square", "Slanted", "Arch", "Oval", "Pill", "Diamond", "Pentagon", "Gem", "Sunny", "VerySunny", "Cookie4Sided", "Cookie6Sided", "Cookie7Sided", "Cookie9Sided", "Cookie12Sided", "Ghostish", "Clover4Leaf", "Clover8Leaf", "Burst", "SoftBurst", "Boom", "SoftBoom", "Flower", "Puffy", "PuffyDiamond", "PixelCircle", "Bun"]
    readonly property var colorRoles: ["primary", "secondary", "tertiary", "surface"]

    function palette(role: string): var {
        switch (role) {
        case "primary":
            return { fill: Colours.tPalette.m3primaryContainer, text: Colours.tPalette.m3onPrimaryContainer, accent: Colours.tPalette.m3primary };
        case "tertiary":
            return { fill: Colours.tPalette.m3tertiaryContainer, text: Colours.tPalette.m3onTertiaryContainer, accent: Colours.tPalette.m3tertiary };
        case "surface":
            return { fill: Colours.tPalette.m3surfaceContainerHigh, text: Colours.tPalette.m3onSurface, accent: Colours.tPalette.m3primary };
        default:
            return { fill: Colours.tPalette.m3secondaryContainer, text: Colours.tPalette.m3onSecondaryContainer, accent: Colours.tPalette.m3secondary };
        }
    }

    function label(widget: var): string {
        if (!widget)
            return "";
        if (widget.type === "image")
            return String(widget.source ?? "").split("/").pop() || "Image";
        if (widget.type === "text")
            return widget.source !== "" ? widget.source : "Note";
        return types[widget.type]?.title ?? widget.type ?? "";
    }

    function fileUrl(path: string): string {
        if (!path)
            return "";
        if (path.startsWith("file:") || path.startsWith("http:") || path.startsWith("https:"))
            return path;
        return Qt.resolvedUrl(path);
    }

    property string menuId: ""
    property string menuScreen: ""
    property real menuX: 0
    property real menuY: 0
    property real menuW: 0
    property real menuH: 0

    function openMenu(id: string, screenName: string, rect: var): void {
        menuScreen = screenName;
        menuX = rect.x;
        menuY = rect.y;
        menuW = rect.width;
        menuH = rect.height;
        menuId = id;
    }

    function closeMenu(): void {
        menuId = "";
    }

    property string dragId: ""
    property string dragSource: ""
    property real dragX: 0
    property real dragY: 0

    function screenAt(x: real, y: real): var {
        let best = Quickshell.screens[0] ?? null;
        let bestDistance = Infinity;
        for (const screen of Quickshell.screens) {
            const dx = Math.max(screen.x - x, 0, x - (screen.x + screen.width));
            const dy = Math.max(screen.y - y, 0, y - (screen.y + screen.height));
            const distance = dx * dx + dy * dy;
            if (distance < bestDistance) {
                bestDistance = distance;
                best = screen;
            }
        }
        return best;
    }

    function screenNamed(name: string): var {
        return Quickshell.screens.find(screen => screen.name === name) ?? Quickshell.screens[0] ?? null;
    }

    function available(screenName: string): var {
        const target = screenName ?? "";
        return Object.keys(types)
            .filter(key => !types[key].single || first(key, target) === null)
            .map(key => Object.assign({ key: key }, types[key]));
    }

    function spawn(size: real, screenName: string): var {
        const screen = screenNamed(screenName);
        if (!screen)
            return { x: 0, y: 0 };
        const shift = list.length % 6 * 36;
        return {
            x: Math.max(0, Math.round((screen.width - size) / 2 + shift)),
            y: Math.max(0, Math.round((screen.height - size) / 2 + shift))
        };
    }

    property var list: []
    property var ids: []

    ListModel {
        id: idModel
    }

    readonly property alias idModel: idModel

    function hasRow(id: string): bool {
        for (let i = 0; i < idModel.count; i++) {
            if (idModel.get(i).modelData === id)
                return true;
        }
        return false;
    }

    onListChanged: {
        const next = list.map(widget => widget.id);
        for (let i = idModel.count - 1; i >= 0; i--) {
            if (!next.includes(idModel.get(i).modelData))
                idModel.remove(i);
        }
        for (const id of next) {
            if (!hasRow(id))
                idModel.append({ modelData: id });
        }
        if (next.join(",") !== ids.join(","))
            ids = next;
    }

    function get(id: string): var {
        return list.find(widget => widget.id === id) ?? null;
    }

    function first(type: string, screenName: string): var {
        const target = screenName ?? "";
        return list.find(widget => widget.type === type && (!target || widget.screen === target)) ?? null;
    }

    function add(type: string, props: var): string {
        const kind = types[type];
        if (!kind || !ready)
            return "";
        const screenName = props?.screen ?? (Quickshell.screens[0]?.name ?? "");
        if (screenName === "")
            return "";
        const id = `${type}-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;
        const defaults = kind.vcard ? {
            sizeMode: WidgetMetrics.defaultSizeFor(kind.vcard),
            style: "",
            options: {}
        } : kind.card ? {
            style: "classic",
            surface: "glass",
            background: true,
            scale: 1,
            showSeconds: false,
            showDate: true
        } : {
            shape: kind.shape,
            size: kind.size,
            textScale: 1,
            source: ""
        };
        save(list.concat([Object.assign({
            id: id,
            type: type,
            enabled: true,
            color: kind.color,
            opacity: 1,
            screen: screenName
        }, defaults, spawn(kind.vcard ? WidgetMetrics.widthFor(defaults.sizeMode, root.scale) : kind.size || 240, screenName), props ?? {})]));
        return id;
    }

    function update(id: string, props: var): void {
        if (!ready)
            return;
        save(list.map(widget => {
            if (widget.id !== id)
                return widget;
            const next = Object.assign({}, widget, props);
            const grows = props.size !== undefined && widget.size !== undefined && props.x === undefined && props.y === undefined;
            if (grows && (widget.x ?? -1) >= 0 && (widget.y ?? -1) >= 0) {
                const shift = (props.size - widget.size) / 2;
                next.x = Math.max(0, Math.round(widget.x - shift));
                next.y = Math.max(0, Math.round(widget.y - shift));
            }
            return next;
        }));
    }

    function raise(id: string): void {
        const mine = get(id)?.z ?? 0;
        const others = Math.max(0, ...list.filter(widget => widget.id !== id).map(widget => widget.z ?? 0));
        if (mine > others)
            return;
        update(id, { z: others + 1 });
    }

    // Widgets stay on one screen; this moves one to the next screen, keeping its spot if it fits.
    function moveToNextScreen(id: string): void {
        const widget = get(id);
        const screens = Quickshell.screens;
        if (!widget || screens.length < 2)
            return;
        const index = screens.findIndex(screen => screen.name === widget.screen);
        const next = screens[(index + 1) % screens.length];
        update(id, {
            screen: next.name,
            x: Math.min(widget.x ?? 0, Math.max(0, next.width - 200)),
            y: Math.min(widget.y ?? 0, Math.max(0, next.height - 200))
        });
    }

    function remove(id: string): void {
        if (!ready)
            return;
        save(list.filter(widget => widget.id !== id));
    }

    property bool loaded: false
    property bool loading: true
    property bool pending: false

    function apply(raw: string): void {
        let data;
        try {
            data = raw.trim() === "" ? [] : JSON.parse(raw);
        } catch (e) {
            loadError = String(e.message ?? e);
        }
        const widgets = Array.isArray(data) ? data : Array.isArray(data?.widgets) ? data.widgets : null;
        if (!loadError && widgets === null)
            loadError = "unexpected format";
        if (loadError) {
            console.warn(`[nebulawidgets] not saving: ${storePath} could not be read (${loadError})`);
            list = [];
            loading = false;
            return;
        }
        // 0.x files are a bare list: keep a copy before the first 2.0 save
        migrated = Array.isArray(data) && widgets.length > 0;
        if (migrated)
            backup.setText(raw);
        list = widgets.filter(widget => widget && typeof widget.id === "string" && types[widget.type] !== undefined);
        loaded = true;
        loading = false;
    }

    function seed(): void {
        if (loaded)
            return;
        const screen = Quickshell.screens[0] ?? null;
        const kind = types.clock;
        list = screen ? [{
            id: "clock-default",
            type: "clock",
            enabled: true,
            shape: kind.shape,
            size: kind.size,
            color: kind.color,
            opacity: 1,
            textScale: 1,
            screen: screen.name,
            source: "",
            x: Math.round((screen.width - kind.size) / 2),
            y: Math.round((screen.height - kind.size) / 2),
            z: 0
        }] : [];
        loaded = true;
        loading = false;
        if (list.length > 0)
            save(list);
    }

    function save(next: var): void {
        list = next;
        if (!loaded || loadError)
            return;
        pending = true;
        saveTimer.restart();
    }

    Timer {
        id: saveTimer

        interval: 250
        onTriggered: {
            root.pending = false;
            store.setText(JSON.stringify({
                version: 2,
                widgets: root.list
            }));
        }
    }

    FileView {
        id: backup

        path: `${root.storePath}.v1.bak`
        printErrors: false
    }

    FileView {
        id: store

        path: root.storePath
        printErrors: false
        onLoaded: root.apply(text())
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root.seed();
                return;
            }
            // Exists but cannot be opened: leave it alone
            root.loadError = FileViewError.toString(error);
            root.loading = false;
            console.warn(`[nebulawidgets] not saving: failed to load ${root.storePath}: ${root.loadError}`);
        }
    }

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", Paths.state])
}
