pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import Caelestia.Plugins
import qs.services
import qs.utils
import qs.modules.nexus
import deeadly137.welcome

// First-run welcome and "update dropped" notices.
//
// State lives in ~/.local/state/caelestia/plugins-welcome.json: whether the welcome was shown, the
// last shell version seen, the remote head the update avatar was dismissed for, and the last set
// of plugin updates announced.
//
// Shell updates are detected by comparing the installed package's commit with `main` on GitHub;
// the avatar peeks in from the screen edge opposite the bar, and clicking it opens the update
// popup (custom message from the repo's `news.json`, the latest commits under "What's new", and an Update button
// that opens a terminal with `caelestia update`).
Scope {
    id: root

    required property SettingsObject settings

    readonly property string statePath: `${Paths.state}/plugins-welcome.json`
    readonly property string repoUrl: "https://github.com/deeadly137/caelestia-plugins"
    property var state: ({})
    property bool stateLoaded: false
    property bool versionChecked: false
    property bool pluginsChecked: false

    property string installedRev: ""
    property string installedSha: ""
    property var shellInfo: null
    property var pluginInfo: null
    // The branch the user's dots are on and the one to move to, while they are offered to switch
    property string dotsBranch: ""
    property string dotsTarget: ""

    function saveState(patch: var): void {
        root.state = Object.assign({}, root.state, patch);
        stateFile.setText(JSON.stringify(root.state, null, 2));
    }

    function showWelcome(): void {
        card.screen = Quickshell.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Quickshell.screens[0];
        card.start();
    }

    function openPlugins(): void {
        WindowFactory.create(null, {}, "plugins");
    }

    // "2.5.0.r240.g0b1ab74f-1" → { rev: "240", sha: "0b1ab74f" }
    function parseVersion(version: string): var {
        return {
            rev: (version.match(/\.r(\d+)\./) ?? [])[1] ?? "",
            sha: (version.match(/\.g([0-9a-f]{7,})/) ?? [])[1] ?? ""
        };
    }

    function showPeek(): void {
        if (!root.shellInfo && !root.pluginInfo && !root.dotsBranch)
            return;
        peek.screen = Quickshell.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Quickshell.screens[0];
        // The session-menu side: opposite the bar (left bar → peek from the right)
        peek.rightEdge = Hooks.barPosition(Config) !== "right";
        // Each notice alone gets its own title; with a shell update they share its popup
        const alone = root.pluginInfo ? {
            title: qsTr("Plugin updates ready"),
            message: root.pluginInfo.names
        } : {
            title: qsTr("Your dots need a switch"),
            message: qsTr("Your Caelestia dots follow the %1 branch, which no longer gets updates. Switch them to %2 to keep updating.").arg(root.dotsBranch).arg(root.dotsTarget)
        };
        peek.info = Object.assign({}, root.shellInfo ?? alone, {
            pluginCount: root.pluginInfo?.count ?? 0,
            dotsBranch: root.dotsBranch,
            dotsTarget: root.dotsTarget
        });
        peek.dragY = Number(root.state.peekY ?? 0) || 0;
        peek.start();
    }

    function runUpdate(): void {
        peek.closePopup();
        Quickshell.execDetached([...GlobalConfig.general.apps.terminal, "fish", "-C", "caelestia update"]);
    }

    // Moves the dots to another branch and updates them. The CLI lists the changes and asks before doing
    // anything.
    function switchDots(): void {
        const script = `
            caelestia update --branch "$1"
            printf '\\nPress Enter to close '
            read -r _`;

        Quickshell.execDetached([...GlobalConfig.general.apps.terminal, "sh", "-c", script, "sh", root.dotsTarget]);
    }

    function readJson(path: string): var {
        try {
            return JSON.parse(CUtils.readFile(path)) ?? {};
        } catch (e) {
            return {};
        }
    }

    // The branch of the installed Caelestia dots, or "" when the CLI doesn't manage them or they come
    // from someone's fork
    function installedDotsBranch(): string {
        const path = `${Paths.config}/dots.json`;
        const source = CUtils.fileExists(path) ? root.readJson(path).source : null;
        if (!source || (source.url && !/caelestia-dots\/caelestia(\.git)?\/?$/.test(source.url)))
            return "";
        return source.branch || "main";
    }

    // `dotsBranches` in news.json maps a branch of the dots to the one its users should move to, such as
    // `{ "unstable": "main" }` once unstable is merged and deleted
    function checkDots(): void {
        const branch = root.installedDotsBranch();
        if (!root.settings.dotsNotices || !branch)
            return;
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            let target;
            try {
                target = JSON.parse(xhr.responseText).dotsBranches?.[branch];
            } catch (e) {
                return;
            }
            if (typeof target !== "string" || !/^[\w][\w.\/-]*$/.test(target) || target === branch)
                return;
            root.dotsBranch = branch;
            root.dotsTarget = target;
            // Peeks in for this once; afterwards it is a row in the other notices
            const offer = `${branch}>${target}`;
            if (root.state.dotsOffer !== offer) {
                root.saveState({
                    dotsOffer: offer
                });
                root.showPeek();
            } else if (peek.active) {
                peek.info = Object.assign({}, peek.info, {
                    dotsBranch: branch,
                    dotsTarget: target
                });
            }
        };
        xhr.open("GET", `https://raw.githubusercontent.com/deeadly137/caelestia-plugins/main/news.json`);
        xhr.send();
    }

    function checkVersion(): void {
        if (!root.versionChecked && root.stateLoaded)
            versionProc.running = true;
    }

    function fetchCompare(sha: string, force: bool): void {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                const data = JSON.parse(xhr.responseText);
                if (data.status !== "ahead" || !(data.ahead_by > 0))
                    return;
                const commits = data.commits ?? [];
                const headSha = commits.length > 0 ? commits[commits.length - 1].sha : "main";
                const parsed = root.parseVersion(root.state.seenVersion ?? "");
                const info = {
                    title: qsTr("Update available"),
                    versionLine: qsTr("%1 new commit(s) on main%2").arg(data.ahead_by).arg(parsed.rev ? ` · installed r${parsed.rev}` : ""),
                    changes: root.recentChanges(commits),
                    compareUrl: data.html_url ?? `${root.repoUrl}/compare/${sha}...main`,
                    headSha: headSha,
                    message: qsTr("There's a new version of Caelestia Shell (with plugins). I'd recommend to update.")
                };
                root.fetchNews(info, force);
            } catch (e) {
                console.warn("[welcome] could not read update info:", e);
            }
        };
        xhr.open("GET", `https://api.github.com/repos/deeadly137/caelestia-plugins/compare/${sha}...main`);
        xhr.send();
    }

    // The names of the newest commits for "What's new", without merges and automated ones
    function recentChanges(commits: var): var {
        const subject = c => String(c.commit.message).split("\n")[0];
        return Array.from(commits).filter(c => !/^merge (branch|pull request|remote|upstream)\b|\[CI\]|^chore\(nix\)/i.test(subject(c))).sort((a, b) => Date.parse(b.commit.committer.date) - Date.parse(a.commit.committer.date)).slice(0, 4).map(c => root.shortChange(subject(c)));
    }

    // "fix(components): elide compact notif bodies (#2459)" → "Elide compact notif bodies"
    function shortChange(subject: string): string {
        const text = subject.replace(/^[a-z]+(\([^)]*\))?!?:\s+/, "").replace(/\s*\(#\d+\)$/, "").trim();
        const line = text.charAt(0).toUpperCase() + text.slice(1);
        return line.length > 60 ? line.slice(0, 59).replace(/\s+$/, "") + "…" : line;
    }

    // The maintainer can put a custom message in `news.json` on main.
    function fetchNews(info: var, force: bool): void {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                const news = JSON.parse(xhr.responseText);
                if (typeof news.message === "string" && news.message.length > 0)
                    info.message = news.message;
            } catch (e) {}
            root.shellInfo = info;
            if (force || root.state.dismissedHead !== info.headSha)
                root.showPeek();
        };
        xhr.open("GET", `https://raw.githubusercontent.com/deeadly137/caelestia-plugins/main/news.json`);
        xhr.send();
    }

    // Runs after every refresh of the plugin list (the shell refreshes it in the background); the
    // stored key keeps the same set of updates from being announced twice
    function checkPluginUpdates(): void {
        if (!root.stateLoaded || PluginList.loading || PluginList.fromCache)
            return;
        root.pluginsChecked = true;
        // Installed by themselves, nothing to ask about
        if (!root.settings.pluginUpdateNotices || Plugins.autoUpdate === true)
            return;
        const updates = Array.from(Plugins.plugins).map(p => PluginList.updateFor(p)).filter(u => u);
        const key = updates.map(u => `${u.listedId}@${u.version}`).sort().join(",");
        if (key === (root.state.pluginUpdates ?? ""))
            return;
        root.saveState({
            pluginUpdates: key
        });
        if (updates.length > 0) {
            root.pluginInfo = {
                count: updates.length,
                names: updates.map(u => u.name || u.listedId).join(", ")
            };
            root.showPeek();
        }
    }

    // Preview the update avatar with the real data if we have it, otherwise as if the newest commits
    // weren't installed yet
    function testUpdate(): void {
        if (root.shellInfo) {
            root.showPeek();
            return;
        }
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            let changes = [];
            try {
                changes = root.recentChanges(JSON.parse(xhr.responseText));
            } catch (e) {
                console.warn("[welcome] could not read the latest commits:", e);
            }
            const parsed = root.parseVersion(root.state.seenVersion ?? "");
            root.fetchNews({
                title: qsTr("Update available"),
                versionLine: qsTr("%1 new commit(s) on main%2").arg(3).arg(parsed.rev ? ` · installed r${parsed.rev}` : ""),
                changes: changes,
                compareUrl: `${root.repoUrl}/commits/main`,
                headSha: "preview",
                message: qsTr("There's a new version of Caelestia Shell (with plugins). I'd recommend to update.")
            }, true);
        };
        xhr.open("GET", "https://api.github.com/repos/deeadly137/caelestia-plugins/commits?sha=main&per_page=30");
        xhr.send();
    }

    FileView {
        id: stateFile

        path: root.statePath
        printErrors: false
        onLoaded: {
            try {
                root.state = JSON.parse(text()) ?? {};
            } catch (e) {
                root.state = {};
            }
            root.stateLoaded = true;
        }
        onLoadFailed: {
            root.state = {};
            root.stateLoaded = true;
        }
    }

    // Give the shell a moment to settle before greeting
    Timer {
        running: root.stateLoaded
        interval: 3000
        onTriggered: {
            if (!root.state.welcomed && root.settings.welcome)
                root.showWelcome();
            root.checkVersion();
            root.checkPluginUpdates();
            root.checkDots();
        }
    }

    Connections {
        function onLoadingChanged(): void {
            root.checkPluginUpdates();
        }

        target: PluginList
    }

    Process {
        id: versionProc

        command: ["sh", "-c", "pacman -Q caelestia-shell-plugins-git 2>/dev/null || pacman -Q caelestia-shell-git 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.versionChecked = true;
                const version = text.trim().split(/\s+/)[1] ?? "";
                if (!version)
                    return;
                root.saveState({
                    seenVersion: version
                });
                const parsed = root.parseVersion(version);
                root.installedRev = parsed.rev;
                root.installedSha = parsed.sha;
                if (root.settings.updateNotices && parsed.sha)
                    root.fetchCompare(parsed.sha, false);
            }
        }
    }

    WelcomeCard {
        id: card

        screen: Quickshell.screens[0]

        onExplore: {
            root.saveState({
                welcomed: true
            });
            root.openPlugins();
        }
        onDismissed: root.saveState({
            welcomed: true
        })
    }

    UpdatePeek {
        id: peek

        screen: Quickshell.screens[0]

        onUpdateRequested: root.runUpdate()
        onPluginsRequested: root.openPlugins()
        onDotsRequested: root.switchDots()
        onDismissed: root.saveState({
            dismissedHead: peek.info.headSha ?? root.state.dismissedHead
        })
        onMoved: root.saveState({
            peekY: Math.round(peek.dragY)
        })
    }

    IpcHandler {
        // Show the welcome again
        function show(): void {
            root.showWelcome();
        }

        function hide(): void {
            card.close(false);
        }

        // Preview the update avatar and popup
        function testUpdate(): void {
            root.testUpdate();
        }

        // Preview the offer to switch the dots' branch
        function testDots(): void {
            root.dotsBranch = "unstable";
            root.dotsTarget = "main";
            root.showPeek();
        }

        // Open the update popup (after testUpdate or a real notice)
        function popup(): void {
            peek.openPopup();
        }

        target: "welcome"
    }
}
