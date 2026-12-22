// Power+: the battery popout, the keep-awake modes and the power hub in one plugin, each behind
// its own switch. A switched-off feature registers nothing, so the shell's own popout, keep-awake
// card and session menu are back for it.
//   battery    `popouts.pluginOff("battery")` answers true while it is off
//   keep awake the `utilities.keepAwake` card, `idle.blockAction`, the `keepawake.service` value the
//              quick toggle reads, and `utilities.toggleHidden("keepawake")` while it is off
//   power hub  `session.replaced` plus the `drawers.overlay` hub on every screen
import QtQuick
import Quickshell.Hyprland
import Caelestia.Plugins
import Caelestia.Scheme
import qs.services
import deeadly137.powerplus

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/powerplus"

    readonly property bool batteryOn: root.settings.battery.enabled === true
    readonly property bool keepAwakeOn: root.settings.keepAwake.enabled === true
    readonly property bool powerHubOn: root.settings.powerHub.enabled === true
    readonly property bool hyprshutdownOn: root.settings.powerHub.hyprshutdown === true

    // Power hub
    property var openHubs: []

    readonly property Component hub: Component {
        PowerHub {}
    }

    // Keep awake
    readonly property KeepAwake keepAwake: KeepAwake {}

    readonly property Component keepAwakeCard: Component {
        KeepAwakeCard {}
    }

    readonly property Connections hyprWatch: Connections {
        function onConfigReloaded(): void {
            root.applyLayerRules();
        }

        target: Hypr
    }

    function setOpen(hub: var, open: bool): void {
        const others = root.openHubs.filter(item => item !== hub);
        root.openHubs = open ? [...others, hub] : others;
        if (root.openHubs.length > 0) {
            Hooks.setValue("drawers.overlayInput", root.owner, true);
            Hooks.setValue("drawers.holdOpen", root.owner, true);
        } else {
            Hooks.clearValue("drawers.overlayInput", root.owner);
            Hooks.clearValue("drawers.holdOpen", root.owner);
        }
    }

    // hyprshutdown's overlay gets the same blur as the shell's drawers. A runtime rule like the
    // ones the shell sets for its's own layers; Hyprland drops it on a config reload, so it is
    // applied again then.
    function applyLayerRules(): void {
        if (!root.powerHubOn || root.settings.powerHub.hyprshutdown !== true)
            return;
        const transparency = Tokens.transparency;
        const rule = Hyprland.usingLua ? `eval hl.layer_rule({ match = { namespace = "hyprshutdown" }, %1 = %2 })` : "keyword layerrule %1 %2, match:namespace hyprshutdown";
        const enabled = Hyprland.usingLua ? transparency.enabled : (transparency.enabled ? 1 : 0);
        Hypr.extras.batchMessage([rule.arg("blur").arg(enabled), rule.arg("ignore_alpha").arg(Math.max(0, transparency.base - 0.03))]);
    }

    // Registers what is switched on and takes back what is switched off
    function sync(): void {
        if (root.powerHubOn) {
            Hooks.setValue("session.replaced", root.owner, true);
            if (Hooks.slot("drawers.overlay").every(entry => entry.component !== root.hub))
                Hooks.inject("drawers.overlay", root.owner, root.hub, {
                    settings: root.settings.powerHub,
                    service: root
                });
        } else {
            Hooks.clearValue("session.replaced", root.owner);
            Hooks.retract("drawers.overlay", root.owner);
            root.setOpen(null, false);
        }

        if (root.keepAwakeOn) {
            Hooks.setValue("keepawake.service", root.owner, root.keepAwake);
            Hooks.setFunction("idle.blockAction", root.owner, action => root.keepAwake.mode === root.keepAwake.noSleep && action !== "lock" && action !== "unlock");
            if (Hooks.slot("utilities.keepAwake").every(entry => entry.component !== root.keepAwakeCard))
                Hooks.inject("utilities.keepAwake", root.owner, root.keepAwakeCard, {
                    service: root.keepAwake
                });
        } else {
            Hooks.clearValue("keepawake.service", root.owner);
            Hooks.clearFunction("idle.blockAction", root.owner);
            Hooks.retract("utilities.keepAwake", root.owner);
            // The "no sleep" mode only exists while the feature does
            if (root.keepAwake.mode === root.keepAwake.noSleep)
                root.keepAwake.setMode(root.keepAwake.off);
        }

        root.applyLayerRules();
        // The popout and quick-toggle hosts ask the functions above again
        Hooks.bump();
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.retract("drawers.overlay", "deeadly137/powerplus");
        Hooks.retract("utilities.keepAwake", "deeadly137/powerplus");
        Hooks.unregister("deeadly137/powerplus");
    }

    onBatteryOnChanged: root.sync()
    onKeepAwakeOnChanged: root.sync()
    onPowerHubOnChanged: root.sync()
    onHyprshutdownOnChanged: root.applyLayerRules()

    Component.onCompleted: {
        // These two read the switches every time, so they are registered once
        Hooks.setFunction("popouts.pluginOff", root.owner, name => name === "battery" && !root.batteryOn);
        Hooks.setFunction("utilities.toggleHidden", root.owner, id => id === "keepawake" && !root.keepAwakeOn);
        root.sync();
    }
}
