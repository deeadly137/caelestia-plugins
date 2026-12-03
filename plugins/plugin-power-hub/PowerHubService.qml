// Puts the power hub in place of the stock session menu: registers `session.replaced` so the stock
// menu stands aside, and a `drawers.overlay` component that each screen's drawer window
// instantiates. While a hub is on screen it takes all input and keeps the drawers open.
import QtQuick
import Quickshell.Hyprland
import Caelestia.Plugins
import qs.services
import deeadly137.powerhub

QtObject {
    id: root

    required property SettingsObject settings
    readonly property string owner: "deeadly137/powerhub"
    property var openHubs: []

    readonly property Component hub: Component {
        PowerHub {}
    }

    readonly property Connections hyprWatch: Connections {
        function onConfigReloaded(): void {
            root.applyLayerRules();
        }

        target: Hypr
    }

    readonly property Connections settingsWatch: Connections {
        function onChanged(): void {
            root.applyLayerRules();
        }

        target: root.settings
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
    // ones Colours sets for the shell's own layers; Hyprland drops it on a config reload, so it is
    // applied again then.
    function applyLayerRules(): void {
        if (root.settings.hyprshutdown !== true)
            return;
        const transparency = Colours.transparency;
        const rule = Hyprland.usingLua ? `eval hl.layer_rule({ match = { namespace = "hyprshutdown" }, %1 = %2 })` : "keyword layerrule %1 %2, match:namespace hyprshutdown";
        const enabled = Hyprland.usingLua ? transparency.enabled : (transparency.enabled ? 1 : 0);
        Hypr.extras.batchMessage([rule.arg("blur").arg(enabled), rule.arg("ignore_alpha").arg(Math.max(0, transparency.base - 0.03))]);
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.retract("drawers.overlay", "deeadly137/powerhub");
        Hooks.unregister("deeadly137/powerhub");
    }

    Component.onCompleted: {
        Hooks.setValue("session.replaced", root.owner, true);
        Hooks.inject("drawers.overlay", root.owner, root.hub, {
            settings: root.settings,
            service: root
        });
        root.applyLayerRules();
    }
}
