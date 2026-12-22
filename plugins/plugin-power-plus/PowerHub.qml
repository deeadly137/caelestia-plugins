// The radial power hub, drawn in each screen's drawer window through the `drawers.overlay` hook.
// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0), modules/session/Menu.qml.
// Changes: it is a plugin overlay (the stock session menu stands aside through `session.replaced`),
// actions come from this shell's `session.icons`/`session.commands`, the hub options are plugin
// settings, and the parts that mirror vacuited's own taskbar (logo, window title) are left out.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import Caelestia.Services
import qs.components
import qs.services
import qs.utils
import Caelestia.State
import M3Shapes
import deeadly137.powerplus
import "Dial.js" as Dial

Item {
    id: root

    // Set by the overlay host after creation, so not `required`
    property var screenState: null
    property var screen: null
    property var settings: null
    property var service: null
    readonly property var bar: root.screen ? ShellState.componentsFor(root.screen)?.bar ?? null : null

    Config.screen: root.screen?.name ?? ""
    Tokens.screen: root.screen?.name ?? ""

    readonly property bool opened: !!root.screenState && root.screenState.session && Config.session.enabled
    property bool prepared: false
    property bool presenting: false
    property bool cursorReady: false
    property point openingPointer: Qt.point(0, 0)
    property int openGeneration: 0
    property int queryGeneration: -1
    readonly property real reveal: motion.panelReveal
    property string pendingAction: ""

    readonly property var actions: Dial.buildActions(Dial.buttonsFromSession(Config.session))
    // The bar item inside the bar wrapper's loader: the one with entry sections
    readonly property Item barContent: {
        for (const child of (bar?.children ?? []))
            if (child.item?.sections !== undefined)
                return child.item;
        return null;
    }
    readonly property Item logoSource: barContent ? CUtils.findChild(barContent, "taskbarLogo") : null
    readonly property Item titleSource: barContent ? CUtils.findChild(barContent, "taskbarActiveWindow") : null
    readonly property Item powerSource: barContent ? CUtils.findChild(barContent, "taskbarPowerButton") : null
    readonly property Item powerGlyph: powerSource ? Array.from(powerSource.children).find(child => child.text === "power_settings_new") ?? null : null
    readonly property string actionTitle: (view.item as PowerView)?.action?.title ?? Tr.tr("Session")
    readonly property string actionIcon: (view.item as PowerView)?.action?.icon ?? "power_settings_new"

    // hyprshutdown closes every app gracefully (showing what is still open), exits Hyprland and
    // then runs `--post-cmd` from its own forked process.
    readonly property var shutdownLabels: ({
            logout: qsTr("Logging out..."),
            shutdown: qsTr("Shutting down..."),
            reboot: qsTr("Rebooting...")
        })

    readonly property color actionColour: (view.item as PowerView)?.accent ?? Colours.palette.primary

    readonly property string barPosition: Hooks.barPosition(Config)
    readonly property bool horizontalBar: barPosition === "top" || barPosition === "bottom"
    readonly property bool flipDialX: barPosition === "right" || barPosition === "top" || barPosition === "bottom"
    readonly property bool flipDialY: barPosition === "top"
    readonly property real railWidth: horizontalBar
        ? Math.max(bar?.height ?? 0, bar?.contentWidth ?? 56)
        : Math.max(bar?.width ?? 0, bar?.contentWidth ?? 56)
    readonly property var menuBar: barContent ?? ({
        isHorizontal: horizontalBar,
        width: horizontalBar ? width : railWidth,
        height: horizontalBar ? railWidth : height,
        spacing: Tokens.spacing.medium,
        popouts: null,
        sections: horizontalBar
            ? [{ x: 0, y: 0, width: 100, height: railWidth }, {}, { x: width - 100, y: 0, width: 100, height: railWidth }]
            : [{ x: 0, y: 0, width: railWidth, height: 100 }, {}, { x: 0, y: height - 100, width: railWidth, height: 100 }]
    })

    // Shell assets resolution: defaults to Vacuited Logo; respects custom user asset when set.
    readonly property string rawSessionGif: (Config.paths.sessionGif || "").trim()
    readonly property bool useVacuitedLogo: root.settings?.centreLogo === true || rawSessionGif === "" || rawSessionGif === "root:/assets/logo.svg"
    readonly property string mascotPath: useVacuitedLogo ? "" : Paths.absolutePath(rawSessionGif)
    property int mascotRevision: 0

    property int geometryRevision: 0
    readonly property rect logoGeometry: sourceGeometry(logoSource, defaultLogoFallback())
    readonly property rect titleGeometry: sourceGeometry(titleSource, defaultTitleFallback())
    readonly property rect powerGeometry: sourceGeometry(powerSource, defaultPowerFallback())
    readonly property point powerOrigin: Qt.point(powerGeometry.x + powerGeometry.width / 2, powerGeometry.y + powerGeometry.height / 2)

    function defaultLogoFallback(): rect {
        if (barPosition === "right")
            return Qt.rect(width - railWidth, Tokens.padding.large, railWidth, 32);
        if (barPosition === "top")
            return Qt.rect(Tokens.padding.large, 0, 32, railWidth);
        if (barPosition === "bottom")
            return Qt.rect(Tokens.padding.large, height - railWidth, 32, railWidth);
        return Qt.rect(0, Tokens.padding.large, railWidth, 32);
    }

    function defaultTitleFallback(): rect {
        if (barPosition === "right")
            return Qt.rect(width - railWidth, height / 2 - 16, railWidth, 32);
        if (barPosition === "top")
            return Qt.rect(width / 2 - 40, 0, 80, railWidth);
        if (barPosition === "bottom")
            return Qt.rect(width / 2 - 40, height - railWidth, 80, railWidth);
        return Qt.rect(0, height / 2 - 16, railWidth, 32);
    }

    function defaultPowerFallback(): rect {
        const u = (view.item as PowerView)?.unit ?? 1;
        if (barPosition === "right")
            return Qt.rect(width - railWidth, height - 32 * u, railWidth, 24);
        if (barPosition === "top")
            return Qt.rect(width - 32 * u, 0, 24, railWidth);
        if (barPosition === "bottom")
            return Qt.rect(width - 32 * u, height - railWidth, 24, railWidth);
        return Qt.rect(0, height - 32 * u, railWidth, 24);
    }

    function sourceGeometry(source: Item, fallback: rect): rect {
        const revision = geometryRevision;
        if (!source || !source.visible || source.width <= 0 || source.height <= 0)
            return fallback;
        const position = source.mapToItem(root, 0, 0);
        return Qt.rect(position.x, position.y, source.width, source.height);
    }

    function refreshGeometry(): void {
        geometryRevision++;
        if (opened && cursorReady && !prepared)
            Qt.callLater(preparePointer);
    }

    function requestCursor(): void {
        if (!opened || cursorQuery.running)
            return;
        queryGeneration = openGeneration;
        cursorQuery.running = true;
    }

    function preparePointer(): void {
        if (!opened || prepared || !cursorReady)
            return;
        const content = view.item as PowerView;
        if (!content || content.width <= 0 || content.height <= 0)
            return;
        refreshGeometry();
        content.initializePointer(openingPointer.x, openingPointer.y);
        prepared = true;
        presentDelay.restart();
    }

    function runSessionCommand(command: var): void {
        if (!command || command.length === 0)
            return;
        if (SessionManager.exec(command))
            return;

        const exe = String(command[0]);
        if (exe === "hyprshutdown" || exe.endsWith("/hyprshutdown")) {
            const postIdx = command.indexOf("--post-cmd");
            const fallbackCmd = (postIdx !== -1 && postIdx + 1 < command.length) ? command[postIdx + 1] : "hyprctl dispatch exit";
            Quickshell.execDetached([
                "sh", "-c",
                'if [ -x "$1" ] || command -v "$1" >/dev/null 2>&1; then exec "$@"; elif command -v hyprshutdown >/dev/null 2>&1; then shift; exec hyprshutdown "$@"; else eval "$CAELESTIA_FALLBACK"; fi',
                "sh", ...command
            ], {
                environment: { "CAELESTIA_FALLBACK": fallbackCmd }
            });
            return;
        }

        const hasShellOp = command.some(arg => arg === "&&" || arg === "||" || arg === ";" || arg === "|" || arg === ">" || arg === "<");
        if (hasShellOp || command.length === 1)
            Quickshell.execDetached(["sh", "-c", command.join(" ")]);
        else
            Quickshell.execDetached(command);
    }

    // The post command for a configured session command. `logout`, `poweroff` and `reboot` (and
    // their systemctl/loginctl spellings) are SessionManager names, not programs: once Hyprland
    // has exited a logout needs nothing more, the other two map to systemctl.
    function hyprshutdownPostCommand(command: var): string {
        let name = String(command[0] ?? "");
        if ((name === "systemctl" || name === "loginctl") && command.length === 2)
            name = String(command[1]);
        if (name === "loginctl" && command.length === 3 && command[1] === "terminate-user" && command[2] === "")
            name = "logout";
        const builtIn = {
            logout: "",
            poweroff: "systemctl poweroff",
            reboot: "systemctl reboot"
        }[name.replace(/[-_]/g, "").toLowerCase()];
        if (builtIn !== undefined)
            return builtIn;
        return Array.from(command).map(arg => `'${String(arg).replace(/'/g, `'\\''`)}'`).join(" ");
    }

    function runThroughHyprshutdown(actionId: string, command: var): void {
        const args = ["-t", root.shutdownLabels[actionId]];
        const post = root.hyprshutdownPostCommand(command);
        if (post !== "")
            args.push("--post-cmd", post);
        hyprshutdown.fallback = Array.from(command);
        hyprshutdown.command = ["sh", "-c", 'command -v hyprshutdown >/dev/null 2>&1 || exit 127; exec hyprshutdown "$@"', "sh", ...args];
        hyprshutdown.running = true;
    }

    onWidthChanged: Qt.callLater(refreshGeometry)
    onHeightChanged: Qt.callLater(refreshGeometry)
    onBarContentChanged: Qt.callLater(refreshGeometry)
    onPowerSourceChanged: Qt.callLater(refreshGeometry)
    onBarPositionChanged: Qt.callLater(refreshGeometry)

    Connections {
        target: root.bar
        function onWidthChanged(): void { Qt.callLater(root.refreshGeometry); }
        function onHeightChanged(): void { Qt.callLater(root.refreshGeometry); }
    }

    function dismiss(): void {
        if (root.screenState)
            root.screenState.session = false;
    }

    function activate(action: string): void {
        if (!opened || !prepared || motion.animating || pendingAction !== "")
            return;
        pendingAction = action;
        dismiss();
    }

    visible: prepared || motion.active

    onVisibleChanged: root.service?.setOpen(root, visible)
    Component.onDestruction: root.service?.setOpen(root, false)

    Timer {
        id: presentDelay

        interval: 36
        onTriggered: if (root.opened && root.prepared) root.presenting = true
    }

    // Hide the underlying bar power icon while the morphed badge renders above it.
    Binding {
        target: root.powerGlyph
        property: "opacity"
        value: 0
        when: root.visible && root.powerGlyph !== null
        restoreMode: Binding.RestoreBindingOrValue
    }

    // Crossfade bar content away early so translucent menu surfaces do not show ghosted tray/workspace icons.
    Binding {
        target: root.barContent
        property: "opacity"
        value: Math.max(0, 1 - root.reveal * 2.6)
        when: root.visible && root.barContent !== null
        restoreMode: Binding.RestoreBindingOrValue
    }

    MenuMotion {
        id: motion

        opened: root.presenting
        onClosed: {
            if (root.pendingAction !== "")
                executeAfterClose.restart();
            gcTimer.restart();
        }
    }

    Timer {
        id: gcTimer

        interval: 600
        onTriggered: {
            if (!root.opened && !root.visible)
                gc();
        }
    }

    onOpenedChanged: {
        openGeneration++;
        prepared = false;
        cursorReady = false;
        presentDelay.stop();
        if (!opened) {
            presenting = false;
            return;
        }
        gcTimer.stop();
        if (!useVacuitedLogo)
            mascotRevision++;
        refreshGeometry();
        Qt.callLater(refreshGeometry);
        root.screenState.launcher = false;
        root.screenState.sidebar = false;
        root.screenState.dashboard = false;
        executeAfterClose.stop();
        pendingAction = "";
        requestCursor();
    }

    Process {
        id: cursorQuery

        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector { id: cursorOutput }
        onExited: code => {
            if (!root.opened)
                return;
            if (root.queryGeneration !== root.openGeneration) {
                Qt.callLater(root.requestCursor);
                return;
            }
            try {
                const position = JSON.parse(cursorOutput.text);
                if (code !== 0 || !Number.isFinite(position.x) || !Number.isFinite(position.y))
                    throw new Error("Invalid cursor position");
                root.openingPointer = Qt.point(position.x - root.screen.x, position.y - root.screen.y);
            } catch (error) {
                const area = ShellState.componentsFor(root.screen)?.interactionWrapper;
                root.openingPointer = area ? area.mapToItem(root, area.mouseX, area.mouseY) : root.powerOrigin;
            }
            root.cursorReady = true;
            root.preparePointer();
        }
    }

    Loader {
        id: view

        anchors.fill: parent
        active: root.opened || root.visible
        asynchronous: true
        onLoaded: Qt.callLater(root.preparePointer)

        sourceComponent: PowerView {
            colours: Colours.palette
            actions: root.actions
            fontFamily: Tokens.font.body.large.family || "GoogleSansFlex"
            iconFontFamily: Tokens.font.icon.large.family || "Material Symbols Rounded"

            twelveHourClock: Units.twelveHourClock
            timeHours: Time.hourStr
            timeMinutes: Time.minuteStr
            timeAmPm: Time.amPmStr
            dateWeekday: Time.format("dddd")
            dateMonthDay: Time.format("MMMM d")
            dateFormatted: Time.format("dddd • d MMM")
            idleHeroShape: MaterialShape.Cookie9Sided
            facePath: Paths.home + "/.face"
            dialStyle: root.settings?.dialStyle || "rim"

            barPosition: root.barPosition
            borderThickness: Config.border.thickness
            borderRounding: Config.border.rounding
            transparentMode: Tokens.transparency.enabled
            lightSurface: (Colours.mode === ColoursImpl.Light)

            useVacuitedLogo: root.useVacuitedLogo
            mascotPath: root.mascotPath
            mascotSpeed: Config.general.sessionGifSpeed
            mascotRevision: root.mascotRevision

            baseColour: root.settings?.pitchBlack === true
                ? "#000000"
                : (Tokens.transparency.enabled
                    ? Qt.alpha(Colours.palette.surface, Math.max(0.42, Tokens.transparency.base + 0.04))
                    : Colours.palette.surface)
            panelColour: Tokens.transparency.enabled
                ? Qt.alpha(Colours.palette.surfaceContainerLow, Math.max(0.56, Tokens.transparency.base + 0.18))
                : Colours.palette.surfaceContainerLow
            panelEdgeColour: Tokens.transparency.enabled
                ? Qt.alpha(Colours.palette.surfaceContainerHigh, Math.max(0.64, Tokens.transparency.base + 0.26))
                : Colours.palette.surfaceContainerHigh
            optionColour: Colours.tPalette.surfaceContainerHigh

            railWidth: root.railWidth
            horizontalBar: root.horizontalBar
            flipDialX: root.flipDialX
            flipDialY: root.flipDialY
            dialOrigin: root.powerOrigin
            dialExpansion: motion.expansion
            handleMorph: motion.expansion
            normalPowerFont: root.powerGlyph?.font ?? Tokens.font.icon.small
            normalPowerColour: root.powerGlyph?.color ?? Colours.palette.error
            reveal: root.reveal
            backdropReveal: motion.backdropReveal
            contentReveal: motion.contentReveal
            clockReveal: motion.clockReveal
            detailsReveal: motion.detailsReveal
            dialReveal: motion.dialReveal
            cornerReveal: motion.cornerReveal
            acceptingInput: root.opened && root.prepared && motion.expansion === 1 && !motion.animating
            trackingPointer: root.opened
            confirmDangerous: root.settings?.confirmDangerous !== false
            statusChipsEnabled: root.settings?.statusChips !== false
            recordingActive: Recorder.running
            keepAwakeActive: RuntimeState.inhibitIdle
            onDismissed: root.dismiss()
            onActionRequested: action => root.activate(action)
        }
    }

    Timer {
        id: executeAfterClose

        interval: 16
        onTriggered: {
            const actionId = root.pendingAction;
            root.pendingAction = "";
            if (Quickshell.env("CAELESTIA_POWER_DRY_RUN") === "1") {
                console.info("Power menu dry run:", actionId);
                return;
            }
            const entry = root.actions.find(a => a.id === actionId);
            const command = entry?.command ?? (actionId === "shutdown" ? ["poweroff"] : [actionId]);
            if (root.settings?.hyprshutdown === true && root.shutdownLabels[actionId] && String(command[0] ?? "").split("/").pop() !== "hyprshutdown")
                root.runThroughHyprshutdown(actionId, command);
            else
                root.runSessionCommand(command);
        }
    }

    // Without hyprshutdown installed the configured command runs as usual.
    Process {
        id: hyprshutdown

        property var fallback: []

        onExited: code => {
            if (code === 127) {
                console.warn("Power hub: hyprshutdown is not installed, running the session command directly");
                root.runSessionCommand(hyprshutdown.fallback);
            }
        }
    }
}
