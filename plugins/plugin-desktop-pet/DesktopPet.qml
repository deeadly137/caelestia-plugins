pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.State
import qs.components
import qs.services
import qs.utils
import deeadly137.desktoppet

// Per-screen viewport host for the desktop pet plugin. Registers this screen's logical bounds and
// bar insets with ScreenTopology, binds plugin settings into PetWorld, and renders only the pets,
// treats, and particles overlapping this screen while keeping the rest of the layer click-through.
Item {
    id: root

    required property SettingsObject settings

    readonly property int spriteCount: Math.max(1, settings.count ?? 1)
    readonly property real artScale: settings.scale ?? 1
    readonly property bool autoHide: settings.autoHide ?? false
    readonly property bool sharedMonitors: settings.sharedMonitors ?? true
    readonly property bool interactionsEnabled: settings.interactions ?? true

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

    function syncScreen(): void {
        if (!root.screenName || root.width <= 0 || root.height <= 0)
            return;
        ScreenTopology.registerScreen(root.screenName, root.screenX, root.screenY, root.width, root.height, root.borderThickness, root.floorOffset, root.ceilingOffset, root.leftOffset, root.rightOffset, root.shouldBeVisible);
    }

    function particleColor(role: string): color {
        if (role === "tertiary")
            return Colours.palette.m3tertiary;
        if (role === "secondary")
            return Colours.palette.m3secondary;
        return Colours.palette.m3primary;
    }

    visible: shouldBeVisible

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

    Component.onDestruction: {
        ScreenTopology.unregisterScreen(root.screenName);
    }

    Binding {
        target: PetWorld
        property: "countSetting"
        value: root.spriteCount
    }

    Binding {
        target: PetWorld
        property: "scaleSetting"
        value: root.artScale
    }

    Binding {
        target: PetWorld
        property: "sharedMonitors"
        value: root.sharedMonitors
    }

    Binding {
        target: PetWorld
        property: "interactionsEnabled"
        value: root.interactionsEnabled
    }

    Process {
        id: extractor

        running: false
        command: ["unzip"]
        workingDirectory: "/tmp"
    }

    // Dropped food treats (click-through Pusheen-style sprites that pets trot over to eat).
    Repeater {
        model: PetWorld.treats

        Image {
            required property PetTreat modelData

            x: (modelData?.x ?? 0) - root.screenX - width / 2
            y: (modelData?.y ?? 0) - root.screenY - height / 2
            width: 40 * PetWorld.artScale
            height: 40 * PetWorld.artScale
            source: modelData ? PetCatalog.treatUrl(modelData.kind) : ""
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            visible: modelData !== null && (PetWorld.sharedMonitors || modelData.homeScreen === root.screenName) && root.overlapsViewport(x, y, width, height)
        }
    }

    // Shared pet sprites overlapping this monitor.
    Repeater {
        model: PetWorld.pets

        ShimejiSprite {
            required property PetAgent modelData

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
        model: PetWorld.particles

        MaterialIcon {
            required property PetParticle modelData

            x: (modelData?.x ?? 0) - root.screenX - implicitWidth / 2
            y: (modelData?.y ?? 0) - root.screenY - implicitHeight / 2
            text: modelData?.icon ?? ""
            fill: 1
            color: root.particleColor(modelData?.colorRole ?? "primary")
            fontStyle: Tokens.font.icon.medium
            opacity: modelData?.opacity ?? 0
            scale: modelData?.scale ?? 1
            visible: modelData !== null && root.overlapsViewport(x, y, implicitWidth, implicitHeight)
        }
    }

    // Right-click quick-action menu overlay for this screen.
    PetMenu {
        screen: root.screen
    }

    // `qs -c caelestia ipc call desktoppet feed donut` and friends; registered once by the first screen.
    Loader {
        active: root.screen === Quickshell.screens[0]

        sourceComponent: IpcHandler {
            function pet(): void {
                for (let i = 0; i < PetWorld.pets.length; i++)
                    PetWorld.petCat(PetWorld.pets[i], 3);
            }

            function feed(kind: string): void {
                PetWorld.feedFocused(kind);
            }

            function summon(): void {
                PetWorld.summonToFocused();
            }

            function hop(): void {
                for (let i = 0; i < PetWorld.pets.length; i++)
                    PetWorld.hopPet(PetWorld.pets[i], NaN);
            }

            target: "desktoppet"
        }
    }
}
