// Launcher results for the emoji list. The same file backs two entry points: `copy` inserts the
// emoji and records the usage, `favourite` toggles the star and keeps the launcher open.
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

    readonly property var store: Hooks.value("emoji.store")
    readonly property string action: root.mode === "favourite" ? (root.settings?.emoji?.favouriteAction ?? "emojifav") : (root.settings?.emoji?.action ?? "emoji")
    readonly property string actionDescription: root.mode === "favourite" ? "Star or unstar emoji" : "Search and copy emoji"
    readonly property string actionIcon: root.mode === "favourite" ? "star" : "mood"
    readonly property int limit: Math.max(1, Number(root.settings?.emoji?.limit) || 20)

    function query(text: string): var {
        const store = root.store;
        if (!store || !Array.isArray(store.sortedItems))
            return [];

        const needle = String(text ?? "").trim().toLowerCase();
        const matches = [];

        for (const item of store.sortedItems) {
            if (needle.length > 0 && item.name.toLowerCase().indexOf(needle) < 0 && item.char.toLowerCase().indexOf(needle) < 0)
                continue;
            matches.push(item);
            if (matches.length >= root.limit)
                break;
        }

        const favourites = new Set(Array.isArray(store.favourites) ? store.favourites.map(String) : []);
        return matches.map(item => root.result(item, favourites.has(item.char)));
    }

    // Each line of the data is the name followed by search keywords in alphabetical order,
    // sometimes after an emoticon: ";) winking face face flirt heartbreaker …". The keywords are the
    // longest strictly ascending run at the end; the name is what comes before it.
    function split(item: var): var {
        // An emoticon has punctuation and at most one letter in a row (";)", ";P", "<3")
        const emoticon = word => /[^A-Za-z0-9\u00C0-\uFFFF'’-]/.test(word) && !/[A-Za-z\u00C0-\uFFFF]{2}/.test(word);
        const words = String(item.name).split(" ").filter(word => word.length > 0);
        while (words.length > 1 && emoticon(words[0]))
            words.shift();

        // Symbols without keywords ("rightwards paired arrows") have no run of two or more
        let start = words.length - 1;
        while (start > 1 && words[start - 1].toLowerCase() < words[start].toLowerCase())
            start--;
        const hasKeywords = words.length - start >= 2;
        const name = (hasKeywords ? words.slice(0, start) : words).join(" ");
        const keywords = hasKeywords ? words.slice(start) : [];
        return {
            // Nerd Font glyph names ("nf-fa-…") stay as they are
            name: name.startsWith("nf-") ? name : name.charAt(0).toUpperCase() + name.slice(1),
            keywords: keywords.join(" · ")
        };
    }

    function title(item: var): string {
        return root.split(item).name;
    }

    function result(item: var, favourite: bool): var {
        const label = `${item.char}  ${root.title(item)}`;

        if (root.mode === "favourite") {
            return {
                name: (favourite ? "★ " : "☆ ") + label,
                description: favourite ? "Remove from favourites" : "Add to favourites",
                icon: favourite ? "star" : "star_border",
                keepOpen: true,
                activate: () => root.store?.toggleFavourite(item.char)
            };
        }

        // The emoji is the row's icon and its search keywords sit under the name
        const parts = root.split(item);
        return {
            name: parts.name,
            description: parts.keywords,
            icon: item.char,
            activate: () => root.copy(item)
        };
    }

    function copy(item: var): void {
        Quickshell.execDetached(["wl-copy", item.char]);
        root.store?.recordUsage(item.char);
        Toaster.toast("Copied to clipboard", `${item.char} ${item.name}`, "emoji_emotions");
    }
}
