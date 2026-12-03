import Caelestia.Plugins

SettingsObject {
    property bool clockTime: false

    SettingMeta on clockTime {
        label: "Show the clock time"
        description: "\"until 22:30\" or \"full at 22:30\" instead of the time left."
        icon: "schedule"
        inputType: SettingMeta.Switch
    }
}
