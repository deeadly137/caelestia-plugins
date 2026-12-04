pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Plugins
import qs.services
import deeadly137.nebulawidgets

// Nebula-style desktop widgets. The bottom-layer host supplies the widget canvas; the menu and
// corner are separate overlay windows created once for this screen.
Item {
    id: root

    // Injected by EntryPointLoader. The corner list is optional; Nexus → Wallpaper & style →
    // Widgets is the primary manager.
    required property SettingsObject settings

    readonly property string screenName: Config.screen
    readonly property var screen: Quickshell.screens.find(candidate => candidate.name === root.screenName) ?? null
    readonly property alias inputMask: canvas.inputMask
    // A notes or to-do card is being typed into, or a card's quick-edit popover is open
    readonly property bool wantsKeyboard: Widgets.textEditingCount > 0 || canvas.quickOpen
    readonly property bool cornerEnabled: root.settings?.corner ?? true

    // Every screen's entry writes the same plugin-wide values
    Binding {
        target: Widgets
        property: "scale"
        value: root.settings?.scale ?? 1
    }
    Binding {
        target: Widgets
        property: "blur"
        value: root.settings?.blur ?? true
    }
    Binding {
        target: Widgets
        property: "cardOpacity"
        value: root.settings?.opacity ?? 0.7
    }
    Binding {
        target: Widgets
        property: "surfaceStyle"
        value: root.settings?.surface ?? "glass"
    }

    WidgetsWindow {
        id: canvas

        anchors.fill: parent
        screenName: root.screenName
        hideWithWindows: root.settings?.hideWithWindows ?? true
        toggleBlur: () => {
            if (root.settings)
                root.settings.blur = !root.settings.blur;
        }
    }

    WidgetMenu {
        screen: root.screen
    }

    WidgetsCorner {
        screen: root.screen
        visible: root.cornerEnabled
    }

    // `qs -c caelestia ipc call nebulawidgets edit` and friends; registered once, by the first screen
    Loader {
        active: root.screen === Quickshell.screens[0]

        sourceComponent: IpcHandler {
            function edit(): void {
                Widgets.editing = true;
            }

            function lock(): void {
                Widgets.closeMenu();
                Widgets.editing = false;
            }

            function toggleEdit(): void {
                Widgets.closeMenu();
                Widgets.editing = !Widgets.editing;
            }

            target: "nebulawidgets"
        }
    }
}
