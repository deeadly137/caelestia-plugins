import Caelestia.Plugins

SettingsObject {
    // Desktop entry ids hidden from the launcher. Edited from the launcher's per-app button.
    property var hiddenApps: []

    property SettingsObject clipboard: SettingsObject {
        property string action: "clipboard"
        property string favouriteAction: "clipfav"
        property int historySize: 20
        property bool showImages: true
        property bool showPreview: true
        property bool useKeybind: true

        SettingMeta on action {
            label: "Clipboard command"
            description: "Shows the clipboard history. Name after the launcher's command prefix (\">\" by default), so \"clipboard\" opens it as \">clipboard\"."
            icon: "content_paste"
            inputType: SettingMeta.TextField
        }

        SettingMeta on favouriteAction {
            label: "Favourites command"
            description: "Lists clips as favourite toggles and keeps the launcher open. Name after the launcher's command prefix (\">\" by default), so \"clipfav\" opens it as \">clipfav\"."
            icon: "star"
            inputType: SettingMeta.TextField
        }

        SettingMeta on historySize {
            label: "History size"
            description: "Maximum number of clips shown per query."
            icon: "history"
            inputType: SettingMeta.SpinBox
            min: 1
            max: 100
        }

        SettingMeta on showImages {
            label: "Show images"
            description: "Include binary clipboard entries. They are copied as images."
            icon: "image"
            inputType: SettingMeta.Switch
        }

        SettingMeta on showPreview {
            label: "Show preview"
            description: "Show the selected image or the full text next to the list."
            icon: "preview"
            inputType: SettingMeta.Switch
        }

        SettingMeta on useKeybind {
            label: "Use the clipboard key"
            description: "With the Caelestia dots, their clipboard key opens this list instead of fuzzel. Adds a few lines to hypr-user.lua the first time you use the list; turning this off removes them."
            icon: "keyboard"
            inputType: SettingMeta.Switch
        }
    }

    property SettingsObject emoji: SettingsObject {
        property string action: "emoji"
        property string favouriteAction: "emojifav"
        property int limit: 20

        SettingMeta on action {
            label: "Emoji command"
            description: "Searches emoji. Name after the launcher's command prefix (\">\" by default), so \"emoji\" opens it as \">emoji\"."
            icon: "mood"
            inputType: SettingMeta.TextField
        }

        SettingMeta on favouriteAction {
            label: "Favourites command"
            description: "Lists emoji as favourite toggles and keeps the launcher open. Name after the launcher's command prefix (\">\" by default), so \"emojifav\" opens it as \">emojifav\"."
            icon: "star"
            inputType: SettingMeta.TextField
        }

        SettingMeta on limit {
            label: "Result limit"
            description: "Maximum number of emoji shown per query."
            icon: "format_list_numbered"
            inputType: SettingMeta.SpinBox
            min: 1
            max: 100
        }
    }

    property SettingsObject keybinds: SettingsObject {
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

    SettingMeta on clipboard {
        label: "Clipboard"
        description: "Clipboard history in the launcher (>clipboard)."
    }

    SettingMeta on emoji {
        label: "Emoji"
        description: "Emoji search in the launcher (>emoji)."
    }

    SettingMeta on keybinds {
        label: "Keybinds"
        description: "Hyprland keybind list in the launcher (>keybinds)."
    }
}
