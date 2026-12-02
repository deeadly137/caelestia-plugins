import Caelestia.Plugins

SettingsObject {
    property string action: "clipboard"
    property string favouriteAction: "clipfav"
    property int historySize: 20
    property bool showImages: true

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
        description: "Include binary clipboard entries. They are copied as images, not previewed."
        icon: "image"
        inputType: SettingMeta.Switch
    }
}
