// Launcher results for the emoji list: choosing an emoji copies it and records the usage, and a button
// on its row stars it.
import QtQuick
import Quickshell
import Caelestia
import Caelestia.Plugins
import qs.services

QtObject {
    id: root

    required property SettingsObject settings

    readonly property var store: Hooks.value("emoji.store")
    readonly property string action: root.settings?.emoji?.action ?? "emoji"
    readonly property string actionDescription: "Search, copy and star emoji"
    readonly property string actionIcon: "mood"
    readonly property int limit: Math.max(1, Number(root.settings?.emoji?.limit) || 20)

    // The order of the list, kept until the launcher opens again so an emoji doesn't move away while it
    // is being starred. A plain object, because `query()` runs in a binding and must not trigger it again.
    readonly property var session: ({
            order: null
        })

    function query(text: string): var {
        const store = root.store;
        if (!store || !Array.isArray(store.sortedItems))
            return [];

        const keys = Hooks.value("clipboard.store");
        if (keys)
            Qt.callLater(keys.claimEmojiKeybind);

        if (store.loaded && store.stateLoaded)
            root.session.order = root.session.order ?? store.sortedItems;

        const needle = String(text ?? "").trim().toLowerCase();
        const matches = [];

        for (const item of root.session.order ?? store.sortedItems) {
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

    function result(item: var, favourite: bool): var {
        // The emoji is the row's icon and its search keywords sit under the name
        const parts = root.split(item);
        return {
            name: parts.name,
            description: parts.keywords,
            icon: item.char,
            activate: () => root.copy(item),
            actions: [
                {
                    icon: "star",
                    active: favourite,
                    shortcut: "Ctrl+S",
                    run: () => root.store?.toggleFavourite(item.char)
                }
            ]
        };
    }

    function copy(item: var): void {
        Quickshell.execDetached(["wl-copy", item.char]);
        root.store?.recordUsage(item.char);
        Toaster.toast("Copied to clipboard", `${item.char} ${item.name}`, "emoji_emotions");
    }
}
