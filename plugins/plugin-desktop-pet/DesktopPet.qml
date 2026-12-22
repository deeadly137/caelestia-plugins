pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.services
import qs.utils
import deeadly137.desktoppet

// Per-screen viewport host for the desktop pet plugin. Registers this screen's logical bounds and
// bar insets with the shared PetWorld entry point, and renders only the pets, treats, and
// particles overlapping this screen while keeping the rest of the layer click-through.
Item {
    id: root

    required property SettingsObject settings

    readonly property var world: Hooks.value("desktoppet.world", null)
    readonly property bool autoHide: settings.autoHide ?? false

    readonly property string screenName: Config.screen
    readonly property real borderThickness: Config.border.thickness
    readonly property var screen: Screens.screens.find(candidate => candidate.name === root.screenName) ?? null
    readonly property var bar: screen ? ShellState.componentsFor(screen)?.bar : null
    readonly property real barExclusiveZone: bar?.exclusiveZone ?? (Tokens.sizes.bar.innerWidth + Math.max(Tokens.padding.small, Config.border.thickness))

    // The bar edge comes from the hook a plugin such as Taskbar+ sets; the shell itself is left only.
    readonly property string barEdge: Hooks.barPosition(Config)
    readonly property real floorOffset: barEdge === "bottom" ? barExclusiveZone : 0
    readonly property real ceilingOffset: barEdge === "top" ? barExclusiveZone : 0
    readonly property real leftOffset: barEdge === "left" ? barExclusiveZone : 0
    readonly property real rightOffset: barEdge === "right" ? barExclusiveZone : 0

    readonly property var monitor: screen ? Hypr.monitorFor(screen) : null
    readonly property real screenX: monitor?.x ?? screen?.x ?? 0
    readonly property real screenY: monitor?.y ?? screen?.y ?? 0
    readonly property bool shouldBeVisible: !autoHide || (monitor?.activeWorkspace?.toplevels?.values.every(toplevel => toplevel.lastIpcObject?.floating) ?? true)

    // The host unions this with any other top-layer widget masks. When hidden, the region is emptied.
    readonly property Region inputMask: Region {
        regions: root.visible ? root.spriteMasks : []
    }

    property list<Region> spriteMasks: []
    property var extractedPaths: []
    property var registeredWorld: null

    function resolvePackPath(): string {
        let path = String(settings.path ?? "").trim();
        if (!path)
            path = "assets/pusheen";

        if (path.startsWith("~"))
            path = Paths.home + path.slice(1);

        if (path.startsWith("/"))
            path = "file://" + path;
        else
            path = Qt.resolvedUrl(path).toString();

        path = path.split("?")[0];
        if (path.startsWith("file://"))
            path = path.slice(7);

        return path;
    }

    function getImgPath(): string {
        let path = resolvePackPath();
        if (!path)
            return "";

        if (path.endsWith(".zip")) {
            const extractDir = path.slice(0, -4) + "/";
            if (!extractor.running && !extractedPaths.includes(path)) {
                extractedPaths.push(path);
                extractor.arguments = ["-o", "-d", extractDir, path];
                extractor.running = true;
            }
            return extractDir;
        }

        return path.replace(/\/?$/, "/");
    }

    function registerSpriteMask(region: Region): void {
        if (!spriteMasks.includes(region))
            spriteMasks = [...spriteMasks, region];
    }

    function unregisterSpriteMask(region: Region): void {
        spriteMasks = spriteMasks.filter(mask => mask !== region);
    }

    function overlapsViewport(lx: real, ly: real, lw: real, lh: real): bool {
        return (lx + lw > 0) && (lx < root.width) && (ly + lh > 0) && (ly < root.height);
    }

    function unregisterScreen(): void {
        if (registeredWorld) {
            registeredWorld.topology?.unregisterScreen(root.screenName);
            registeredWorld = null;
        }
    }

    function syncScreen(): void {
        if (registeredWorld && registeredWorld !== root.world)
            unregisterScreen();
        if (!root.world || !root.screenName || root.width <= 0 || root.height <= 0)
            return;
        registeredWorld = root.world;
        root.world.topology.registerScreen(root.screenName, root.screenX, root.screenY, root.width, root.height, root.borderThickness, root.floorOffset, root.ceilingOffset, root.leftOffset, root.rightOffset, root.shouldBeVisible);
    }

    function onUnload(): void {
        unregisterScreen();
    }

    function particleColor(role: string): color {
        if (role === "tertiary")
            return Colours.palette.tertiary;
        if (role === "secondary")
            return Colours.palette.secondary;
        return Colours.palette.primary;
    }

    visible: shouldBeVisible

    onWorldChanged: syncScreen()
    onWidthChanged: syncScreen()
    onHeightChanged: syncScreen()
    onScreenXChanged: syncScreen()
    onScreenYChanged: syncScreen()
    onBorderThicknessChanged: syncScreen()
    onFloorOffsetChanged: syncScreen()
    onCeilingOffsetChanged: syncScreen()
    onLeftOffsetChanged: syncScreen()
    onRightOffsetChanged: syncScreen()
    onShouldBeVisibleChanged: syncScreen()

    Component.onCompleted: Qt.callLater(syncScreen)
    Component.onDestruction: unregisterScreen()

    Process {
        id: extractor

        running: false
        command: ["unzip"]
        workingDirectory: "/tmp"
    }

    // Dropped food treats (click-through Pusheen-style sprites that pets trot over to eat).
    Repeater {
        model: root.world ? root.world.treats : null

        Image {
            required property string kind
            required property string homeScreen
            required property real worldX
            required property real worldY

            x: worldX - root.screenX - width / 2
            y: worldY - root.screenY - height / 2
            width: 40 * (root.world?.artScale ?? 1)
            height: 40 * (root.world?.artScale ?? 1)
            source: root.world ? root.world.catalog.treatUrl(kind) : ""
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            visible: root.world !== null && (root.world.sharedMonitors || homeScreen === root.screenName) && root.overlapsViewport(x, y, width, height)
        }
    }

    // Shared pet sprites overlapping this monitor.
    Repeater {
        model: root.world ? root.world.pets : []

        ShimejiSprite {
            required property PetAgent modelData

            world: root.world
            pet: modelData
            maskHost: root
            screenName: root.screenName
            screenX: root.screenX
            screenY: root.screenY
            screenWidth: root.width
            screenHeight: root.height
            imgPath: root.getImgPath()
        }
    }

    // Floating hearts, sparkles, and sleep icons (always click-through).
    Repeater {
        model: root.world ? root.world.particles : null

        MaterialIcon {
            required property string icon
            required property string colorRole
            required property real worldX
            required property real worldY
            required property real itemOpacity
            required property real itemScale

            x: worldX - root.screenX - implicitWidth / 2
            y: worldY - root.screenY - implicitHeight / 2
            text: icon
            fill: 1
            color: root.particleColor(colorRole)
            fontStyle: Tokens.font.icon.medium
            opacity: itemOpacity
            scale: itemScale
            visible: root.overlapsViewport(x, y, implicitWidth, implicitHeight)
        }
    }

    // Right-click quick-action menu overlay; mounted only on this screen while open.
    Loader {
        active: root.screen !== null && root.world !== null && root.world.menuPetId >= 0 && root.world.menuScreen === root.screenName && root.world.petById(root.world.menuPetId) !== null

        sourceComponent: PetMenu {
            screen: root.screen
            world: root.world
        }
    }
}
