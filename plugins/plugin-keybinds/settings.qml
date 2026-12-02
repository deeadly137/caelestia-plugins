import Caelestia.Plugins

SettingsObject {
    property string action: "keybinds"
    property int limit: 100

    SettingMeta on action {
        label: "Keybinds command"
        description: "Lists Hyprland keybinds. Name after the launcher's command prefix (\">\" by default), so \"keybinds\" opens it as \">keybinds\"."
        icon: "keyboard"
        inputType: SettingMeta.TextField
    }

    SettingMeta on limit {
        label: "Result limit"
        description: "Maximum number of keybinds shown per query."
        icon: "format_list_numbered"
        inputType: SettingMeta.SpinBox
        min: 1
        max: 500
    }
}
