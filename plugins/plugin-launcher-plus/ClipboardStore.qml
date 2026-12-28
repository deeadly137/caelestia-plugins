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
    readonly property string thumbDir: `${Quickshell.env("XDG_RUNTIME_DIR") || Paths.cache}/caelestia-clipboard-thumbs`
    readonly property int maxThumbCache: 60

    // Bumped when a listing lands, so provider bindings that read `items` re-evaluate.
    property int revision: 0
    property var items: []
    property bool loaded: false
    property bool loading: false

    // Runtime tmpfs thumbnail cache (never written to persistent disk).
    property int thumbRevision: 0
    property var thumbPaths: ({})
    property var thumbPending: ({})
    property var thumbQueue: []
    property var thumbOrder: []

    property var favouriteClips: []
    property bool favouritesLoaded: false

    // Whether the dots' clipboard keys (`kbClipboard`, `kbClipboardDel`) and emoji key (`kbEmoji`) may be
    // pointed at Launcher+
    readonly property bool useKeybind: root.settings?.clipboard?.useKeybind ?? true
    readonly property bool useEmojiKeybind: root.settings?.emoji?.useKeybind ?? true
    property bool keybindChecked: false
    property bool emojiKeybindChecked: false
    // Runs of clipboard_bind.lua still to do: `{ mode, names, title }`
    property var keybindEdits: []

    // Edits the user's hypr-user.lua; see clipboard_bind.lua
    readonly property Process keybindWriter: Process {
        property string title: ""

        stdout: StdioCollector {
            onStreamFinished: {
                const result = text.trim();
                if (result === "added")
                    Toaster.toast(root.keybindWriter.title, "Launcher+ added this to your hypr-user.lua. To undo, turn off \"Use the clipboard keys\" or \"Use the emoji key\" in its settings.", "keyboard", Toast.Warning, 15000);
                else if (result === "removed")
                    Toaster.toast(root.keybindWriter.title, "Launcher+ removed this from your hypr-user.lua.", "keyboard");
                if (result)
                    Quickshell.execDetached(["hyprctl", "reload"]);
            }
        }

        onExited: root.nextKeybindEdit()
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

    // Serial image thumbnail decoder writing atomically into private runtime tmpfs.
    readonly property Process thumbDecoder: Process {
        property string currentKey: ""
        property string currentPath: ""

        onExited: code => {
            const key = root.thumbDecoder.currentKey;
            const outPath = root.thumbDecoder.currentPath;
            root.thumbDecoder.currentKey = "";
            root.thumbDecoder.currentPath = "";

            const pending = Object.assign({}, root.thumbPending);
            delete pending[key];
            root.thumbPending = pending;

            if (code === 0 && key && outPath) {
                const paths = Object.assign({}, root.thumbPaths);
                paths[key] = `file://${outPath}`;
                root.thumbPaths = paths;

                const order = root.thumbOrder.filter(k => k !== key);
                order.push(key);
                while (order.length > root.maxThumbCache) {
                    const evicted = order.shift();
                    root.purgeThumb(evicted);
                }
                root.thumbOrder = order;
                root.thumbRevision++;
            }

            root.pumpThumbQueue();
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

    // The dots' binds once they are read, or null without the dots' Lua config
    function dotsBinds(): var {
        const store = Hooks.value("keybinds.store");
        return Hyprland.usingLua && store?.loaded && store.loadedWithLua ? store.keybinds : null;
    }

    // The keys of a stock fuzzel bind, if it is active and alone on them
    function stockKeys(binds: var, action: var): var {
        const stock = binds.filter(b => action.test(b.action));
        return stock.some(s => binds.some(b => b.bind === s.bind && b.action !== s.action)) ? [] : stock.map(b => b.bind);
    }

    // Called when the clipboard list is used. With the Caelestia dots, their clipboard keys open fuzzel;
    // point them here, once.
    function claimKeybind(): void {
        const binds = root.dotsBinds();
        if (root.keybindChecked || !root.useKeybind || !binds)
            return;
        root.keybindChecked = true;

        // Someone who bound a key to this list themselves may want fuzzel on the other one
        const bound = binds.some(b => b.action === "global caelestia-plugins:clipboard");
        const pick = bound ? [] : root.stockKeys(binds, /^exec .*caelestia clipboard( pick)?$/);
        const del = root.stockKeys(binds, /^exec .*caelestia clipboard (delete|-d|--delete)$/);
        const names = [...(pick.length > 0 ? ["kbClipboard"] : []), ...(del.length > 0 ? ["kbClipboardDel"] : [])];
        const keys = [...pick, ...del];
        if (names.length > 0)
            root.editKeybinds("add", names, `${keys.join(" and ")} now ${keys.length > 1 ? "open" : "opens"} this clipboard`);
    }

    // The same for the emoji key, called when the emoji list is used
    function claimEmojiKeybind(): void {
        const binds = root.dotsBinds();
        if (root.emojiKeybindChecked || !root.useEmojiKeybind || !binds)
            return;
        root.emojiKeybindChecked = true;

        const keys = binds.some(b => b.action === "global caelestia-plugins:emoji") ? [] : root.stockKeys(binds, /^exec .*caelestia emoji( pick| -p| --picker)?$/);
        if (keys.length > 0)
            root.editKeybinds("add", ["kbEmoji"], `${keys.join(" and ")} now ${keys.length > 1 ? "open" : "opens"} this emoji list`);
    }

    function editKeybinds(mode: string, names: var, title: string): void {
        root.keybindEdits = [...root.keybindEdits,
            {
                mode: mode,
                names: names,
                title: title
            }
        ];
        if (!root.keybindWriter.running)
            root.nextKeybindEdit();
    }

    function nextKeybindEdit(): void {
        if (root.keybindEdits.length === 0)
            return;
        const edit = root.keybindEdits[0];
        root.keybindEdits = root.keybindEdits.slice(1);
        const script = decodeURIComponent(String(Qt.resolvedUrl("clipboard_bind.lua")).split("?")[0].replace(/^file:\/\//, ""));
        root.keybindWriter.title = edit.title;
        root.keybindWriter.command = ["lua", script, edit.mode, `${root.stateDir}/keybind-added`, ...edit.names];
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
        root.purgeThumb(String(id));
        root.deleteNext();
    }

    function clearUnpinned(): void {
        const pinned = new Set(Array.isArray(root.favouriteClips) ? root.favouriteClips.map(String) : []);
        const toDelete = [];
        const kept = [];

        for (const item of root.items) {
            if (pinned.has(String(item.id))) {
                kept.push(item);
            } else {
                toDelete.push(item.id);
                root.purgeThumb(String(item.id));
            }
        }

        if (toDelete.length === 0)
            return;

        root.deleting = [...root.deleting, ...toDelete];
        root.items = kept;
        root.revision++;
        root.deleteNext();
        Toaster.toast("History cleared", "Unpinned clipboard entries removed", "delete_sweep");
    }

    function thumbExtFor(item: var): string {
        const meta = String(item?.preview ?? "").replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "");
        const m = meta.match(/^.+?\s+([a-z0-9]+)\s+\d+x\d+$/i);
        const fmt = m ? m[1].toLowerCase() : "png";
        return ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "ico", "avif"].includes(fmt) ? fmt : "png";
    }

    function cachedThumbUrl(item: var): string {
        if (!item || !item.isImage)
            return "";
        return root.thumbPaths[String(item.id)] ?? "";
    }

    function queueThumbnails(items: var): void {
        if (!Array.isArray(items) || items.length === 0)
            return;
        const pending = Object.assign({}, root.thumbPending);
        const queued = root.thumbQueue.slice();
        let added = false;

        for (const item of items) {
            if (!item || !item.isImage)
                continue;
            const key = String(item.id);
            if (root.thumbPaths[key] || pending[key])
                continue;
            pending[key] = true;
            queued.push({
                id: Number(item.id),
                key: key,
                ext: root.thumbExtFor(item)
            });
            added = true;
        }

        if (!added)
            return;
        root.thumbPending = pending;
        root.thumbQueue = queued;
        root.pumpThumbQueue();
    }

    function pumpThumbQueue(): void {
        if (root.thumbDecoder.running || root.thumbQueue.length === 0)
            return;
        const job = root.thumbQueue[0];
        root.thumbQueue = root.thumbQueue.slice(1);
        const outPath = `${root.thumbDir}/${job.id}.${job.ext}`;
        root.thumbDecoder.currentKey = job.key;
        root.thumbDecoder.currentPath = outPath;
        root.thumbDecoder.command = ["sh", "-c", "mkdir -p \"$1\" && cliphist decode \"$2\" > \"$3.tmp\" && mv -f \"$3.tmp\" \"$3\"", "sh", root.thumbDir, String(job.id), outPath];
        root.thumbDecoder.running = true;
    }

    function purgeThumb(key: string): void {
        const url = root.thumbPaths[key];
        if (url) {
            const paths = Object.assign({}, root.thumbPaths);
            delete paths[key];
            root.thumbPaths = paths;
            Quickshell.execDetached(["rm", "-f", url.replace(/^file:\/\//, "")]);
        }
        root.thumbOrder = root.thumbOrder.filter(k => k !== key);
    }

    function copyCommand(item: var): string {
        // UTF-16 clips (see ClipboardStore.parse) are converted, or they paste as garbage
        return `cliphist decode ${Number(item.id)}` + (item.utf16 ? " | iconv -f UTF-16LE -t UTF-8" : "") + " | wl-copy";
    }

    function copyText(text: string, label: string): void {
        if (!text)
            return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", text]);
        Toaster.toast("Copied to clipboard", label || text, "content_copy");
    }

    function paste(item: var): void {
        if (!item)
            return;
        const pasteSnippet = ["sleep 0.16", "is_term=0", "if command -v hyprctl >/dev/null 2>&1 && [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then", "  cls=$(hyprctl activewindow -j 2>/dev/null | sed -n 's/.*\"class\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p' | head -n 1 | tr '[:upper:]' '[:lower:]')", "  case \"$cls\" in *kitty*|*foot*|*alacritty*|*wezterm*|*ghostty*|*konsole*|*terminator*|*tilix*|*urxvt*|*xterm*|*rio*|*warp*) is_term=1 ;; esac", "fi", "if command -v wtype >/dev/null 2>&1; then", "  if [ \"$is_term\" -eq 1 ]; then wtype -M ctrl -M shift -k v -m shift -m ctrl; else wtype -M ctrl -k v -m ctrl; fi", "elif command -v hyprctl >/dev/null 2>&1 && [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then", "  if [ \"$is_term\" -eq 1 ]; then hyprctl dispatch sendshortcut 'CTRL SHIFT, v, activewindow'; else hyprctl dispatch sendshortcut 'CTRL, v, activewindow'; fi", "fi"].join("\n");
        Quickshell.execDetached(["sh", "-c", `${root.copyCommand(item)} && (\n${pasteSnippet}\n)`]);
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
        Quickshell.execDetached(["rm", "-rf", root.thumbDir]);
    }

    onUseKeybindChanged: {
        root.keybindChecked = false;
        if (!root.useKeybind)
            root.editKeybinds("remove", ["kbClipboard", "kbClipboardDel"], "Clipboard keys restored");
    }

    onUseEmojiKeybindChanged: {
        root.emojiKeybindChecked = false;
        if (!root.useEmojiKeybind)
            root.editKeybinds("remove", ["kbEmoji"], "Emoji key restored");
    }

    onLauncherActionChanged: Hooks.setValue("launcher.action.clipboard", root.owner, root.launcherAction)

    Component.onCompleted: {
        Hooks.setValue("clipboard.store", root.owner, root);
        Hooks.setValue("launcher.action.clipboard", root.owner, root.launcherAction);
        Quickshell.execDetached(["mkdir", "-p", root.stateDir]);
    }
}
