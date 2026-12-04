// Launcher results for the clipboard history. The same file backs two entry points: `copy` lists
// clips and copies the chosen one, `favourite` toggles the star and keeps the launcher open.
import QtQuick
import Quickshell
import Caelestia
import Caelestia.Plugins
import qs.services

QtObject {
    id: root

    required property SettingsObject settings

    // Injected from the manifest: "copy" (default) or "favourite".
    property string mode: "copy"

    readonly property var store: Hooks.value("clipboard.store")
    readonly property string action: root.mode === "favourite" ? (root.settings?.clipboard?.favouriteAction ?? "clipfav") : (root.settings?.clipboard?.action ?? "clipboard")
    readonly property string actionDescription: root.mode === "favourite" ? "Star or unstar clipboard entries" : "Search the clipboard history"
    readonly property string actionIcon: root.mode === "favourite" ? "star" : "content_paste"
    readonly property int limit: Math.max(1, Number(root.settings?.clipboard?.historySize) || 20)

    function query(text: string): var {
        const store = root.store;
        if (!store)
            return [];

        store.refresh(false);

        const needle = String(text ?? "").trim().toLowerCase();
        const favourites = new Set(Array.isArray(store.favouriteClips) ? store.favouriteClips.map(String) : []);
        const items = Array.isArray(store.items) ? store.items : [];
        const favs = [];
        const rest = [];

        for (const item of items) {
            if (item.isImage && !(root.settings?.clipboard?.showImages ?? true))
                continue;
            if (needle.length > 0 && item.preview.toLowerCase().indexOf(needle) < 0)
                continue;

            if (favourites.has(String(item.id)))
                favs.push(item);
            else
                rest.push(item);
        }

        return favs.concat(rest).slice(0, root.limit).map(item => root.result(item, favourites.has(String(item.id))));
    }

    function result(item: var, favourite: bool): var {
        const label = root.label(item);

        if (root.mode === "favourite") {
            return {
                name: (favourite ? "★ " : "☆ ") + label,
                description: favourite ? "Remove from favourites" : "Add to favourites",
                icon: favourite ? "star" : "star_border",
                keepOpen: true,
                activate: () => root.store?.toggleFavourite(item.id)
            };
        }

        const kind = root.kind(item);
        return {
            name: label,
            description: kind.description,
            icon: kind.icon,
            activate: () => root.copy(item)
        };
    }

    function label(item: var): string {
        if (item.isImage) {
            const dims = String(item.preview).match(/(\d+)x(\d+)/);
            return dims ? `Image ${dims[1]}×${dims[2]}` : "Image";
        }

        const text = String(item.preview).replace(/\s+/g, " ").trim();
        return text.length > 80 ? text.slice(0, 79) + "…" : text;
    }

    // What a clip is, for the row's subtitle and icon: "PNG image · 2 MiB", "Link · example.com",
    // "Text · 12 words", …
    function kind(item: var): var {
        const text = String(item.preview).trim();

        if (item.isImage) {
            // cliphist's placeholder: `[[ binary data 2 MiB png 1600x1200 ]]`
            const meta = text.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "");
            const m = meta.match(/^(.+?)\s+([a-z0-9+.-]+)\s+\d+x\d+$/i);
            return {
                icon: "image",
                description: m ? `${m[2].toUpperCase()} image · ${m[1]}` : "Image"
            };
        }

        const link = text.match(/^(?:blob:)?([a-z][a-z0-9+.-]*):\/\/([^\/\s?#]+)\S*$/i);
        if (link)
            return {
                icon: "link",
                description: `Link · ${link[2].replace(/^www\./, "")}`
            };
        if (/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(text))
            return {
                icon: "mail",
                description: "Email address"
            };
        if (/^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(text))
            return {
                icon: "palette",
                description: "Colour"
            };
        if (/^(~|\.{0,2})\/\S+$/.test(text))
            return {
                icon: "folder",
                description: "Path"
            };

        // cliphist cuts previews at 100 characters
        const words = text.split(/\s+/).filter(word => word.length > 0).length;
        return {
            icon: "notes",
            description: text.length >= 100 ? "Long text" : words === 1 ? "Text · 1 word" : `Text · ${words} words`
        };
    }

    function copy(item: var): void {
        // UTF-16 clips (see ClipboardStore.parse) are converted, or they paste as garbage
        const decode = `cliphist decode ${Number(item.id)}` + (item.utf16 ? " | iconv -f UTF-16LE -t UTF-8" : "");
        Quickshell.execDetached(["sh", "-c", `${decode} | wl-copy`]);
        Toaster.toast("Copied to clipboard", root.label(item), "content_paste");
    }

    // The launcher loads providers again every time it opens, so refresh once per open. The store
    // keeps the listing between opens; `force` makes it current after a copy elsewhere.
    Component.onCompleted: if (root.store)
        root.store.refresh(true)

    onStoreChanged: if (root.store)
        root.store.refresh(true)
}
