pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Plugins
import qs.utils

// Fetches the public plugin index. The index lives in the shell repository (`plugins/index.json`)
// and only names repositories and subdirectories; the manifest in each plugin directory supplies
// the display metadata, so adding or changing a plugin does not require a shell release.
Singleton {
    id: root

    readonly property string indexUrl: "https://raw.githubusercontent.com/deeadly137/caelestia-plugins/main/plugins/index.json"

    property bool loading: false
    property string error
    property var plugins: []
    // Listed ids the index highlights at the top of Browse (index.json `featured`)
    property var featured: []
    // Browse settings, kept for the session so reopening Nexus does not reset them
    property string sortMode: "default"
    property string installedFilter: "all"

    // Browse categories. A manifest's `categories` (known ids only) decides; without it they come
    // from where the plugin shows up (its entry point types).
    readonly property var categories: [
        {
            id: "bar",
            label: qsTr("Bar"),
            icon: "toolbar"
        },
        {
            id: "desktop",
            label: qsTr("Desktop"),
            icon: "desktop_windows"
        },
        {
            id: "dashboard",
            label: qsTr("Dashboard"),
            icon: "dashboard"
        },
        {
            id: "launcher",
            label: qsTr("Launcher"),
            icon: "apps"
        },
        {
            id: "sidebar",
            label: qsTr("Sidebar"),
            icon: "view_sidebar"
        },
        {
            id: "utilities",
            label: qsTr("Quick settings"),
            icon: "tune"
        },
        {
            id: "appearance",
            label: qsTr("Appearance"),
            icon: "palette"
        },
        {
            id: "media",
            label: qsTr("Audio & media"),
            icon: "music_note"
        },
        {
            id: "productivity",
            label: qsTr("Productivity"),
            icon: "task_alt"
        },
        {
            id: "gaming",
            label: qsTr("Gaming"),
            icon: "sports_esports"
        },
        {
            id: "fun",
            label: qsTr("Fun"),
            icon: "mood"
        },
        {
            id: "system",
            label: qsTr("System"),
            icon: "settings"
        },
        {
            id: "other",
            label: qsTr("Other"),
            icon: "category"
        }
    ]
    readonly property var categoryForType: ({
            "bar-entry": "bar",
            "bar-popout": "bar",
            "status-icon": "bar",
            "desktop-widget": "desktop",
            "dashboard-tab": "dashboard",
            "launcher-provider": "launcher",
            "sidebar-page": "sidebar",
            "quick-toggle": "utilities",
            "utilities-card": "utilities",
            "page-extension": "appearance"
        })
    // The last complete list is kept on disk, shown at once on the next start and when offline.
    readonly property string cachePath: `${Paths.cache}/plugins/index.json`
    property bool fromCache: false
    property double fetchedAt: 0
    // Readable names for the `permissions` values plugins commonly declare. Purely informational:
    // a plugin runs with the shell's own permissions whatever it declares.
    readonly property var permissionLabels: ({
            network: qsTr("Connects to the internet"),
            processes: qsTr("Runs programs and commands"),
            files: qsTr("Reads or writes files outside its own data"),
            clipboard: qsTr("Reads or writes the clipboard"),
            hyprland: qsTr("Changes Hyprland settings or windows"),
            audio: qsTr("Controls audio devices or volume"),
            bluetooth: qsTr("Uses Bluetooth devices"),
            privileged: qsTr("Asks for administrator rights (pkexec)")
        })

    // Newest `index.json` schema this shell understands.
    readonly property int supportedSchema: 2
    property int _pending: 0
    property int _generation: 0

    // Installs run one at a time in the shell, so "Install all" queues the rest here.
    property var installQueue: []
    property int installTotal: 0
    property int installDone: 0
    property var installFailures: []
    readonly property bool batchInstalling: installTotal > 0
    // What the current (or last) batch was: updates rather than installs, and started by the
    // PluginUpdates daemon rather than by the user
    property bool batchUpdates: false
    property bool batchAutomatic: false

    readonly property FileView cacheFile: FileView {
        path: root.cachePath
        printErrors: false

        onLoaded: root.applyCache(text())
    }

    readonly property Connections installWatch: Connections {
        function onInstallFinished(pluginId: string, success: bool, message: string): void {
            if (!root.batchInstalling)
                return;
            root.installDone++;
            if (!success)
                root.installFailures = root.installFailures.concat([`${pluginId}: ${message}`]);
            root.installNext();
        }

        target: Plugins
    }

    signal batchFinished(int installed, var failures)

    // `explicit`: the manifest's `categories`; `types`: its entry point type names
    function categoriesFor(explicit, types): var {
        const known = root.categories.map(category => category.id);
        const chosen = Array.from(explicit ?? []).map(id => String(id).trim().toLowerCase()).filter(id => known.includes(id));
        if (chosen.length > 0)
            return chosen.filter((id, i) => chosen.indexOf(id) === i);

        const typeList = Array.from(types ?? []).map(type => String(type));
        const derived = [];
        for (const type of typeList) {
            const id = root.categoryForType[type];
            if (id && !derived.includes(id))
                derived.push(id);
        }
        if (derived.length === 0)
            derived.push(typeList.length > 0 ? "system" : "other");
        return derived;
    }

    function categoryInfo(id: string): var {
        return root.categories.find(category => category.id === id) ?? root.categories[root.categories.length - 1];
    }

    // The index entry offering a newer version of an installed plugin, or null. Only managed
    // (Nexus-installed) plugins are updated: a linked or hand-copied plugin belongs to its owner.
    function updateFor(plugin): var {
        if (!plugin?.id || !Plugins.isManaged(plugin.id))
            return null;
        const entry = Array.from(root.plugins).find(e => e.listedId === plugin.id && !e.metadataLoading);
        if (!entry || entry.compatibility || !entry.version)
            return null;
        return Plugins.compareVersions(entry.version, plugin.version ?? "") > 0 ? entry : null;
    }

    function updateAll(entries, automatic = false): void {
        root.installAll(Array.from(entries).map(entry => Object.assign({}, entry, {
                update: true
            })), automatic);
    }

    function installAll(entries, automatic = false): void {
        const queued = new Set(root.installQueue.map(entry => entry.id));
        const added = entries.filter(entry => !queued.has(entry.id) && Plugins.installingPlugin !== entry.id);
        if (added.length === 0)
            return;

        if (!root.batchInstalling) {
            root.installDone = 0;
            root.installFailures = [];
            root.batchUpdates = added.every(entry => entry.update === true);
            root.batchAutomatic = automatic;
        } else {
            root.batchUpdates = root.batchUpdates && added.every(entry => entry.update === true);
            root.batchAutomatic = root.batchAutomatic && automatic;
        }
        root.installQueue = root.installQueue.concat(added);
        root.installTotal += added.length;
        if (!Plugins.installing)
            root.installNext();
    }

    function installNext(): void {
        if (root.installQueue.length === 0) {
            const failures = root.installFailures;
            const installed = root.installDone - failures.length;
            root.installTotal = 0;
            root.batchFinished(installed, failures);
            return;
        }

        const [next, ...rest] = root.installQueue;
        root.installQueue = rest;
        if (next.update)
            Plugins.updatePlugin(next.repo, next.path ?? "", next.id);
        else
            Plugins.installPlugin(next.repo, next.path ?? "", next.id);
    }

    // Refetches when the list is older than `maxAgeMs` (Nexus calls this when the page opens, so
    // newly published updates show up without restarting the shell).
    function refreshIfStale(maxAgeMs: double): void {
        if (!root.loading && Date.now() - root.fetchedAt > maxAgeMs)
            root.reload();
    }

    function applyCache(text: string): void {
        // A fresh list (or one already loading metadata) always wins over the cache
        if (root.plugins.length > 0 && !root.fromCache)
            return;
        try {
            const cached = JSON.parse(text);
            if (cached?.schema !== 1 || !Array.isArray(cached.plugins))
                return;
            root.plugins = cached.plugins.map(entry => Object.assign({}, entry, {
                    metadataLoading: false
                }));
            root.featured = Array.isArray(cached.featured) ? cached.featured : [];
            root.fetchedAt = Number(cached.savedAt) || 0;
            root.fromCache = true;
        } catch (e) {
            console.warn("[PluginList] Ignoring unreadable cache:", e);
        }
    }

    function saveCache(): void {
        Quickshell.execDetached(["mkdir", "-p", `${Paths.cache}/plugins`]);
        root.cacheFile.setText(JSON.stringify({
            schema: 1,
            savedAt: root.fetchedAt,
            plugins: root.plugins,
            featured: root.featured
        }));
    }

    function reload(): void {
        _generation++;
        const generation = _generation;

        loading = true;
        error = "";
        _pending = 0;

        const xhr = new XMLHttpRequest();
        xhr.timeout = 15000;

        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (generation !== root._generation)
                return;

            if (xhr.status !== 200) {
                loading = false;
                error = xhr.statusText || qsTr("HTTP %1").arg(xhr.status);
                return;
            }

            const previous = root.plugins;

            let entries;
            let featuredIds;
            try {
                const payload = JSON.parse(xhr.responseText);
                if (!payload || !Array.isArray(payload.plugins))
                    throw new Error(qsTr("Invalid plugin index"));

                if (Number(payload.schema ?? 2) > root.supportedSchema)
                    throw new Error(qsTr("The plugin index needs a newer shell (schema %1)").arg(payload.schema));

                entries = payload.plugins.map(plugin => root.normaliseEntry(plugin)).filter(plugin => plugin !== null).map(plugin => fallbackEntry(plugin));
                // Position in the index: later entries were added later ("Newest" sort)
                entries.forEach((entry, i) => entry.order = i);
                featuredIds = Array.isArray(payload.featured) ? payload.featured.map(id => String(id).trim().toLowerCase()) : [];
            } catch (e) {
                loading = false;
                error = e.message || qsTr("Invalid plugin index");
                console.warn("[PluginList]", error);
                return;
            }

            // Cards keep the metadata they already showed while the manifests are fetched again
            for (const entry of entries) {
                const known = previous.find(p => p.listedId === entry.listedId && p.repo === entry.repo);
                if (known)
                    Object.assign(entry, known, {
                        listedId: entry.listedId,
                        repo: entry.repo,
                        path: entry.path,
                        order: entry.order,
                        metadataLoading: true
                    });
            }

            plugins = entries;
            featured = featuredIds.filter(id => entries.some(entry => entry.listedId === id));
            fromCache = false;
            fetchedAt = Date.now();
            _pending = entries.length;

            if (entries.length === 0) {
                loading = false;
                root.saveCache();
                return;
            }

            for (const entry of entries)
                fetchManifest(entry, generation);
        };

        xhr.ontimeout = function () {
            if (generation !== root._generation)
                return;
            loading = false;
            error = qsTr("Request timed out");
        };

        xhr.onerror = function () {
            if (generation !== root._generation)
                return;
            loading = false;
            error = qsTr("Network error");
        };

        xhr.open("GET", indexUrl + "?t=" + Date.now());
        xhr.send();
    }

    // Index entries are `{id, repo, path}`. Entries written in PR #1703's listing-manifest shape
    // (`author`, `name`, `repository`, ...) are accepted too, so a listing made for upstream works.
    function permissionLabel(permission: string): string {
        return root.permissionLabels[permission] ?? permission;
    }

    function normaliseEntry(plugin): var {
        if (!plugin || typeof plugin !== "object")
            return null;

        let id = typeof plugin.id === "string" ? plugin.id.trim() : "";
        if (!id && typeof plugin.author === "string" && typeof plugin.name === "string")
            id = `${plugin.author}/${plugin.name}`;
        const repo = String(plugin.repo ?? plugin.repository ?? "").trim();
        if (!id || !repo)
            return null;

        return Object.assign({}, plugin, {
            id: id,
            repo: repo
        });
    }

    function fallbackEntry(plugin): var {
        const id = String(plugin.id).trim().toLowerCase();
        const slash = id.indexOf("/");

        return {
            id: id,
            listedId: id,
            repo: String(plugin.repo).trim(),
            path: typeof plugin.path === "string" ? plugin.path : "",
            name: slash >= 0 ? id.slice(slash + 1) : id,
            author: slash >= 0 ? id.slice(0, slash) : "",
            version: "",
            description: "",
            tags: [],
            categories: [],
            icon: "extension",
            banner: "",
            logo: "",
            image: "",
            homepage: typeof plugin.homepage === "string" ? plugin.homepage : "",
            license: "",
            permissions: [],
            compatibility: "",
            metadataLoading: true,
            metadataError: ""
        };
    }

    function fetchManifest(entry, generation): void {
        const urls = manifestUrls(entry.repo, entry.path);
        if (urls.length === 0) {
            entry.metadataLoading = false;
            entry.metadataError = qsTr("Only GitHub repositories can be previewed");
            refresh();
            finishFetch();
            return;
        }

        fetchManifestCandidate(entry, generation, urls, 0);
    }

    function fetchManifestCandidate(entry, generation, urls, index): void {
        if (generation !== root._generation)
            return;

        if (index >= urls.length) {
            entry.metadataLoading = false;
            entry.metadataError = qsTr("Could not load manifest");
            refresh();
            finishFetch();
            return;
        }

        const url = urls[index];
        const xhr = new XMLHttpRequest();
        xhr.timeout = 15000;
        let settled = false;

        const finish = function (message) {
            if (settled)
                return;
            settled = true;
            if (generation !== root._generation)
                return;

            entry.metadataLoading = false;
            entry.metadataError = message || "";
            refresh();
            finishFetch();
        };

        const retry = function () {
            if (settled)
                return;
            settled = true;
            if (generation !== root._generation)
                return;
            fetchManifestCandidate(entry, generation, urls, index + 1);
        };

        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (generation !== root._generation)
                return;

            // Branches are tried in order because the index does not carry a branch name.
            if (xhr.status === 404 || xhr.status === 0) {
                retry();
                return;
            }

            if (xhr.status !== 200) {
                finish(xhr.statusText || qsTr("HTTP %1").arg(xhr.status));
                return;
            }

            try {
                applyManifest(entry, JSON.parse(xhr.responseText), url);
                finish("");
            } catch (e) {
                finish(e.message || qsTr("Invalid manifest"));
                console.warn("[PluginList]", entry.repo, e.message || e);
            }
        };

        xhr.ontimeout = function () {
            finish(qsTr("Request timed out"));
        };

        xhr.onerror = function () {
            finish(qsTr("Network error"));
        };

        xhr.open("GET", url + "?t=" + Date.now());
        xhr.send();
    }

    function applyManifest(entry, manifest, manifestUrl): void {
        if (!manifest || typeof manifest !== "object" || Array.isArray(manifest))
            throw new Error(qsTr("Invalid manifest"));

        const actualId = manifestId(manifest);
        if (actualId.length > 0) {
            if (actualId !== entry.listedId) {
                console.warn("[PluginList]", "Repository", entry.repo, "declares", actualId, "but the index lists", entry.listedId, "- treating it as a different plugin");
            }
            entry.id = actualId;
        }

        if (manifest.displayName || manifest.name)
            entry.name = String(manifest.displayName || manifest.name);
        if (manifest.author)
            entry.author = String(manifest.author);
        if (manifest.version)
            entry.version = String(manifest.version);
        if (manifest.description)
            entry.description = String(manifest.description);
        if (manifest.icon)
            entry.icon = String(manifest.icon);

        if (Array.isArray(manifest.tags)) {
            entry.tags = manifest.tags.map(tag => String(tag).trim()).filter(tag => tag.length > 0);
        }

        const types = Array.isArray(manifest.entryPoints) ? manifest.entryPoints.map(entryPoint => String(entryPoint?.type ?? "")) : [];
        entry.categories = root.categoriesFor(manifest.categories, types);

        entry.homepage = String(manifest.homepage || entry.homepage || "");
        entry.license = String(manifest.license || "");
        entry.permissions = Array.isArray(manifest.permissions) ? manifest.permissions.map(p => String(p).trim().toLowerCase()).filter(p => p.length > 0) : [];

        // The same rules discovery applies, checked before anything is downloaded. A repository
        // that declares a different id than the index entry is refused too: the index, not the
        // repository, decides what an entry installs.
        entry.compatibility = Plugins.compatibilityError(manifest);
        if (!entry.compatibility && actualId.length > 0 && actualId !== entry.listedId)
            entry.compatibility = qsTr("The repository declares %1, but the index lists %2").arg(actualId).arg(entry.listedId);

        entry.banner = resolveAsset(manifestUrl, manifest.banner || manifest.image || "");
        entry.logo = resolveAsset(manifestUrl, manifest.logo || "");
        entry.image = entry.banner;
        entry.metadataLoading = false;
        entry.metadataError = "";
    }

    function manifestId(manifest): string {
        const name = String(manifest.name || "").trim();
        const author = String(manifest.author || "unknown").trim() || "unknown";
        return name.length > 0 ? (author + "/" + name).toLowerCase() : "";
    }

    function manifestUrls(repo, path): var {
        const parts = githubParts(repo);
        if (!parts)
            return [];

        let subpath = String(path || "").trim().replace(/^\/+|\/+$/g, "");
        if (subpath.length > 0 && subpath.split("/").includes(".."))
            return [];
        if (subpath.length > 0 && subpath !== ".")
            subpath += "/";
        else
            subpath = "";

        const base = "https://raw.githubusercontent.com/" + parts.owner + "/" + parts.repo + "/";
        return [base + "main/" + subpath + "manifest.json", base + "master/" + subpath + "manifest.json", base + "HEAD/" + subpath + "manifest.json"];
    }

    function githubParts(repo): var {
        const value = String(repo || "").trim();
        let match = value.match(/^https?:\/\/github\.com\/([^/]+)\/([^/?#]+)\/?$/i);
        if (!match)
            match = value.match(/^git@github\.com:([^/]+)\/([^/?#]+)$/i);
        if (!match)
            match = value.match(/^ssh:\/\/git@github\.com\/([^/]+)\/([^/?#]+)$/i);
        if (!match)
            return null;

        return {
            owner: match[1],
            repo: match[2].replace(/\.git$/i, "")
        };
    }

    function resolveAsset(manifestUrl, value): string {
        const source = String(value || "").trim();
        if (source.length === 0)
            return "";
        if (/^[a-z][a-z0-9+.-]*:/i.test(source) || source.startsWith("//"))
            return source;

        if (source.startsWith("/")) {
            const origin = manifestUrl.match(/^https?:\/\/[^/]+/i);
            return origin ? origin[0] + source : source;
        }

        const base = manifestUrl.slice(0, manifestUrl.lastIndexOf("/") + 1);
        return base + source.replace(/^\.\//, "");
    }

    function refresh(): void {
        plugins = Array.from(plugins);
    }

    function finishFetch(): void {
        _pending = Math.max(0, _pending - 1);
        if (_pending === 0) {
            loading = false;
            root.saveCache();
        }
    }

    Component.onCompleted: reload()
}
