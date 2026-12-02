import Caelestia.Plugins

SettingsObject {
    property bool autoEnable: true
    property string gameClasses: "^steam_app_.*$, ^gamescope$"
    property bool opaqueWindows: true

    SettingMeta on autoEnable {
        label: "Enable automatically"
        description: "Turn game mode on while a game window is open, and off when the last one closes."
        icon: "sports_esports"
        inputType: SettingMeta.Switch
    }

    SettingMeta on gameClasses {
        label: "Game windows"
        description: "Comma-separated window classes or ^regex$ patterns that count as games."
        icon: "select_window"
        inputType: SettingMeta.TextField
    }

    SettingMeta on opaqueWindows {
        label: "Opaque windows"
        description: "Force every window opaque while game mode is on."
        icon: "opacity"
        inputType: SettingMeta.Switch
    }
}
