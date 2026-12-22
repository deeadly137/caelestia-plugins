// Port of midnight-shell's Discord rich presence (ARPC) service. midnight used a C++ `DiscordIpc`
// singleton; here the protocol is spoken from QML over `Quickshell.Io.Socket` (see the IPC
// client in this plugin), so the plugin is QML only.
//
// Presence priority, as in midnight: a manual override, then a running Steam game (name and
// review score from the Steam store, icon from SteamGridDB when a key is stored), then the first
// window matching the target list, then shell/system info. Updates are debounced and never sent
// more than once every four seconds, below Discord's SET_ACTIVITY rate limit.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Caelestia
import Caelestia.Plugins
import Caelestia.Scheme
import qs.services
import qs.utils
import deeadly137.discordrpc

QtObject {
    id: root

    required property SettingsObject settings

    readonly property real startTime: Math.floor(Date.now() / 1000)
    property string steamGridDbKey: ""
    property string currentSteamAppId: ""
    property var currentSteamData: null
    property bool fetchingSteam: false
    property string lastSent: ""
    property double lastSentAt: 0

    readonly property DiscordIpc ipc: DiscordIpc {
        active: true
        clientId: String(root.settings?.clientId ?? "").trim()

        onReadyChanged: {
            if (root.ipc.ready) {
                root.lastSent = "";
                root.schedule();
            }
        }
    }

    readonly property Timer updateTimer: Timer {
        interval: 1000
        onTriggered: root.flush()
    }

    readonly property Process tokenProc: Process {
        command: ["secret-tool", "lookup", "service", "caelestia-shell", "account", "steamgriddb"]
        stdout: StdioCollector {
            onStreamFinished: root.steamGridDbKey = text.trim()
        }
    }

    readonly property Connections toplevels: Connections {
        function onValuesChanged(): void {
            root.schedule();
        }

        target: Hyprland.toplevels
    }

    readonly property Connections settingsChanges: Connections {
        function onChanged(): void {
            root.schedule();
        }

        target: root.settings
        ignoreUnknownSignals: true
    }

    readonly property Connections scheme: Connections {
        // Covers light/dark too: Colours.mode changes with schemeChanged
        function onSchemeChanged(): void {
            root.schedule();
        }

        target: Colours
    }

    function setting(key: string, fallback: var): var {
        const value = root.settings?.[key];
        return value === undefined || value === null ? fallback : value;
    }

    function list(key: string): var {
        return String(root.setting(key, "")).split(",").map(s => s.trim()).filter(s => s.length > 0);
    }

    function schedule(): void {
        if (!root.updateTimer.running)
            root.updateTimer.restart();
    }

    function flush(): void {
        const activity = root.computeActivity();
        if (activity === undefined)
            return; // waiting for a Steam lookup

        const json = JSON.stringify(activity);
        if (json === root.lastSent || !root.ipc.ready)
            return;

        const wait = 4000 - (Date.now() - root.lastSentAt);
        if (wait > 0) {
            root.updateTimer.interval = wait;
            root.updateTimer.restart();
            root.updateTimer.interval = 1000;
            return;
        }

        root.lastSent = json;
        root.lastSentAt = Date.now();
        root.ipc.setActivity(activity);
    }

    function build(data: var): var {
        const activity = {};
        for (const key of ["name", "details", "state"])
            if (data[key])
                activity[key] = Array.from(String(data[key])).slice(0, 128).join(""); // Discord caps at 128

        const assets = {};
        if (data.largeImage)
            assets.large_image = data.largeImage;
        if (data.largeText)
            assets.large_text = data.largeText;
        if (data.smallImage)
            assets.small_image = data.smallImage;
        if (Object.keys(assets).length > 0)
            activity.assets = assets;

        if (data.buttons?.length > 0)
            activity.buttons = data.buttons;

        activity.timestamps = {
            start: root.startTime
        };
        return activity;
    }

    // Returns the activity object, null to clear the presence, or undefined while a Steam lookup
    // is still running.
    function computeActivity(): var {
        if (root.setting("manualOverride", false)) {
            const details = root.setting("details", "");
            const state = root.setting("state", "");
            if (details || state)
                return root.build({
                    details: details,
                    state: state,
                    largeImage: root.setting("largeImage", ""),
                    smallImage: root.setting("smallImage", "")
                });
        }

        const steamAuto = root.setting("steamAutoDetect", true);
        const blacklist = root.list("steamBlacklist");
        const targets = root.list("targetWindows");
        let steam = null;
        let target = null;

        for (const toplevel of Hyprland.toplevels.values) {
            const cls = toplevel.lastIpcObject?.class ?? "";
            const title = toplevel.title ?? "";

            if (steamAuto && cls.startsWith("steam_app_")) {
                const appId = cls.slice(10);
                if (!Strings.testRegexList(blacklist, appId) && !Strings.testRegexList(blacklist, cls)) {
                    steam = appId;
                    break;
                }
            }

            if (!target && targets.length > 0 && Strings.testRegexList(targets, cls))
                target = {
                    cls: cls,
                    title: title
                };
        }

        if (steam) {
            if (steam !== root.currentSteamAppId || !root.currentSteamData) {
                if (!root.fetchingSteam || steam !== root.currentSteamAppId)
                    root.fetchSteam(steam);
                return undefined;
            }
            return root.build({
                details: root.currentSteamData.name,
                state: root.currentSteamData.state || "Playing via Steam",
                largeImage: root.currentSteamData.icon || "steam"
            });
        }
        root.currentSteamAppId = "";

        if (target)
            return root.build({
                details: target.title,
                state: `Using ${target.cls}`,
                largeImage: target.cls
            });

        if (root.setting("shellInfo", true)) {
            const os = SysInfo.osPrettyName || SysInfo.osName || "Linux";
            const scheme = Colours.scheme || ((Colours.mode === ColoursImpl.Light) ? "Light mode" : "Dark mode");
            return root.build({
                name: `Caelestia Shell${CUtils.version ? ` (v${CUtils.version})` : ""}`,
                details: SysInfo.kernel ? `${os} • ${SysInfo.kernel}` : os,
                state: `Scheme: ${scheme}`,
                largeImage: root.setting("shellImage", ""),
                buttons: [
                    {
                        label: "Website",
                        url: "https://caelestiashell.com"
                    },
                    {
                        label: "GitHub",
                        url: "https://github.com/caelestia-dots/shell"
                    }
                ]
            });
        }

        return null;
    }

    function get(url: string, headers: var, done: var): void {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            let data = null;
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    data = JSON.parse(xhr.responseText);
                } catch (e) {
                    data = null;
                }
            }
            done(data);
        };
        xhr.open("GET", url);
        for (const key in headers ?? {})
            xhr.setRequestHeader(key, headers[key]);
        xhr.send();
    }

    function finishSteam(appId: string, data: var): void {
        if (appId !== root.currentSteamAppId)
            return; // a different game took over while this lookup ran
        root.currentSteamData = data;
        root.fetchingSteam = false;
        root.schedule();
    }

    function fetchSteam(appId: string): void {
        root.currentSteamAppId = appId;
        root.currentSteamData = null;
        root.fetchingSteam = true;

        root.get(`https://store.steampowered.com/api/appdetails?appids=${appId}`, null, details => {
            const ok = details?.[appId]?.success === true;
            const name = ok ? details[appId].data.name : `Steam game (${appId})`;

            root.get(`https://store.steampowered.com/appreviews/${appId}?json=1&language=all`, null, reviews => {
                const summary = reviews?.query_summary;
                let state = "Playing via Steam";
                if (summary?.total_reviews > 0)
                    state = `${summary.review_score_desc || "Mixed"} - ${Math.round(summary.total_positive / summary.total_reviews * 100)}%`;

                if (!root.steamGridDbKey || !ok) {
                    root.finishSteam(appId, {
                        name: name,
                        state: state,
                        icon: ""
                    });
                    return;
                }

                const auth = {
                    Authorization: `Bearer ${root.steamGridDbKey}`
                };
                root.get(`https://www.steamgriddb.com/api/v2/games/steam/${appId}`, auth, game => {
                    const id = game?.success ? game.data?.id : null;
                    if (!id) {
                        root.finishSteam(appId, {
                            name: name,
                            state: state,
                            icon: ""
                        });
                        return;
                    }
                    root.get(`https://www.steamgriddb.com/api/v2/icons/game/${id}`, auth, icons => {
                        const list = icons?.success ? (icons.data ?? []) : [];
                        const icon = list.find(i => i.mime !== "image/x-icon" && i.mime !== "image/vnd.microsoft.icon") ?? list[0];
                        root.finishSteam(appId, {
                            name: name,
                            state: state,
                            icon: icon?.url ?? ""
                        });
                    });
                });
            });
        });
    }

    Component.onCompleted: {
        root.tokenProc.running = true;
        root.schedule();
    }
}
