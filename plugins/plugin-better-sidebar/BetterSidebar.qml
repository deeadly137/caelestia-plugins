// Sidebar behaviour that goes with the AI and News pages: the utilities panel no longer opens
// together with the sidebar (MiDnight's layout), and the drawer window takes keyboard focus while
// the sidebar is open so the AI input can be typed into. Disabling the plugin restores both.
import QtQuick
import qs.services

QtObject {
    id: root

    readonly property string owner: "deeadly137/bettersidebar"

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/bettersidebar");
    }

    Component.onCompleted: {
        Hooks.setValue("utilities.openWithSidebar", root.owner, false);
        Hooks.setFunction("drawers.wantsKeyboard", root.owner, state => state?.sidebar === true);
    }
}
