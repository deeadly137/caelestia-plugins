pragma ComponentBehavior: Bound

import QtQuick
import Caelestia
import Caelestia.Config
import Caelestia.Plugins

// Hosts `launcher-provider` entry points. A provider is a plain object with a
// `function query(text: string): var` that returns an array of result objects. Results are shown
// after the stock app results, unless the provider declared a `trigger` prefix that matched, in
// which case they are shown first so Enter runs the provider. A matched trigger passes the rest of
// the query, which may be empty so `clip ` can show a full history.
//
// A provider can instead declare an `action` (`clipboard`): its trigger is then the launcher's
// action prefix plus the name (`>clipboard `), it is listed with the stock commands when only the
// prefix is typed, and choosing it there autocompletes the trigger.
//
// A provider with a trigger can also have a `preview` component, shown to the right of its results.
// The component's `result` property is set to the selected result.
//
// The host lives with the launcher, so providers are only loaded while the launcher is open.
Item {
    id: root

    // Bumped when a provider finishes loading, so bindings that call `query()` re-evaluate.
    property int revision: 0

    // True once every launcher-provider EntryPointLoader has settled (Ready or Error), so initial
    // shortcut opens (e.g. `>clipboard `) can resolve provider previews before the drawer slides in.
    readonly property bool ready: {
        void root.revision;
        if (providerRepeater.count < root.providers.length)
            return false;
        for (let i = 0; i < providerRepeater.count; i++) {
            const loader = providerRepeater.itemAt(i);
            if (!loader || loader.status === EntryPointLoader.Null || loader.status === EntryPointLoader.Loading)
                return false;
        }
        return true;
    }

    readonly property var providers: {
        CUtils.dependency(Plugins.entryPointsRevision);
        return Array.from(Plugins.entryPoints(EntryPointType.LauncherProvider))
            .slice()
            .sort((a, b) => {
                const byOrder = (a.properties.order ?? 100) - (b.properties.order ?? 100);
                return byOrder !== 0 ? byOrder : (a.properties.name ?? "").localeCompare(b.properties.name ?? "");
            });
    }

    function actionOf(loader: var): string {
        const provider = loader?.item;
        return String(provider?.action ?? loader?.entryPoint?.properties?.action ?? "").trim();
    }

    function triggerOf(loader: var): string {
        const action = root.actionOf(loader);
        if (action.length > 0)
            return `${GlobalConfig.launcher.actionPrefix}${action} `;
        // A provider may compute its trigger, but usually it is static and lives in the manifest
        // properties.
        return String(loader?.item?.trigger ?? loader?.entryPoint?.properties?.trigger ?? "");
    }

    // Whether `text` belongs to a provider action, so the launcher shows provider results instead
    // of the stock command list.
    function matchesAction(text: string): bool {
        void root.revision;
        const lower = text.toLowerCase();
        for (let i = 0; i < providerRepeater.count; i++) {
            const loader = providerRepeater.itemAt(i);
            if (root.actionOf(loader).length > 0 && lower.startsWith(root.triggerOf(loader).toLowerCase()))
                return true;
        }
        return false;
    }

    // The `preview` component of the provider `text` belongs to, if it has one.
    function previewFor(text: string): Component {
        void root.revision;
        const lower = text.toLowerCase();
        for (let i = 0; i < providerRepeater.count; i++) {
            const loader = providerRepeater.itemAt(i);
            const trigger = root.triggerOf(loader).toLowerCase();
            if (trigger.length > 0 && lower.startsWith(trigger))
                return loader.item?.preview ?? null;
        }
        return null;
    }

    // Command-list rows for provider actions whose name contains what was typed after the prefix.
    function actionResults(text: string): var {
        void root.revision;
        const prefix = GlobalConfig.launcher.actionPrefix;
        const typed = text.slice(prefix.length).trim().toLowerCase();
        const results = [];
        for (let i = 0; i < providerRepeater.count; i++) {
            const loader = providerRepeater.itemAt(i);
            const action = root.actionOf(loader);
            if (action.length === 0 || !action.toLowerCase().includes(typed))
                continue;

            const provider = loader.item;
            const properties = loader.entryPoint?.properties ?? {};
            results.push({
                name: action,
                desc: String(provider?.actionDescription ?? properties.description ?? loader.entryPoint?.plugin?.description ?? ""),
                icon: String(provider?.actionIcon ?? properties.icon ?? loader.entryPoint?.plugin?.icon ?? "extension"),
                onClicked: list => list.search.text = `${prefix}${action} `
            });
        }
        return results;
    }

    function query(text: string): var {
        // Track the registry so adding/removing a provider re-evaluates the caller's binding.
        CUtils.dependency(Plugins.entryPointsRevision);

        const results = [];
        for (let i = 0; i < providerRepeater.count; i++) {
            const loader = providerRepeater.itemAt(i);
            const provider = loader?.item;
            if (!provider || typeof provider.query !== "function")
                continue;

            const configured = loader?.entryPoint?.properties ?? {};
            const trigger = root.triggerOf(loader);
            let queryText = text;
            if (trigger.length > 0) {
                if (!text.toLowerCase().startsWith(trigger.toLowerCase()))
                    continue;
                queryText = text.slice(trigger.length).trim();
            }

            let items;
            try {
                items = provider.query(queryText);
            } catch (e) {
                console.warn(logCat, "Provider for", loader?.entryPoint?.plugin?.name, "threw:", e);
                continue;
            }

            if (!Array.isArray(items))
                continue;

            const limit = Math.max(0, Number(provider.limit ?? configured.limit ?? 5));
            for (const item of items.slice(0, limit)) {
                if (!item || typeof item !== "object" || !item.name)
                    continue;
                results.push(Object.assign({}, item, {
                    pluginLauncher: true,
                    pluginTrigger: trigger.length > 0
                }));
            }
        }
        return results;
    }

    objectName: "launcherProviders"
    visible: false
    width: 0
    height: 0

    Repeater {
        id: providerRepeater

        model: root.providers

        delegate: EntryPointLoader {
            required property var modelData

            entryPoint: modelData

            onItemChanged: root.revision++
            onLoaded: root.revision++
            onStatusChanged: root.revision++
        }
    }

    LoggingCategory {
        id: logCat

        name: "caelestia.launcher.providers"
        defaultLogLevel: LoggingCategory.Info
    }
}
