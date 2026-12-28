pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Plugins
import qs.utils

// A slot is a named list in the shell where built-in and plugin items live together, in the order the
// user picks. The only one so far is "dashboard.tabs". After Yamil Jaskolowski's slots
// (https://gitlab.com/caelestia-debian-build/shell, GPL-3.0), with the same manifest properties and the
// same slots.json, so plugins and choices work in both.
//
// Plugin items are `custom` entry points with `"slot": "<name>"` in their properties, and entry points
// of the slot's own type (`dashboard-tab`). The user's order, and on/off for plugin items, are in
// slots.json; built-in items keep their switches in shell.json.
Singleton {
    id: root

    // slot -> [{ id, enabled }], as saved
    property var saved: ({})

    readonly property var ownTypes: ({
            "dashboard.tabs": EntryPointType.DashboardTab
        })

    // Whether a `custom` entry point belongs to a slot, instead of being a service. "shell" is Yamil's
    // name for the latter.
    function isSlotted(entry: var): bool {
        return (entry.properties?.slot ?? "shell") !== "shell";
    }

    // The plugin items of a slot, before the user's order: by `properties.order`, then name
    function pluginItems(slot: string): var {
        CUtils.dependency(Plugins.entryPointsRevision);
        const custom = Array.from(Plugins.entryPoints(EntryPointType.Custom)).filter(e => e.properties?.slot === slot);
        const own = root.ownTypes[slot] !== undefined ? Array.from(Plugins.entryPoints(root.ownTypes[slot])) : [];

        const counts = {};
        return own.concat(custom).map(entry => {
            const props = entry.properties ?? {};
            const plugin = entry.plugin?.id ?? "unknown";
            const n = counts[plugin] ?? 0;
            counts[plugin] = n + 1;
            return {
                id: `${plugin}/${props.id ?? props.name ?? n}`,
                builtin: false,
                enabled: true,
                entry: entry,
                order: props.order ?? 100,
                title: props.label ?? props.title ?? entry.plugin?.displayName ?? entry.plugin?.name ?? "",
                icon: props.icon ?? "extension"
            };
        }).sort((a, b) => a.order - b.order || a.id.localeCompare(b.id));
    }

    // All items of a slot in the user's order, each with `enabled`. Items that were never ordered (a new
    // plugin) go last. `builtins` is `[{ id, enabled, title, icon, ... }]`, passed through as it is.
    // Without plugin items the slot is stock again, whatever was saved.
    function items(slot: string, builtins: var): var {
        const plugins = root.pluginItems(slot);
        const order = plugins.length > 0 ? root.saved[slot] ?? [] : [];
        const all = builtins.map(item => Object.assign({
                builtin: true
            }, item)).concat(plugins);
        return all.map((item, natural) => {
            const index = order.findIndex(o => o.id === item.id);
            const enabled = item.builtin ? item.enabled : order[index]?.enabled !== false;
            return {
                item: Object.assign(item, {
                    enabled: enabled
                }),
                rank: index >= 0 ? index : order.length + natural
            };
        }).sort((a, b) => a.rank - b.rank).map(ranked => ranked.item);
    }

    // `list` is what items() returned
    function move(slot: string, list: var, from: int, to: int): void {
        const next = [...list];
        next.splice(to, 0, ...next.splice(from, 1));
        root.save(slot, next);
    }

    function setEnabled(slot: string, list: var, index: int, enabled: bool): void {
        root.save(slot, list.map((item, i) => i === index ? Object.assign({}, item, {
                enabled: enabled
            }) : item));
    }

    function save(slot: string, list: var): void {
        const next = list.map(item => ({
                    id: item.id,
                    enabled: item.builtin || item.enabled
                }));
        // Items that are gone for now (a disabled plugin) stay behind the item they were behind
        const old = root.saved[slot] ?? [];
        old.forEach((item, i) => {
            if (next.some(o => o.id === item.id))
                return;
            const before = i > 0 ? next.findIndex(o => o.id === old[i - 1].id) : -1;
            next.splice(before + 1, 0, item);
        });

        root.saved = Object.assign({}, root.saved, {
            [slot]: next
        });
        file.setText(JSON.stringify(root.saved, null, 4) + "\n");
    }

    FileView {
        id: file

        path: `${Paths.config}/slots.json`
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            // Empty while an editor is writing it; the next change has the content
            if (!text().trim())
                return;
            try {
                const data = JSON.parse(text());
                const valid = {};
                for (const slot in data)
                    if (Array.isArray(data[slot]))
                        valid[slot] = data[slot].filter(item => typeof item?.id === "string");
                root.saved = valid;
            } catch (e) {
                console.warn("slots.json is not valid JSON, keeping the last order:", e.message);
            }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.saved = {};
        }
    }
}
