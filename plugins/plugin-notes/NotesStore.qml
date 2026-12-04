// The notes list and its file, owned by the plugin's `custom` entry point for as long as the
// plugin is enabled and published as the `notes.state` hook value: the dashboard tab and other
// plugins (Nebula Widgets' notes card) edit the same notes. Saving is only allowed once the
// existing file has been read successfully, so an unreadable file is never overwritten.
import QtQuick
import Quickshell.Io
import Caelestia.I18n
import qs.utils

QtObject {
    id: root

    // [{id, title, body, updated, …}]; fields other plugins add (pinned, colour) are kept
    property var notes: []
    property bool ready: false
    property string loadError: ""
    readonly property string notesPath: `${Paths.state}/notes_tab.json`

    readonly property FileView file: FileView {
        path: root.notesPath
        watchChanges: false
        printErrors: false

        onLoaded: {
            const text = root.file.text();
            try {
                const data = text.trim() === "" ? [] : JSON.parse(text);
                if (!Array.isArray(data))
                    throw new Error("not a list of notes");
                // Older notes have no id; give them one so they can be addressed by it
                let stamp = Date.now();
                root.notes = data.map(note => note && note.id !== undefined ? note : Object.assign({}, note, {
                        id: stamp++
                    }));
                root.loadError = "";
            } catch (e) {
                root.notes = [];
                root.loadError = String(e.message ?? e);
                console.warn("notes: not saving,", root.notesPath, "could not be read:", root.loadError);
            }
            root.ready = true;
        }

        // A missing file is simply the first start
        onLoadFailed: error => {
            root.ready = true;
            if (error !== FileViewError.FileNotFound)
                root.loadError = FileViewError.toString(error);
        }
    }

    readonly property Timer saveTimer: Timer {
        interval: 400
        onTriggered: root.save()
    }

    function save(): void {
        if (root.ready && !root.loadError)
            root.file.setText(JSON.stringify(root.notes));
    }

    function indexOf(id: var): int {
        return root.notes.findIndex(note => note.id === id);
    }

    // Ids are creation times, made unique when two notes are added within the same millisecond
    property double lastId: 0

    function nextId(): double {
        root.lastId = Math.max(Date.now(), root.lastId + 1, ...root.notes.map(note => Number(note.id) || 0).map(id => id + 1));
        return root.lastId;
    }

    // Adds a note at the top and returns its id
    function add(title: string, body: string, extra: var): var {
        const note = Object.assign({
            id: root.nextId(),
            title: title || Tr.tr("Untitled"),
            body: body ?? "",
            updated: Date.now()
        }, extra ?? {});
        root.notes = [note, ...root.notes];
        root.saveTimer.restart();
        return note.id;
    }

    function update(id: var, patch: var): void {
        const index = root.indexOf(id);
        if (index < 0)
            return;
        const arr = root.notes.slice();
        arr[index] = Object.assign({}, arr[index], patch, {
            updated: Date.now()
        });
        root.notes = arr;
        root.saveTimer.restart();
    }

    function remove(id: var): void {
        const index = root.indexOf(id);
        if (index < 0)
            return;
        const arr = root.notes.slice();
        arr.splice(index, 1);
        root.notes = arr;
        root.saveTimer.restart();
    }

    Component.onCompleted: root.file.reload()
    // Disabling the plugin must not lose the last keystrokes
    Component.onDestruction: {
        if (root.saveTimer.running)
            root.save();
    }
}
