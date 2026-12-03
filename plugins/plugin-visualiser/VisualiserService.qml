// Takes the place of the shell's own background visualiser while the plugin is enabled, and the
// first time it runs, carries that visualiser's settings over: auto-hide, blur, rounding, spacing
// and centre gap, plus the classic style when the shell's visualiser was switched on, so turning
// the plugin on does not change what is on screen.
import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.Plugins
import qs.services
import qs.utils

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/visualiser"
    readonly property string importMarker: `${Paths.state}/plugin-visualiser-imported`

    function importStock(): void {
        if (CUtils.fileExists(root.importMarker))
            return;

        const stock = GlobalConfig.background.visualiser;
        root.settings.autoHide = stock.autoHide;
        root.settings.blur = stock.blur;
        root.settings.rounding = stock.rounding;
        root.settings.spacing = stock.spacing;
        root.settings.centerGap = stock.centerGap;
        if (stock.enabled)
            root.settings.style = "classic";

        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && touch "$1"', "sh", root.importMarker]);
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/visualiser");
    }

    Component.onCompleted: {
        root.importStock();
        Hooks.setValue("background.visualiser.replaced", root.owner, true);
    }
}
