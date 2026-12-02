import Caelestia.Plugins

SettingsObject {
    // Bar status icons
    property bool showNotifications: true
    property bool showPeripheralBattery: false
    property var peripheralBatteryExcluded: []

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
