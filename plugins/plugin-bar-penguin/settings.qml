import Caelestia.Plugins

SettingsObject {
    property bool classicColours: false
    property int walkAbove: 5
    property int runAbove: 15
    property real size: 1

    SettingMeta on classicColours {
        label: "Classic colours"
        description: "Black, white and orange instead of the colour scheme."
        icon: "palette"
        inputType: SettingMeta.Switch
    }

    SettingMeta on walkAbove {
        label: "Wake up at"
        description: "CPU load at which the penguin stops sleeping and starts walking."
        icon: "directions_walk"
        inputType: SettingMeta.Slider
        min: 1
        max: 50
        step: 1
        suffix: "%"
    }

    SettingMeta on runAbove {
        label: "Run at"
        description: "CPU load at which the penguin starts running."
        icon: "directions_run"
        inputType: SettingMeta.Slider
        min: 2
        max: 100
        step: 1
        suffix: "%"
    }

    SettingMeta on size {
        label: "Size"
        description: "Relative to the bar's width."
        icon: "photo_size_select_small"
        inputType: SettingMeta.Slider
        min: 0.6
        max: 1.2
        step: 0.05
        displayScale: 100
        suffix: "%"
    }
}
