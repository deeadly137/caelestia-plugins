// Dashboard++: MiDnight's Dashboard tab in place of the stock one. This entry point owns what the tab
// needs from MiDnight's services (the Pastafarian holidays and the Hyprland splash) and the settings
// that replace MiDnight's `Config.dashboard.*` options, hands itself to
// the dashboard parts that need it, and runs one DashSwapper per screen, which swaps the tab in the running shell. Nothing in the shell is
// edited. Disable the plugin and the stock Dashboard tab comes back.
import evergreenpro.dashplus
import QtQuick
import Quickshell
import Quickshell.Io
import M3Shapes
import Caelestia
import Caelestia.Plugins
import qs.services

QtObject {
    id: root

    required property SettingsObject settings

    readonly property string owner: "evergreenpro/dashplus"
    readonly property string holidaysUrl: "https://pastafariancalendar.com/holidays4.json"

    // MiDnight's dashboard options, named like its Config.dashboard keys
    readonly property bool showPastafarianHolidays: settings.showPastafarianHolidays
    readonly property bool showHyprlandSplash: settings.showHyprlandSplash
    readonly property bool useMediaShapes: settings.useMediaShapes
    readonly property bool syncMediaShapesToBeat: settings.syncMediaShapesToBeat
    readonly property bool randomizeMediaShapeColors: settings.randomizeMediaShapeColors
    readonly property bool colorizeMediaGif: settings.colorizeMediaGif

    // The profile picture shape is stored by name; fall back to Pill for anything unknown
    readonly property int profilePicShape: {
        const value = MaterialShape[settings.profilePicShape];
        return value === undefined ? MaterialShape.Pill : value;
    }

    // Pastafarian holidays
    property var events: []

    // What the calendar reads: nothing while the option is off
    readonly property var holidays: showPastafarianHolidays ? events : []
    property bool loaded: false
    property bool loading: false

    // `hyprctl splash`
    property string splashText: ""

    readonly property Variants swappers: Variants {
        model: Quickshell.screens

        DashSwapper {
            plus: root
        }
    }

    readonly property Process splashProcess: Process {
        running: true
        command: ["hyprctl", "splash"]
        stdout: StdioCollector {
            onStreamFinished: root.splashText = text.trim()
        }
    }

    readonly property Connections nmcli: Connections {
        function onIsConnectedChanged(): void {
            if (Nmcli.isConnected && !root.loaded)
                root.reload();
        }

        target: Nmcli
    }

    readonly property Timer retryTimer: Timer {
        interval: 30000
        repeat: true
        onTriggered: root.reload()
    }

    function reload(): void {
        if (loading || loaded || !showPastafarianHolidays)
            return;
        loading = true;

        Requests.get(holidaysUrl, text => {
            loading = false;
            try {
                const data = JSON.parse(text);
                if (Array.isArray(data)) {
                    events = data;
                    loaded = true;
                    retryTimer.stop();
                } else {
                    console.error("Pastafarian calendar response is not an array");
                    retryTimer.restart();
                }
            } catch (e) {
                console.error("Failed to parse Pastafarian calendar events:", e);
                retryTimer.restart();
            }
        }, err => {
            loading = false;
            console.warn("Failed to fetch Pastafarian calendar events:", err);
            retryTimer.restart();
        });
    }

    onShowPastafarianHolidaysChanged: {
        if (showPastafarianHolidays)
            reload();
        else
            retryTimer.stop();
    }

    Component.onCompleted: {
        reload();
    }
}
