// Owns the focus timer, the focus history and screen time for as long as the plugin is enabled, and
// publishes them as the `focus.state` hook value for the dashboard tab and the settings page.
// Disabling the plugin destroys them, so nothing is tracked while it is off.
import QtQuick
import qs.services
import deeadly137.focus

QtObject {
    id: root

    required property var settings
    readonly property string owner: "deeadly137/focus"

    readonly property FocusLedger ledger: FocusLedger {
        settings: root.settings
    }

    readonly property ScreenTime screenTime: ScreenTime {
        idleSecs: (root.settings?.idleMins ?? 5) * 60
    }

    readonly property FocusTimer timer: FocusTimer {
        settings: root.settings
        ledger: root.ledger
        screenTime: root.screenTime
    }

    function onUnload(): void {
        // `root` is already gone when the loader calls this, hence the literal owner.
        Hooks.unregister("deeadly137/focus");
    }

    Component.onCompleted: Hooks.setValue("focus.state", root.owner, root)
}
