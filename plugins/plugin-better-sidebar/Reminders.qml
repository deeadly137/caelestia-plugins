// Reminders the AI assistant sets (set_timer / set_reminder). They live in the plugin's service,
// not the sidebar page, so they fire with the sidebar closed, and they are saved to
// ~/.local/share/caelestia/ai/reminders.json so a shell restart does not lose them. One that came
// due while the shell was not running fires on the next start, marked as late.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

QtObject {
    id: root

    property var items: []
    property bool loaded: false
    readonly property string dir: `${Paths.data}/ai`

    readonly property FileView store: FileView {
        path: `${root.dir}/reminders.json`
        printErrors: false

        onLoaded: {
            try {
                const data = JSON.parse(text());
                root.items = Array.isArray(data) ? data.filter(r => r && typeof r.at === "number" && typeof r.message === "string") : [];
            } catch (e) {
                root.items = [];
            }
            root.loaded = true;
            root.check();
        }
        onLoadFailed: root.loaded = true
    }

    readonly property Process mkdir: Process {
        command: ["mkdir", "-p", root.dir]
        onExited: root.store.setText(JSON.stringify(root.items))
    }

    readonly property Timer ticker: Timer {
        interval: 1000
        repeat: true
        running: root.items.length > 0
        onTriggered: root.check()
    }

    // `at` is a time in ms since the epoch
    function add(at: real, message: string): void {
        root.items = root.items.concat([
            {
                "at": Math.round(at),
                "message": String(message || "Reminder")
            }
        ]).sort((a, b) => a.at - b.at);
        root.save();
    }

    function save(): void {
        root.mkdir.running = true;
    }

    function check(): void {
        const now = Date.now();
        const due = root.items.filter(r => r.at <= now);
        if (due.length === 0)
            return;

        root.items = root.items.filter(r => r.at > now);
        for (const reminder of due) {
            const late = now - reminder.at > 60 * 1000;
            const body = late ? `${reminder.message}\n(was due ${Qt.formatDateTime(new Date(reminder.at), "ddd hh:mm")})` : reminder.message;
            Quickshell.execDetached(["notify-send", "-a", "AI assistant", "-i", "alarm", "Reminder", body]);
        }
        root.save();
    }

    Component.onCompleted: root.store.reload()
}
