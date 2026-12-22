import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.services
import qs.utils

// Wallhaven search and download. Owned by the page so its lifetime matches the page; results and
// filters come from the plugin's `settings.wallhaven` group. An Item so it can host its Processes.
// Search, browse, sorting, top ranges, ratios and save/apply downloads follow vacuited's overhauled
// searcher (https://github.com/vacuited/shell, GPL-3.0).
Item {
    id: root

    required property SettingsObject settings

    readonly property string apiBase: "https://wallhaven.cc/api/v1"

    readonly property bool hasApiKey: String(settings.wallhaven.apiKey ?? "").trim() !== ""
    readonly property bool wantsApiKey: (settings.wallhaven.sketchy || settings.wallhaven.nsfw) && !root.hasApiKey

    readonly property string categories: (settings.wallhaven.general ? "1" : "0") + (settings.wallhaven.anime ? "1" : "0") + (settings.wallhaven.people ? "1" : "0")
    readonly property string purity: (settings.wallhaven.sfw ? "1" : "0") + (settings.wallhaven.sketchy && root.hasApiKey ? "1" : "0") + (settings.wallhaven.nsfw && root.hasApiKey ? "1" : "0")
    readonly property string sorting: String(settings.wallhaven.sorting ?? "relevance")
    readonly property string atleast: String(settings.wallhaven.minimumResolution ?? "any")
    readonly property string topRange: String(settings.wallhaven.topRange ?? "1M")
    readonly property string order: String(settings.wallhaven.order ?? "desc")
    readonly property string ratios: String(settings.wallhaven.ratios ?? "any")

    property bool loading: false
    property string error: ""
    property var results: []
    property int page: 0
    property int lastPage: 0
    property string seed: ""
    property string query: ""
    property bool randomSort: false
    property int requestSerial: 0

    // Ids of wallhaven wallpapers already in the wallpaper folder
    property var savedIds: []

    // Download state
    property string downloadId: ""
    property string downloadError: ""
    readonly property bool downloading: root.downloadId !== ""
    property bool applyAfter: true
    property string dstPath: ""

    signal downloaded(string path, bool applied)
    signal alreadySaved(string path, bool applied)
    signal downloadFailed(string message)

    function buildUrl(path, params): string {
        const parts = [];
        for (const key in params) {
            const value = params[key];
            if (value === undefined || value === null || value === "")
                continue;
            parts.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`);
        }
        return `${root.apiBase}${path}?${parts.join("&")}`;
    }

    // The sorting a request actually uses: relevance needs a query, so browsing without one
    // shows the toplist instead.
    function effectiveSorting(q, random): string {
        if (random)
            return "random";
        if (root.sorting === "relevance" && q === "")
            return "toplist";
        return root.sorting;
    }

    // An empty query browses (toplist by default).
    function search(text, options): void {
        const q = String(text ?? "").trim();
        const opts = options ?? {};
        const append = opts.append === true && root.page > 0 && root.page < root.lastPage;
        const random = opts.random === true;
        const nextPage = append ? root.page + 1 : 1;
        const sort = root.effectiveSorting(q, random);

        const params = {
            "q": q,
            "categories": root.categories,
            "purity": root.purity,
            "sorting": sort,
            "page": nextPage > 1 ? String(nextPage) : ""
        };
        if (sort !== "random")
            params.order = root.order === "asc" ? "asc" : "desc";
        if (sort === "toplist")
            params.topRange = root.topRange;
        if (random && append && root.seed !== "")
            params.seed = root.seed;
        if (root.atleast !== "any")
            params.atleast = root.atleast;
        if (root.ratios !== "any")
            params.ratios = root.ratios;
        if (root.hasApiKey)
            params.apikey = String(root.settings.wallhaven.apiKey).trim();

        const url = root.buildUrl("/search", params);
        root.query = q;
        root.randomSort = random;
        root.loading = true;
        root.error = "";

        const serial = ++root.requestSerial;
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || serial !== root.requestSerial)
                return;

            root.loading = false;
            if (xhr.status !== 200) {
                if (xhr.status === 401)
                    root.error = "Wallhaven rejected the API key";
                else if (xhr.status === 429)
                    root.error = "Wallhaven rate limit reached, try again later";
                else if (xhr.status === 0)
                    root.error = "Could not reach Wallhaven";
                else
                    root.error = `Wallhaven returned HTTP ${xhr.status}`;
                return;
            }

            let payload;
            try {
                payload = JSON.parse(xhr.responseText);
            } catch (e) {
                root.error = "Could not parse the Wallhaven response";
                return;
            }

            const items = Array.isArray(payload.data) ? payload.data : [];
            root.results = append ? root.results.concat(items) : items;
            root.page = Number(payload.meta?.current_page ?? nextPage);
            root.lastPage = Number(payload.meta?.last_page ?? 1);
            if (!append || payload.meta?.seed)
                root.seed = String(payload.meta?.seed ?? "");
        };
        xhr.open("GET", url);
        xhr.send();
    }

    // Repeats the last request with the same query, sorting and random seed
    function searchNext(): void {
        if (root.loading || root.page === 0 || root.page >= root.lastPage)
            return;
        root.search(root.query, {
            "append": true,
            "random": root.randomSort
        });
    }

    function fileExtension(wallpaper): string {
        const match = String(wallpaper?.path ?? "").match(/\.([a-zA-Z]{3,4})(?:\?|$)/);
        let ext = match ? match[1].toLowerCase() : "jpg";
        if (ext === "jpeg")
            ext = "jpg";
        return ext;
    }

    function isSaved(wallpaper): bool {
        return root.savedIds.includes(String(wallpaper?.id ?? ""));
    }

    function refreshSaved(): void {
        savedProc.command = ["sh", "-c", 'ls -1 "$1" 2>/dev/null | sed -n "s/^wallhaven-\\([a-z0-9]*\\)\\..*/\\1/p"', "sh", LibConfig.wallpapersDir];
        savedProc.running = true;
    }

    // Saves the wallpaper to the wallpaper folder and, when `apply` is set, makes it the wallpaper.
    // A wallpaper that is already saved is not downloaded again.
    function download(wallpaper, apply): void {
        if (!wallpaper || !wallpaper.path || root.downloading)
            return;

        const id = String(wallpaper.id ?? "");
        if (id === "") {
            root.failDownload("This wallpaper has no id");
            return;
        }

        root.downloadId = id;
        root.downloadError = "";
        root.applyAfter = apply !== false;
        root.dstPath = `${LibConfig.wallpapersDir}/wallhaven-${id}.${root.fileExtension(wallpaper)}`;

        // Exit 10: already saved. curl -f fails on HTTP errors, and an empty file is not kept.
        downloadProc.command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" "$(dirname "$1")" || exit 2; [ -s "$2" ] && exit 10; curl -fLsS --connect-timeout 15 --max-time 300 -o "$1" "$3" && [ -s "$1" ] && mv -f "$1" "$2" || { rm -f "$1"; exit 1; }', "sh", `${Paths.cache}/wallhaven-${id}.part`, root.dstPath, String(wallpaper.path)];
        downloadProc.running = true;
    }

    function failDownload(message): void {
        root.downloadId = "";
        root.downloadError = message;
        root.downloadFailed(message);
    }

    Component.onCompleted: root.refreshSaved()

    visible: false
    width: 0
    height: 0

    Process {
        id: savedProc

        stdout: StdioCollector {
            onStreamFinished: root.savedIds = text.split("\n").filter(id => id !== "")
        }
    }

    Process {
        id: downloadProc

        onExited: code => {
            const path = root.dstPath;
            if (code === 2) {
                root.failDownload("Could not create the wallpaper folder");
                return;
            }
            if (code !== 0 && code !== 10) {
                root.failDownload("Download failed");
                return;
            }

            root.downloadId = "";
            if (root.applyAfter)
                Wallpapers.setWallpaper(path);
            root.refreshSaved();
            if (code === 10)
                root.alreadySaved(path, root.applyAfter);
            else
                root.downloaded(path, root.applyAfter);
        }
    }
}
