// The notes editor needs typed input, and the stock drawer window never takes keyboard focus.
// While the dashboard is open this asks for it; the shell ORs every `drawers.wantsKeyboard`
// provider, so this coexists with other dashboard plugins.
import QtQuick
import qs.services

QtObject {
    id: root

    readonly property string owner: "deeadly137/notes"

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/notes");
    }

    Component.onCompleted: Hooks.setFunction("drawers.wantsKeyboard", root.owner, state => state?.dashboard === true)
}
