// Discord local RPC client written against `Quickshell.Io.Socket`, so the plugin needs no native
// code. The protocol is a stream of frames: a little-endian int32 opcode, an int32 payload length
// and a UTF-8 JSON payload.
//
// `Socket.write()` takes a string and sends it as UTF-8, so a header byte >= 0x80 would be sent as
// two bytes. Opcodes are 0-4, and the payload is padded with trailing spaces (valid JSON
// whitespace) until every length byte is ASCII. Reads arrive as UTF-8 decoded text through a
// `SplitParser` with an empty marker; header bytes are skipped by scanning for complete `{"…}`
// objects, which also copes with frames split across reads.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia

QtObject {
    id: root

    // Set by the owner. The client connects while `active` and `clientId` are both set.
    property bool active: false
    property string clientId: ""

    // True once Discord answered the handshake with READY.
    property bool ready: false
    property string user: ""
    property string lastError: ""
    readonly property bool connected: socket.connected
    readonly property string path: socket.path

    property string buffer: ""
    property var candidates: []
    property int candidateIndex: -1
    property var pendingActivity: null
    property bool hasPending: false

    readonly property string runtimeDir: String(Quickshell.env("XDG_RUNTIME_DIR") ?? "")

    // Discord, Canary/PTB, Vesktop and the Flatpak/Snap builds all expose the same socket, in the
    // runtime dir or in their sandbox's view of it.
    readonly property var socketDirs: ["", "/app/com.discordapp.Discord", "/app/com.discordapp.DiscordCanary", "/app/dev.vencord.Vesktop", "/.flatpak/com.discordapp.Discord/xdg-run", "/.flatpak/dev.vencord.Vesktop/xdg-run", "/snap.discord", "/snap.discord-canary"]

    readonly property int pid: {
        const stat = CUtils.readFile("/proc/self/stat");
        const value = parseInt(String(stat).split(" ")[0]);
        return isNaN(value) ? 0 : value;
    }

    readonly property Socket socket: Socket {
        parser: SplitParser {
            splitMarker: ""

            onRead: data => root.receive(data)
        }

        onConnectionStateChanged: {
            if (root.socket.connected) {
                root.buffer = "";
                root.sendFrame(0, {
                    v: 1,
                    client_id: root.clientId
                });
            } else {
                root.ready = false;
                root.buffer = "";
                if (root.active)
                    root.retryTimer.restart();
            }
        }

        onError: error => {
            root.lastError = `socket error ${error}`;
            if (root.active)
                root.retryTimer.restart();
        }
    }

    readonly property Timer retryTimer: Timer {
        interval: 5000
        onTriggered: root.tryConnect()
    }

    function socketCandidates(): var {
        const out = [];
        if (!root.runtimeDir)
            return out;
        for (const dir of root.socketDirs)
            for (let i = 0; i < 10; i++) {
                const p = `${root.runtimeDir}${dir}/discord-ipc-${i}`;
                if (CUtils.fileExists(p))
                    out.push(p);
            }
        return out;
    }

    // Only paths that exist are tried, so a closed Discord does not log a socket error every
    // retry. The next existing path is used when one refuses the connection.
    function tryConnect(): void {
        if (!root.active || !root.clientId || root.socket.connected)
            return;

        root.candidates = root.socketCandidates();
        if (root.candidates.length === 0) {
            root.retryTimer.restart();
            return;
        }

        root.candidateIndex = (root.candidateIndex + 1) % root.candidates.length;
        root.socket.connected = false;
        root.socket.path = root.candidates[root.candidateIndex];
        root.socket.connected = true;
    }

    function disconnect(): void {
        root.retryTimer.stop();
        root.ready = false;
        if (root.socket.connected)
            root.sendFrame(2, {});
        root.socket.connected = false;
    }

    function utf8Length(text: string): int {
        let length = 0;
        for (let i = 0; i < text.length; i++) {
            const code = text.charCodeAt(i);
            if (code < 0x80)
                length += 1;
            else if (code < 0x800)
                length += 2;
            else if (code >= 0xd800 && code <= 0xdbff) {
                length += 4;
                i += 1;
            } else
                length += 3;
        }
        return length;
    }

    function asciiSafe(length: int): bool {
        return (length & 0x80) === 0 && ((length >> 8) & 0x80) === 0 && ((length >> 16) & 0x80) === 0 && ((length >> 24) & 0x80) === 0;
    }

    function sendFrame(opcode: int, payload: var): bool {
        if (!root.socket.connected)
            return false;

        let json = JSON.stringify(payload);
        let length = root.utf8Length(json);
        while (!root.asciiSafe(length)) {
            json += " ";
            length += 1;
        }

        const bytes = [opcode, 0, 0, 0, length & 0xff, (length >> 8) & 0xff, (length >> 16) & 0xff, (length >> 24) & 0xff];
        root.socket.write(String.fromCharCode(...bytes) + json);
        root.socket.flush();
        return true;
    }

    // Returns [message, endIndex] for the first complete JSON object starting at `{"`, or null.
    function nextMessage(text: string): var {
        for (let start = text.indexOf("{\""); start !== -1; start = text.indexOf("{\"", start + 1)) {
            let depth = 0;
            let inString = false;
            let escaped = false;
            for (let i = start; i < text.length; i++) {
                const c = text[i];
                if (inString) {
                    if (escaped)
                        escaped = false;
                    else if (c === "\\")
                        escaped = true;
                    else if (c === "\"")
                        inString = false;
                } else if (c === "\"") {
                    inString = true;
                } else if (c === "{") {
                    depth++;
                } else if (c === "}" && --depth === 0) {
                    try {
                        return [JSON.parse(text.slice(start, i + 1)), i + 1];
                    } catch (e) {
                        break;
                    }
                }
            }
        }
        return null;
    }

    function receive(data: string): void {
        root.buffer += data;
        for (let next = root.nextMessage(root.buffer); next; next = root.nextMessage(root.buffer)) {
            root.buffer = root.buffer.slice(next[1]);
            root.handle(next[0]);
        }
        // A runaway buffer means the stream is out of sync; start over on the next frame.
        if (root.buffer.length > 1048576)
            root.buffer = "";
    }

    function handle(message: var): void {
        if (message.cmd === "DISPATCH" && message.evt === "READY") {
            root.ready = true;
            root.lastError = "";
            root.user = message.data?.user?.username ?? "";
            if (root.hasPending)
                root.setActivity(root.pendingActivity);
        } else if (message.evt === "ERROR") {
            root.lastError = message.data?.message ?? "Discord returned an error";
            console.warn("discordrpc:", root.lastError);
        } else if (message.code !== undefined && message.message !== undefined) {
            // Close frame payload: {code, message}, e.g. an invalid client id.
            root.lastError = message.message;
            console.warn("discordrpc: closed by Discord:", message.code, message.message);
        }
    }

    // `activity` null clears the presence. The latest value is kept and sent again after a
    // reconnect.
    function setActivity(activity: var): void {
        root.pendingActivity = activity;
        root.hasPending = true;
        if (!root.ready)
            return;

        const args = {
            pid: root.pid
        };
        if (activity)
            args.activity = activity;
        root.sendFrame(1, {
            cmd: "SET_ACTIVITY",
            args: args,
            nonce: String(Date.now())
        });
    }

    onActiveChanged: active ? tryConnect() : disconnect()
    onClientIdChanged: {
        if (root.socket.connected)
            root.disconnect();
        root.tryConnect();
    }

    Component.onCompleted: tryConnect()
    Component.onDestruction: disconnect()
}
