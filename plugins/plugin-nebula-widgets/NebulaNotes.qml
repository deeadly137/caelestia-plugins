pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils

// Notes and to-dos for the notes and to-do cards, with the calls vacuited's NotesStore offers. The
// notes are the Notes plugin's (its `notes.state` store) while that plugin is enabled, so the card
// and the dashboard tab show the same notes; otherwise, and for to-dos always, they live in
// `nebulawidgets-notes.json`. An unreadable file is never overwritten.
Singleton {
    id: root

    readonly property var shared: Hooks.value("notes.state", null)
    readonly property bool sharedNotes: root.shared !== null

    property var ownNotes: []
    property var todos: []
    property bool loaded: false
    property string loadError: ""
    // Bumped on every change, for bindings that read the lists through functions
    property int version: 0

    readonly property var notes: root.sharedNotes ? Array.from(root.shared.notes ?? []).map(note => ({
                id: note.id,
                title: note.title ?? "",
                body: note.body ?? "",
                pinned: note.pinned === true,
                color: note.color ?? "none",
                listShapes: note.listShapes ?? ({}),
                updatedAt: note.updated ?? 0
            })) : root.ownNotes

    function save(): void {
        if (!root.loaded || root.loadError)
            return;
        store.setText(JSON.stringify({
            version: 1,
            notes: root.ownNotes,
            todos: root.todos
        }));
    }

    function addNote(title: string, body: string, pinned: bool, color: string, listShapes: var): var {
        if (root.sharedNotes) {
            const id = root.shared.add(title, body, {
                pinned: !!pinned,
                color: color || "none",
                listShapes: listShapes || {}
            });
            return root.notes.find(note => note.id === id) ?? null;
        }
        const now = Date.now();
        const note = {
            id: `note_${now}_${Math.floor(Math.random() * 1000)}`,
            title: title || "",
            body: body || "",
            pinned: !!pinned,
            color: color || "none",
            listShapes: listShapes || {},
            createdAt: now,
            updatedAt: now
        };
        root.ownNotes = [note, ...root.ownNotes];
        root.save();
        return note;
    }

    function updateNote(id: var, title: var, body: var, pinned: var, color: var, listShapes: var): bool {
        const patch = {};
        if (title !== undefined)
            patch.title = title;
        if (body !== undefined)
            patch.body = body;
        if (pinned !== undefined)
            patch.pinned = !!pinned;
        if (color !== undefined)
            patch.color = color;
        if (listShapes !== undefined)
            patch.listShapes = listShapes;
        if (root.sharedNotes) {
            root.shared.update(id, patch);
            return true;
        }
        let found = false;
        root.ownNotes = root.ownNotes.map(note => {
            if (note.id !== id)
                return note;
            found = true;
            return Object.assign({}, note, patch, {
                updatedAt: Date.now()
            });
        });
        if (found)
            saveTimer.restart();
        return found;
    }

    function togglePin(id: var): bool {
        const note = root.notes.find(n => n.id === id);
        return note ? root.updateNote(id, undefined, undefined, !note.pinned, undefined, undefined) : false;
    }

    function deleteNote(id: var): bool {
        if (root.sharedNotes) {
            root.shared.remove(id);
            return true;
        }
        const before = root.ownNotes.length;
        root.ownNotes = root.ownNotes.filter(note => note.id !== id);
        root.save();
        return root.ownNotes.length !== before;
    }

    function addTodo(title: string, due: string, repeating: bool): var {
        const clean = String(title || "").trim().slice(0, 300);
        if (clean.length === 0)
            return null;
        const now = Date.now();
        const todo = {
            id: `todo_${now}_${Math.floor(Math.random() * 1000)}`,
            title: clean,
            done: false,
            due: due || "",
            repeating: !!repeating,
            createdAt: now,
            shapeIndex: Math.floor(Math.random() * 1000)
        };
        root.todos = [todo, ...root.todos];
        root.save();
        return todo;
    }

    function toggleTodo(id: var): bool {
        let found = false;
        root.todos = root.todos.map(todo => {
            if (todo.id !== id)
                return todo;
            found = true;
            return Object.assign({}, todo, {
                done: !todo.done
            });
        });
        if (found)
            root.save();
        return found;
    }

    function deleteTodo(id: var): bool {
        const before = root.todos.length;
        root.todos = root.todos.filter(todo => todo.id !== id);
        root.save();
        return root.todos.length !== before;
    }

    // Open to-dos, newest first
    function getSortedTodos(): var {
        void root.version;
        return root.todos.filter(todo => todo && !todo.done).sort((a, b) => (b.createdAt || 0) - (a.createdAt || 0));
    }

    onNotesChanged: root.version++
    onTodosChanged: root.version++
    Component.onDestruction: {
        if (saveTimer.running)
            root.save();
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: root.save()
    }

    FileView {
        id: store

        path: `${Paths.state}/nebulawidgets-notes.json`
        printErrors: false

        onLoaded: {
            try {
                const data = JSON.parse(store.text() || "{}");
                root.ownNotes = Array.isArray(data.notes) ? data.notes : [];
                root.todos = Array.isArray(data.todos) ? data.todos : [];
                root.loadError = "";
            } catch (e) {
                root.loadError = String(e.message ?? e);
                console.warn("nebulawidgets: not saving notes,", store.path, "could not be read:", root.loadError);
            }
            root.loaded = true;
        }
        onLoadFailed: error => {
            root.loaded = true;
            if (error !== FileViewError.FileNotFound)
                root.loadError = FileViewError.toString(error);
        }
    }
}
