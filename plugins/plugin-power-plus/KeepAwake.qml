// Keep Awake's service. The three modes (from vacuited's shell):
//   0 off       normal power management
//   1 no sleep  idle actions other than locking (screen off, suspend) are held back through the
//               shell's `idle.blockAction` hook, so the screen still locks when idle
//   2 no lock   the shell's own idle inhibitor (`RuntimeState.inhibitIdle`), which stops every idle
//               action; the bar and the rest of the shell keep showing it as before
// Power+ registers the card (`utilities.keepAwake` slot), the `idle.blockAction` hook and the
// quick toggle only while its keep-awake switch is on.
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.State
import qs.services

QtObject {
    id: root

    readonly property int off: 0
    readonly property int noSleep: 1
    readonly property int noLock: 2

    readonly property int mode: RuntimeState.inhibitIdle ? root.noLock : state.preventSleep ? root.noSleep : root.off
    readonly property bool active: root.mode !== root.off
    // When the current mode was turned on, in ms since the epoch (0 when unknown)
    readonly property real since: root.mode === root.noLock ? RuntimeState.inhibitingIdleSince : root.mode === root.noSleep ? state.sleepSince : 0

    // Mode 1 survives shell reloads; mode 2 is the shell's own state and lasts as long as it does.
    readonly property PersistentProperties state: PersistentProperties {
        property bool preventSleep: false
        property real sleepSince: 0

        reloadableId: "keepawake"
    }

    readonly property IpcHandler ipc: IpcHandler {
        function getMode(): int {
            return root.mode;
        }

        function setMode(mode: int): void {
            root.setMode(mode);
        }

        function cycle(): void {
            root.cycle();
        }

        function isEnabled(): bool {
            return root.active;
        }

        target: "keepawake"
    }

    function setMode(mode: int): void {
        const next = Math.max(root.off, Math.min(root.noLock, mode));
        if (next === root.noSleep && !state.preventSleep)
            state.sleepSince = Date.now();
        // The inhibitor first: switching between the two on-modes must not pass through "off"
        RuntimeState.inhibitIdle = next === root.noLock;
        state.preventSleep = next === root.noSleep;
    }

    function cycle(): void {
        root.setMode((root.mode + 1) % 3);
    }
}
