pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services

// The Focus plugin's timer and countdowns (its `focus.state` hook value) for the timers and
// countdown cards. Without Focus the countdown card still shows the date set in its own options,
// and the timers card says it needs Focus; these stand-ins keep the cards' bindings valid.
Singleton {
    id: root

    readonly property var shared: Hooks.value("focus.state", null)
    readonly property bool available: root.shared !== null
    readonly property var timer: root.shared?.timer ?? idleTimer
    readonly property var ledger: root.shared?.ledger ?? dates

    QtObject {
        id: idleTimer

        readonly property bool running: false
        readonly property bool isStopwatch: false
        readonly property bool sessionActive: false
        readonly property bool canSwitchMode: false
        readonly property int completedSessions: 0
        readonly property int durationSecs: 25 * 60
        readonly property int focusMins: 25
        readonly property int elapsed: 0
        readonly property int phaseTotal: 25 * 60
        readonly property real progress: 0
        readonly property string phase: "focus"
        readonly property string display: "25:00"

        function toggle(): void {
        }
        function reset(): void {
        }
        function skipPhase(): void {
        }
        function setMode(mode: string): void {
        }
        function adjust(mins: int): void {
        }
        function extend(mins: int): void {
        }
        function reduce(mins: int): void {
        }
    }

    // Date helpers as in FocusLedger, with no countdowns of its own
    QtObject {
        id: dates

        readonly property var countdowns: []
        readonly property int revision: 0
        readonly property int todaySecs: 0

        function parseLocalDate(dateStr: string): var {
            const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(dateStr || "").trim());
            if (!m)
                return null;
            const d = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12, 0, 0);
            return isNaN(d.getTime()) ? null : d;
        }

        function daysUntil(dateStr: string): int {
            const d = dates.parseLocalDate(dateStr);
            if (!d)
                return 0;
            const now = new Date();
            const today = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 12, 0, 0);
            return Math.round((d - today) / 86400000);
        }

        function formatDateShort(dateStr: string): string {
            const d = dates.parseLocalDate(dateStr);
            return d ? Qt.formatDate(d, "MMM d, yyyy") : "";
        }

        function fmt(secs: int): string {
            const h = Math.floor(secs / 3600);
            const m = Math.floor(secs % 3600 / 60);
            return h > 0 ? `${h}h ${String(m).padStart(2, "0")}m` : `${m}m`;
        }
    }
}
