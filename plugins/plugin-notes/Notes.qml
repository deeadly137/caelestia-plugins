// Owns the notes (NotesStore) and publishes them as the `notes.state` hook value. The notes editor
// also needs typed input, and the stock drawer window never takes keyboard focus: while the
// dashboard is open this asks for it; the shell ORs every `drawers.wantsKeyboard` provider, so this
// coexists with other dashboard plugins.
import QtQuick
import qs.services
import deeadly137.notes

QtObject {
    id: root

    readonly property string owner: "deeadly137/notes"

    readonly property NotesStore store: NotesStore {}

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/notes");
    }

    Component.onCompleted: {
        Hooks.setValue("notes.state", root.owner, root.store);
        Hooks.setFunction("drawers.wantsKeyboard", root.owner, state => state?.dashboard === true);
    }
}
