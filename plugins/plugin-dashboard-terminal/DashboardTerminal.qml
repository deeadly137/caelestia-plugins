// The terminal tab needs typed input, and the stock drawer window never takes keyboard focus.
// While the dashboard is open this asks for it; other plugins can ask for their own drawers at the
// same time, since the shell ORs every `drawers.wantsKeyboard` provider.
import QtQuick
import qs.services

QtObject {
    id: root

    readonly property string owner: "deeadly137/dashterminal"

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/dashterminal");
    }

    Component.onCompleted: Hooks.setFunction("drawers.wantsKeyboard", root.owner, state => state?.dashboard === true)
}
