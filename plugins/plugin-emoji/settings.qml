import Caelestia.Plugins

SettingsObject {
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
