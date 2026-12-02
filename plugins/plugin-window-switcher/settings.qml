import Caelestia.Plugins

SettingsObject {
    property string action: "windows"
    property bool activeWorkspaceOnly: true
    property int limit: 20

    SettingMeta on action {
        label: "Windows command"
        description: "Lists open windows. Name after the launcher's command prefix (\">\" by default), so \"windows\" opens it as \">windows\"."
        icon: "select_window"
        inputType: SettingMeta.TextField
    }

    SettingMeta on activeWorkspaceOnly {
        label: "Active workspace only"
        description: "List only windows on the focused workspace, including a focused special workspace."
        icon: "workspaces"
        inputType: SettingMeta.Switch
    }

    SettingMeta on limit {
        label: "Result limit"
        description: "Maximum number of windows shown per query."
        icon: "format_list_numbered"
        inputType: SettingMeta.SpinBox
        min: 1
        max: 100
    }
}
