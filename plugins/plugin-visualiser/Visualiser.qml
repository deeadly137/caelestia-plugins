pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Caelestia.Components
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import Caelestia.Services
import qs.components
import qs.services
import qs.utils

// A GPU audio visualiser on the desktop, in five styles plus "classic", which is the shell's own
// visualiser (VisualiserBars); while the plugin is enabled the shell's one stands aside. The shaders and the motion (attack/decay,
// peak hold with gravity, onset sparks, bass-kick and beat energy, ambient idle) come from
// vacuited's shell (https://github.com/vacuited/shell, GPL-3.0), where they are a C++ item; here
// the motion runs in JavaScript and the bars reach the shader as uniforms.
Item {
    id: root

    required property SettingsObject settings

    readonly property int maxBars: 64
    readonly property var screen: Quickshell.screens.find(candidate => candidate.name === Config.screen) ?? null
    readonly property var monitor: root.screen ? Hypr.monitorFor(root.screen) : null
    readonly property bool workspaceOccupied: !(root.monitor?.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true)
    readonly property bool workspaceFullscreen: root.monitor?.activeWorkspace?.toplevels?.values.some(t => (t.lastIpcObject?.fullscreen ?? 0) > 0) ?? false
    readonly property bool shouldBeActive: !root.workspaceFullscreen && (!root.settings.autoHide || !root.workspaceOccupied)
    readonly property string barPosition: Hooks.barPosition(Config)
    readonly property int barZone: ShellState.componentsFor(root.screen)?.bar?.exclusiveZone ?? (Tokens.sizes.bar.innerWidth + Math.max(Tokens.padding.small, Config.border.thickness))

    // Motion state, one entry per bar
    property var display: []
    property var peaks: []
    property var holds: []
    property var velocities: []
    property var sparks: []
    property real beatEnergy: 0
    property real prevBass: 0
    property real silence: 0
    property real idleFactor: 0
    property real fadeOpacity: 1
    property real time: 0
    property bool idle: false
    property bool settled: false
    property bool fadedOut: false

    readonly property real liveThreshold: 0.012

    readonly property bool classic: root.settings.style === "classic"
    // The wallpaper behind the visualiser, blurred where it draws (the shell's visualiser does the
    // same). A widget cannot sample the shell's wallpaper item, so it draws the wallpaper image
    // itself; videos and live wallpapers are left alone.
    readonly property bool blurActive: root.settings.blur === true && !WallpaperHooks.externalActive && Images.isValidImageByName(Wallpapers.current ?? "")

    function styleOptions(): vector4d {
        const s = root.settings;
        switch (s.style) {
        case "bars":
            return Qt.vector4d(s.peakCaps ? 1 : 0, 0, 0, 0);
        case "wave":
            return Qt.vector4d(s.waveLayers, s.waveFill, s.waveCrest, 0);
        case "dots":
            return Qt.vector4d(s.dotSize, s.dotTrails ? 1 : 0, 0, 0);
        case "glow":
            return Qt.vector4d(s.glowSpread, s.glowAllEdges ? 1 : 0, 0, 0);
        default:
            return Qt.vector4d(s.auroraLayers, s.auroraSpeed, s.auroraShimmer, 0);
        }
    }

    function colour(c: color): vector4d {
        return Qt.vector4d(c.r, c.g, c.b, root.settings.opacity);
    }

    function wake(): void {
        root.settled = false;
    }

    function kick(): void {
        const strength = Math.max(0, Math.min(1, root.settings.beatReactivity));
        if (root.fadedOut || root.idle || strength <= 0.001)
            return;
        root.beatEnergy = Math.max(root.beatEnergy, strength);
        root.silence = 0;
        root.wake();
    }

    // vacuited's VisualiserView::advance(), step for step
    function advance(dt: real): void {
        const s = root.settings;
        const step = Math.max(0.0005, Math.min(0.1, dt));
        const ms = step * 1000;
        root.time = (root.time + step) % 3600;

        const target = Array.from(Audio.cava.values ?? []).slice(0, root.maxBars);
        const count = target.length;
        const display = root.display.length === count ? root.display : new Array(count).fill(0);
        const peaks = root.peaks.length === count ? root.peaks : new Array(count).fill(0);
        const holds = root.holds.length === count ? root.holds : new Array(count).fill(0);
        const velocities = root.velocities.length === count ? root.velocities : new Array(count).fill(0);
        const sparks = root.sparks.length === count ? root.sparks : new Array(count).fill(0);

        const maxInput = count > 0 ? Math.max(...target) : 0;
        const live = maxInput > root.liveThreshold;

        // Sub-bass kicks
        const bassBins = Math.min(count, 4);
        let bass = 0;
        for (let i = 0; i < bassBins; i++)
            bass += target[i];
        bass = bassBins > 0 ? bass / bassBins : 0;
        const bassDelta = bass - root.prevBass;
        root.prevBass = bass;
        if (live && bassDelta > 0.08 && s.beatReactivity > 0.001)
            root.beatEnergy = Math.max(root.beatEnergy, Math.min(1, bassDelta * 3.2) * s.beatReactivity);
        root.beatEnergy *= Math.exp(-ms / 140);
        if (root.beatEnergy < 0.001)
            root.beatEnergy = 0;

        // Silence and idle
        if (live) {
            root.silence = 0;
            root.idleFactor = Math.max(0, root.idleFactor - step / 0.25);
        } else {
            root.silence += step;
            if (root.silence >= s.idleTimeout)
                root.idleFactor = Math.min(1, root.idleFactor + step / 1.2);
        }
        root.idle = !live && root.silence >= s.idleTimeout;

        const fadeMode = s.idleMode === "fade";
        const targetFade = fadeMode && root.idle ? 0 : 1;
        root.fadeOpacity += (targetFade - root.fadeOpacity) * (1 - Math.exp(-ms / (targetFade < root.fadeOpacity ? 450 : 180)));
        if (Math.abs(targetFade - root.fadeOpacity) < 0.002)
            root.fadeOpacity = targetFade;

        if (fadeMode && root.idle && root.fadeOpacity <= 0.01) {
            root.fadeOpacity = 0;
            root.beatEnergy = 0;
            root.prevBass = 0;
            root.display = new Array(count).fill(0);
            root.peaks = new Array(count).fill(0);
            root.holds = new Array(count).fill(0);
            root.velocities = new Array(count).fill(0);
            root.sparks = new Array(count).fill(0);
            root.fadedOut = true;
            root.settled = true;
            root.upload();
            return;
        }
        root.fadedOut = false;

        const attack = 1 - Math.exp(-ms / Math.max(5, s.attackMs / 3));
        const decay = 1 - Math.exp(-ms / Math.max(10, s.decayMs / 3));
        const sens = Math.max(0, s.sensitivity);
        let maxDisplay = 0, maxPeak = 0, maxSpark = 0;

        for (let i = 0; i < count; i++) {
            const raw = target[i];
            const gained = raw > 0 && sens > 0 ? Math.min(1, Math.pow(raw * sens, 0.92)) : 0;
            const diff = gained - display[i];
            display[i] = Math.abs(diff) > 0.0005 ? display[i] + diff * (diff > 0 ? attack : decay) : gained;
            const val = display[i];
            maxDisplay = Math.max(maxDisplay, val);

            // Peak hold, then fall with gravity
            if (val >= peaks[i]) {
                peaks[i] = val;
                holds[i] = 0.2;
                velocities[i] = 0;
            } else if (holds[i] > 0) {
                holds[i] -= step;
            } else {
                velocities[i] += 1.6 * step;
                peaks[i] = Math.max(val, peaks[i] - velocities[i] * step);
            }
            maxPeak = Math.max(maxPeak, peaks[i]);

            // Onset sparks
            const sparkTarget = diff > 0 ? Math.min(1, diff * 2.5) : 0;
            sparks[i] += (sparkTarget - sparks[i]) * (1 - Math.exp(-ms / 90));
            if (sparks[i] < 0.0005 && sparkTarget <= 0)
                sparks[i] = 0;
            maxSpark = Math.max(maxSpark, sparks[i]);
        }

        root.display = display;
        root.peaks = peaks;
        root.holds = holds;
        root.velocities = velocities;
        root.sparks = sparks;
        root.upload();

        // Nothing moves any more: stop the frame loop until sound comes back
        const fadeDone = fadeMode ? root.silence >= s.idleTimeout && root.fadeOpacity < 0.002 : Math.abs(root.fadeOpacity - targetFade) < 0.002;
        if (s.idleMode !== "ambient" && !live && maxDisplay < 0.001 && maxPeak < 0.001 && maxSpark < 0.001 && root.beatEnergy < 0.001 && fadeDone)
            root.settled = true;
    }

    // Four bars per vec4 uniform
    function upload(): void {
        const pack = (list, slot) => Qt.vector4d(list[slot * 4] ?? 0, list[slot * 4 + 1] ?? 0, list[slot * 4 + 2] ?? 0, list[slot * 4 + 3] ?? 0);
        for (let slot = 0; slot < root.maxBars / 4; slot++) {
            effect[`bv${slot}`] = pack(root.display, slot);
            effect[`bp${slot}`] = pack(root.peaks, slot);
            effect[`bs${slot}`] = pack(root.sparks, slot);
        }
        effect.barCount = Math.max(1, root.display.length);
    }

    opacity: root.shouldBeActive ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }

    ServiceRef {
        service: root.visible ? Audio.cava : null
    }

    ServiceRef {
        service: root.visible && root.settings.beatReactivity > 0.001 && !root.idle && !root.settled ? Audio.beatTracker : null
    }

    Connections {
        function onBeat(): void {
            root.kick();
        }

        target: Audio.beatTracker
        enabled: root.visible
    }

    Connections {
        function onValuesChanged(): void {
            if (root.settled && Math.max(0, ...Array.from(Audio.cava.values ?? [])) > (root.fadedOut ? root.liveThreshold : 0.001))
                root.wake();
        }

        target: Audio.cava
        enabled: root.visible
    }

    Connections {
        // Any change of look has to be drawn even while the visualiser rests
        function onChanged(): void {
            root.wake();
        }

        target: root.settings
    }

    FrameAnimation {
        running: root.visible && !root.settled && !root.classic
        onTriggered: root.advance(frameTime)
    }

    Image {
        id: wallpaperCopy

        anchors.fill: parent
        source: root.blurActive ? Wallpapers.current : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.width, root.height)
    }

    ShaderEffectSource {
        id: wallpaperSource

        anchors.fill: parent
        sourceItem: wallpaperCopy
        hideSource: true
        visible: false
    }

    ShaderEffectSource {
        id: maskSource

        anchors.fill: parent
        sourceItem: root.classic ? classicArea : effect
        visible: false
    }

    Loader {
        anchors.fill: parent
        active: root.blurActive && wallpaperCopy.status === Image.Ready

        sourceComponent: MultiEffect {
            source: wallpaperSource
            maskSource: maskSource
            maskEnabled: true
            maskThresholdMin: 0.05
            blurEnabled: true
            blur: 1
            blurMax: 32
            autoPaddingEnabled: false
        }
    }

    ShaderEffect {
        id: effect

        property real barCount: 1
        readonly property vector4d dims: Qt.vector4d(width, height, root.screen?.devicePixelRatio ?? 1, root.time)
        readonly property vector4d params0: Qt.vector4d(barCount, Math.max(0, Tokens.rounding.medium * root.settings.rounding), Math.max(0, Tokens.spacing.extraSmall * root.settings.spacing), Math.max(0.1, Math.min(0.8, root.settings.heightScale)))
        readonly property vector4d params1: Qt.vector4d(["bottom", "top", "left", "right", "center"].indexOf(root.settings.position) < 0 ? 0 : ["bottom", "top", "left", "right", "center"].indexOf(root.settings.position), root.settings.layout === "full" ? 1 : 0, root.settings.mirrored ? 1 : 0, root.settings.layout === "symmetric" ? 0 : Math.max(0, Math.min(0.9, root.settings.centerGap)))
        readonly property vector4d params2: Qt.vector4d(Math.max(0, ["tritone", "vertical", "horizontal", "amplitude"].indexOf(root.settings.gradientMode)), Math.max(0, Math.min(1, root.settings.glow)), Math.max(0, Math.min(1, root.beatEnergy)), root.settings.idleMode === "ambient" ? root.idleFactor : 0)
        readonly property vector4d styleOpts: root.styleOptions()
        readonly property vector4d primaryColor: root.colour(Colours.palette.primary)
        readonly property vector4d secondaryColor: root.colour(Colours.palette.inversePrimary)
        readonly property vector4d accentColor: root.colour(Colours.palette.tertiary)
        property vector4d bv0
        property vector4d bv1
        property vector4d bv2
        property vector4d bv3
        property vector4d bv4
        property vector4d bv5
        property vector4d bv6
        property vector4d bv7
        property vector4d bv8
        property vector4d bv9
        property vector4d bv10
        property vector4d bv11
        property vector4d bv12
        property vector4d bv13
        property vector4d bv14
        property vector4d bv15
        property vector4d bp0
        property vector4d bp1
        property vector4d bp2
        property vector4d bp3
        property vector4d bp4
        property vector4d bp5
        property vector4d bp6
        property vector4d bp7
        property vector4d bp8
        property vector4d bp9
        property vector4d bp10
        property vector4d bp11
        property vector4d bp12
        property vector4d bp13
        property vector4d bp14
        property vector4d bp15
        property vector4d bs0
        property vector4d bs1
        property vector4d bs2
        property vector4d bs3
        property vector4d bs4
        property vector4d bs5
        property vector4d bs6
        property vector4d bs7
        property vector4d bs8
        property vector4d bs9
        property vector4d bs10
        property vector4d bs11
        property vector4d bs12
        property vector4d bs13
        property vector4d bs14
        property vector4d bs15

        anchors.fill: parent
        anchors.leftMargin: root.barPosition === "left" ? root.barZone : Config.border.thickness
        anchors.rightMargin: root.barPosition === "right" ? root.barZone : Config.border.thickness
        anchors.topMargin: root.barPosition === "top" ? root.barZone : Config.border.thickness
        anchors.bottomMargin: root.barPosition === "bottom" ? root.barZone : Config.border.thickness
        visible: !root.classic
        opacity: root.fadeOpacity
        blending: true
        vertexShader: Qt.resolvedUrl("shaders/visualiser.vert.qsb")
        fragmentShader: Qt.resolvedUrl(`shaders/visualiser_${["aurora", "bars", "wave", "dots", "glow"].includes(root.settings.style) ? root.settings.style : "aurora"}.frag.qsb`)
    }

    // The classic style: the shell's own spring-animated bars, turned to face the chosen edge
    Item {
        id: classicArea

        readonly property string edge: ["top", "left", "right"].includes(root.settings.position) ? root.settings.position : "bottom"
        readonly property bool sideways: classicArea.edge === "left" || classicArea.edge === "right"

        anchors.fill: effect
        visible: root.classic
        opacity: root.shouldBeActive ? 1 : 0

        Item {
            anchors.centerIn: parent
            width: classicArea.sideways ? parent.height : parent.width
            height: classicArea.sideways ? parent.width : parent.height
            rotation: ({
                    "bottom": 0,
                    "top": 180,
                    "left": 90,
                    "right": -90
                })[classicArea.edge]

            Loader {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                // VisualiserBars caps bars at 40% of its height; size it so they reach heightScale
                height: parent.height * Math.max(0.1, Math.min(0.8, root.settings.heightScale)) / 0.4
                active: root.classic && classicArea.opacity > 0

                sourceComponent: Item {
                    ServiceRef {
                        service: Audio.cava
                    }

                    VisualiserBars {
                        id: bars

                        anchors.fill: parent
                        values: Audio.cava.values
                        primaryColor: Qt.alpha(Colours.palette.primary, root.settings.opacity)
                        secondaryColor: Qt.alpha(Colours.palette.inversePrimary, root.settings.opacity)
                        rounding: Tokens.rounding.medium * root.settings.rounding
                        spacing: Tokens.spacing.extraSmall * root.settings.spacing
                        centerGap: root.settings.layout === "split" ? Math.max(0, Math.min(0.9, root.settings.centerGap)) : 0
                        animationDuration: Tokens.anim.durations.normal
                    }

                    FrameAnimation {
                        running: !bars.settled
                        onTriggered: bars.advance(frameTime)
                    }
                }
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
