// Clipboard history for the launcher provider. It outlives the provider, which is loaded again with
// every launcher, so the last listing shows at once while `cliphist list` runs. Favourites live next to the plugin's other state rather than in
// `plugins.json`, because an array would show up as a text row on the generated settings page.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Caelestia
import Caelestia.Plugins
import qs.services
import qs.utils

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/launcherplus/clipboard"
    // `caelestia clipboard` from the MiDnight CLI calls the shell's `launcher` IPC target, which opens the
    // launcher on this action (`>clipboard ` with the default prefix), straight into this plugin's list.
    readonly property string launcherAction: String(root.settings?.clipboard?.action ?? "clipboard")
    readonly property string stateDir: `${Paths.state}/clipboard`
    readonly property string favouritesPath: `${root.stateDir}/favourites.json`

    // Bumped when a listing lands, so provider bindings that read `items` re-evaluate.
    property int revision: 0
    property var items: []
    property bool loaded: false
    property bool loading: false

    property var favouriteClips: []
    property bool favouritesLoaded: false

    // Whether the dots' clipboard keys (`kbClipboard`, `kbClipboardDel`) may be pointed at this list
    readonly property bool useKeybind: root.settings?.clipboard?.useKeybind ?? true
    property bool keybindChecked: false
    property var claimedKeys: []

    // Edits the user's hypr-user.lua; see clipboard_bind.lua
    readonly property Process keybindWriter: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const result = text.trim();
                if (result === "added")
                    Toaster.toast(`${root.claimedKeys.join(" and ")} now ${root.claimedKeys.length > 1 ? "open" : "opens"} this clipboard`, "Launcher+ added this to your hypr-user.lua. To undo, turn off \"Use the clipboard keys\" in its settings.", "keyboard", Toast.Warning, 15000);
                else if (result === "removed")
                    Toaster.toast("Clipboard keys restored", "Launcher+ removed its lines from your hypr-user.lua.", "keyboard");
                if (result)
                    Quickshell.execDetached(["hyprctl", "reload"]);
            }
        }
    }

    readonly property Process lister: Process {
        running: false
        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.items = root.parse(text).filter(item => !root.deleting.includes(item.id));
                root.loaded = true;
                root.loading = false;
                root.revision++;
            }
        }

        // A missing `cliphist` never produces stdout. Mark the attempt finished so the providers
        // do not retry on every keystroke.
        onExited: {
            if (!root.loading)
                return;
            root.loaded = true;
            root.loading = false;
            root.revision++;
        }
    }

    // Ids being deleted; a listing that started before may still have them
    property var deleting: []

    readonly property Process deleter: Process {
        property var ids: []

        onExited: code => {
            root.deleting = root.deleting.filter(id => !root.deleter.ids.includes(id));
            if (code !== 0) {
                Toaster.toast("Couldn't delete the clip", "cliphist failed to remove it from the history.", "content_paste_off", Toast.Error);
                root.refresh(true);
            }
            root.deleteNext();
        }
    }

    readonly property FileView favouritesFile: FileView {
        path: root.favouritesPath
        printErrors: false

        onLoaded: root.applyFavourites(text())
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[clipboard] failed to load", root.favouritesPath, error);
            root.favouritesLoaded = true;
        }
    }

    function refresh(force: bool): void {
        if (root.loading)
            return;
        if (root.loaded && !force)
            return;
        root.loading = true;
        root.lister.running = true;
    }

    // Called when the clipboard list is used. With the Caelestia dots, their clipboard keys open
    // fuzzel; point them here, once, and only those whose stock bind is active and alone on its key.
    function claimKeybind(): void {
        const store = Hooks.value("keybinds.store");
        if (root.keybindChecked || !root.useKeybind || !Hyprland.usingLua || !store?.loaded || !store.loadedWithLua)
            return;
        root.keybindChecked = true;

        const binds = store.keybinds;
        const names = [];
        const keys = [];
        const claim = (name, action) => {
            const stock = binds.filter(b => action.test(b.action));
            if (stock.length === 0 || stock.some(s => binds.some(b => b.bind === s.bind && b.action !== s.action)))
                return;
            names.push(name);
            keys.push(...stock.map(b => b.bind));
        };
        // Someone who bound a key to this list themselves may want fuzzel on the other one
        if (!binds.some(b => b.action === "global caelestia-plugins:clipboard"))
            claim("kbClipboard", /^exec .*caelestia clipboard( pick)?$/);
        claim("kbClipboardDel", /^exec .*caelestia clipboard (delete|-d|--delete)$/);
        if (names.length === 0)
            return;
        root.claimedKeys = keys;
        root.writeKeybind("add", names);
    }

    function writeKeybind(mode: string, names: var): void {
        const script = decodeURIComponent(String(Qt.resolvedUrl("clipboard_bind.lua")).split("?")[0].replace(/^file:\/\//, ""));
        root.keybindWriter.command = ["lua", script, mode, `${root.stateDir}/keybind-added`, ...names];
        root.keybindWriter.running = true;
    }

    // `cliphist list` writes `<id>\t<preview>` per line. Binary entries keep their
    // `[[ binary data ... ]]` placeholder, which is what the row shows instead of decoding.
    function parse(output: string): var {
        const result = [];
        const lines = String(output ?? "").split("\n");

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (!line)
                continue;

            const tab = line.indexOf("\t");
            if (tab <= 0)
                continue;

            const id = parseInt(line.slice(0, tab), 10);
            const raw = line.slice(tab + 1);
            // Some apps (browsers copying a link, WhatsApp) offer only UTF-16 text, which cliphist
            // stores as is: every character is followed by a NUL. Show it without them and convert
            // it when copying.
            const utf16 = raw.indexOf("\u0000") >= 0;
            const preview = (utf16 ? raw.replace(/\u0000/g, "") : raw).trim();
            if (!Number.isFinite(id) || preview.length === 0)
                continue;

            result.push({
                id: id,
                preview: preview,
                utf16: utf16,
                isImage: preview.startsWith("[[ binary data ")
            });
        }

        return result;
    }

    function applyFavourites(raw: string): void {
        try {
            const data = JSON.parse(raw);
            root.favouriteClips = Array.isArray(data) ? data.map(String) : [];
        } catch (e) {
            root.favouriteClips = [];
        }
        root.favouritesLoaded = true;
    }

    function toggleFavourite(id: var): void {
        // Do not overwrite a list that has not been read yet; the store loads at shell start.
        if (!root.favouritesLoaded)
            return;

        const key = String(id);
        const list = [...root.favouriteClips];
        const index = list.indexOf(key);
        if (index >= 0)
            list.splice(index, 1);
        else
            list.push(key);
        root.favouriteClips = list;
        root.favouritesFile.setText(JSON.stringify(list));
    }

    function remove(id: int): void {
        root.deleting = [...root.deleting, id];
        root.items = root.items.filter(item => item.id !== id);
        if (root.favouriteClips.includes(String(id)))
            root.toggleFavourite(id);
        root.deleteNext();
    }

    // One process at a time, since cliphist locks its database
    function deleteNext(): void {
        if (root.deleter.running || root.deleting.length === 0)
            return;
        root.deleter.ids = root.deleting;
        root.deleter.command = ["sh", "-c", "printf '%s\\n' \"$@\" | cliphist delete", "sh", ...root.deleting.map(String)];
        root.deleter.running = true;
    }

    function onUnload(): void {
        Hooks.clearValue("clipboard.store", "deeadly137/launcherplus/clipboard");
        Hooks.clearValue("launcher.action.clipboard", "deeadly137/launcherplus/clipboard");
    }

    onUseKeybindChanged: {
        root.keybindChecked = false;
        if (!root.useKeybind)
            root.writeKeybind("remove", []);
    }

    onLauncherActionChanged: Hooks.setValue("launcher.action.clipboard", root.owner, root.launcherAction)

    Component.onCompleted: {
        Hooks.setValue("clipboard.store", root.owner, root);
        Hooks.setValue("launcher.action.clipboard", root.owner, root.launcherAction);
        Quickshell.execDetached(["mkdir", "-p", root.stateDir]);
    }
}
