import Caelestia.Plugins

SettingsObject {
    property string barPosition: "left"

    // Bar status icons
    property bool showNotifications: true
    property bool showPeripheralBattery: false
    property var peripheralBatteryExcluded: []

    SettingMeta on barPosition {
        label: "Bar position"
        description: "Screen edge the taskbar sits on. Also set from Nexus → Panels → Taskbar."
        inputType: SettingMeta.SplitButton
        options: ["left", "right", "top", "bottom"]
        optionIcons: ["west", "east", "north", "south"]
    }

    SettingMeta on showNotifications {
        label: "Notifications icon"
        description: "Show the notification status icon in the bar."
        inputType: SettingMeta.Switch
    }

    SettingMeta on showPeripheralBattery {
        label: "Peripheral battery icons"
        description: "Show batteries of mice, keyboards and headsets in the bar."
        inputType: SettingMeta.Switch
    }
}
