// Tailscale state and actions for the bar icon, popout and quick toggle, published as the
// `tailscale.state` hook value. Everything goes through the `tailscale` CLI: status and preferences
// are read as the user; changes need the user to be Tailscale's operator (see `allowControl`).
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import qs.services

QtObject {
    id: root

    required property var settings

    readonly property string owner: "deeadly137/tailscale"

    // Popouts and pages that are open count themselves here; while any is open the status is
    // refreshed every few seconds instead of every `pollSeconds`.
    property int watchers: 0

    property bool available: true

    property bool loaded: false

    property string backendState: ""

    property string authUrl: ""

    property string tailnet: ""

    property string dnsSuffix: ""

    property var thisDevice: null

    property var peers: []

    property var health: []

    property var prefs: ({})

    property var accounts: []

    property string error: ""

    property bool needsOperator: false

    property bool busy: false

    readonly property bool running: backendState === "Running"

    readonly property bool stopped: backendState === "Stopped"

    readonly property bool needsLogin: backendState === "NeedsLogin" || backendState === "NoState"

    readonly property bool needsApproval: backendState === "NeedsMachineAuth"

    readonly property var exitNode: peers.find(p => p.isExitNode) ?? null

    readonly property var exitNodeOptions: peers.filter(p => p.exitNodeOption)

    readonly property bool advertisingExitNode: (prefs.AdvertiseRoutes ?? []).some(r => r === "0.0.0.0/0" || r === "::/0")

    readonly property string stateLabel: {
        if (!available)
            return qsTr("Tailscale is not installed");
        if (!loaded)
            return qsTr("Checking…");
        if (running)
            return exitNode ? qsTr("Connected via %1").arg(exitNode.name) : qsTr("Connected");
        if (needsLogin)
            return qsTr("Logged out");
        if (needsApproval)
            return qsTr("Waiting for approval in the admin console");
        if (stopped)
            return qsTr("Stopped");
        return backendState || qsTr("Not running");
    }

    // Polling: `tailscale status --json`, then the preferences
    readonly property Process statusProc: Process {
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim().startsWith("{"))
                    root.applyStatus(text);
            }
        }
        onExited: root.prefsProc.running = true
    }

    readonly property Process whichProc: Process {
        command: ["sh", "-c", "command -v tailscale"]
        onExited: code => {
            root.available = code === 0;
            if (root.available) {
                root.refresh();
                root.loadAccounts();
            }
        }
    }

    readonly property Process prefsProc: Process {
        command: ["tailscale", "debug", "prefs"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.prefs = JSON.parse(text);
                } catch (e) {
                    root.prefs = {};
                }
            }
        }
    }

    readonly property Timer poll: Timer {
        interval: root.watchers > 0 ? 3000 : Math.max(5, root.settings?.pollSeconds ?? 15) * 1000
        repeat: true
        running: root.available
        onTriggered: root.refresh()
    }

    // Actions run one at a time; a failure is shown in the popout and as a toast.
    property var queue: []

    readonly property Process actionProc: Process {
        property string label: ""

        // Collectors hold the exit until their stream ends, so their text is complete here
        stdout: StdioCollector {
            id: actionOut
        }
        stderr: StdioCollector {
            id: actionErr
        }
        onExited: code => root.finishAction(code, label, `${actionErr.text}\n${actionOut.text}`)
    }

    readonly property Process loginProc: Process {
        command: ["tailscale", "login"]
        stdout: SplitParser {
            onRead: line => root.openLoginUrl(line)
        }
        stderr: SplitParser {
            onRead: line => root.openLoginUrl(line)
        }
        onExited: root.refresh()
    }

    // `tailscale switch --list` prints "ID  Tailnet  Account", the current one marked with "*".
    readonly property Process accountsProc: Process {
        command: ["tailscale", "switch", "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = text.split("\n").slice(1).map(line => line.trim()).filter(line => line.length > 0);
                root.accounts = rows.map(line => {
                    const cols = line.split(/\s+/);
                    const current = cols[cols.length - 1].endsWith("*");
                    return {
                        id: cols[0],
                        tailnet: cols[1] ?? "",
                        account: (cols[2] ?? "").replace(/\*$/, ""),
                        current: current
                    };
                });
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                // Listing accounts needs operator rights; without them the section stays hidden
                // rather than asking for control before the user tried to change anything.
                if (/access denied/i.test(text))
                    root.accounts = [];
            }
        }
    }

    readonly property IpcHandler ipc: IpcHandler {
        function up(): void {
            root.setRunning(true);
        }

        function down(): void {
            root.setRunning(false);
        }

        function toggle(): void {
            root.toggle();
        }

        function status(): string {
            return JSON.stringify({
                state: root.backendState,
                tailnet: root.tailnet,
                ip: root.thisDevice?.ip ?? "",
                exitNode: root.exitNode?.name ?? ""
            });
        }

        target: "tailscale"
    }

    function refresh(): void {
        if (root.available && !root.statusProc.running)
            root.statusProc.running = true;
    }

    function run(args: var, label: string): void {
        root.queue = [...root.queue,
            {
                args: args,
                label: label
            }
        ];
        root.next();
    }

    function next(): void {
        if (root.busy || root.queue.length === 0)
            return;
        const [job, ...rest] = root.queue;
        root.queue = rest;
        root.busy = true;
        root.actionProc.label = job.label;
        root.actionProc.command = job.args;
        root.actionProc.running = true;
    }

    function finishAction(code: int, label: string, output: string): void {
        root.busy = false;
        if (code === 0) {
            root.error = "";
        } else {
            const text = output.trim();
            if (/access denied|requires root|operator/i.test(text)) {
                root.needsOperator = true;
                root.error = qsTr("Tailscale only lets its operator change settings. Use \"Allow control\" to make your user the operator.");
            } else {
                root.error = text.split("\n")[0] || qsTr("%1 failed").arg(label);
            }
            Toaster.toast(qsTr("Tailscale: %1 failed").arg(label), root.error, "error");
        }
        root.refresh();
        root.loadAccounts();
        Qt.callLater(root.next);
    }

    function setRunning(on: bool): void {
        root.run(["tailscale", on ? "up" : "down"], on ? qsTr("connect") : qsTr("disconnect"));
    }

    function toggle(): void {
        root.setRunning(!root.running);
    }

    // `id` is a peer's IP or name; empty turns the exit node off
    function setExitNode(id: string): void {
        root.run(["tailscale", "set", `--exit-node=${id}`], qsTr("exit node"));
    }

    // A `tailscale set` boolean flag, e.g. "accept-dns", "accept-routes", "shields-up", "ssh"
    function setFlag(flag: string, on: bool): void {
        root.run(["tailscale", "set", `--${flag}=${on}`], flag);
    }

    // Opens the sign-in page: Tailscale prints it (and puts it into the status) once login starts.
    function login(): void {
        if (root.authUrl) {
            Qt.openUrlExternally(root.authUrl);
            return;
        }
        root.loginProc.running = true;
    }

    function openLoginUrl(line: string): void {
        const match = line.match(/https:\/\/\S+/);
        if (match)
            Qt.openUrlExternally(match[0]);
    }

    // Makes the current user Tailscale's operator, once, with the desktop's password prompt. Only
    // ever run from the "Allow control" button.
    function allowControl(): void {
        root.run(["pkexec", "tailscale", "set", `--operator=${Quickshell.env("USER")}`], qsTr("allow control"));
        root.needsOperator = false;
    }

    function switchAccount(id: string): void {
        root.run(["tailscale", "switch", id], qsTr("switch account"));
    }

    function loadAccounts(): void {
        if (root.available && !root.accountsProc.running)
            root.accountsProc.running = true;
    }

    function copy(text: string): void {
        Quickshell.clipboardText = text;
        Toaster.toast(qsTr("Copied"), text, "content_copy");
    }

    function formatBytes(bytes: real): string {
        const units = ["B", "KB", "MB", "GB", "TB"];
        let value = bytes;
        let unit = 0;
        while (value >= 1024 && unit < units.length - 1) {
            value /= 1024;
            unit++;
        }
        return `${value.toFixed(unit === 0 ? 0 : 1)} ${units[unit]}`;
    }

    function lastSeenLabel(peer: var): string {
        if (peer.online)
            return peer.active ? (peer.direct ? qsTr("Direct") : qsTr("Relayed via %1").arg(peer.relay)) : qsTr("Idle");
        if (!peer.lastSeen)
            return qsTr("Offline");
        const mins = Math.round((Date.now() - peer.lastSeen.getTime()) / 60000);
        if (mins < 60)
            return qsTr("Seen %1m ago").arg(Math.max(1, mins));
        if (mins < 48 * 60)
            return qsTr("Seen %1h ago").arg(Math.round(mins / 60));
        return qsTr("Seen %1d ago").arg(Math.round(mins / 1440));
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/tailscale");
    }

    function node(raw: var): var {
        const ips = raw?.TailscaleIPs ?? [];
        const lastSeen = raw?.LastSeen ? new Date(raw.LastSeen) : null;
        return {
            id: raw?.ID ?? "",
            name: (raw?.DNSName ?? "").split(".")[0] || raw?.HostName || "",
            hostName: raw?.HostName ?? "",
            dnsName: (raw?.DNSName ?? "").replace(/\.$/, ""),
            ip: ips.find(ip => !ip.includes(":")) ?? ips[0] ?? "",
            ips: ips,
            os: raw?.OS ?? "",
            online: raw?.Online === true,
            active: raw?.Active === true,
            exitNodeOption: raw?.ExitNodeOption === true,
            isExitNode: raw?.ExitNode === true,
            // A direct connection has a current address; otherwise traffic goes through a DERP relay
            direct: !!raw?.CurAddr,
            relay: raw?.Relay ?? "",
            rx: raw?.RxBytes ?? 0,
            tx: raw?.TxBytes ?? 0,
            keyExpired: raw?.Expired === true,
            // Go's zero time means "never seen"
            lastSeen: lastSeen && lastSeen.getFullYear() > 1 ? lastSeen : null
        };
    }

    function applyStatus(text: string): void {
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            root.error = qsTr("Could not read tailscale status");
            return;
        }
        const wasRunning = root.running;
        const hadState = root.loaded;

        root.backendState = data.BackendState ?? "";
        root.authUrl = data.AuthURL ?? "";
        root.tailnet = data.CurrentTailnet?.Name ?? "";
        root.dnsSuffix = data.CurrentTailnet?.MagicDNSSuffix ?? data.MagicDNSSuffix ?? "";
        root.thisDevice = data.Self ? root.node(data.Self) : null;
        root.peers = Object.values(data.Peer ?? {}).map(root.node).sort((a, b) => (b.online - a.online) || a.name.localeCompare(b.name));
        root.health = Array.isArray(data.Health) ? data.Health : [];
        // `error` belongs to the last action; a status read does not clear it
        root.loaded = true;

        if (hadState && wasRunning !== root.running && root.settings?.notify)
            Toaster.toast(root.running ? qsTr("Tailscale connected") : qsTr("Tailscale disconnected"), root.tailnet, root.running ? "vpn_lock" : "vpn_key_off");
    }

    Component.onCompleted: {
        Hooks.setValue("tailscale.state", root.owner, root);
        root.whichProc.running = true;
    }
}
