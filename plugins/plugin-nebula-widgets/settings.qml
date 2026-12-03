import Caelestia.Plugins

SettingsObject {
    property bool corner: true
    property bool hideWithWindows: true
    property real scale: 1

    SettingMeta on corner {
        label: "Corner widget list"
        description: "Hover the bottom-left corner to add, open or remove widgets, or to edit their layout."
        icon: "widgets"
        inputType: SettingMeta.Switch
    }

    SettingMeta on hideWithWindows {
        label: "Fade behind windows"
        description: "Fade the widgets out while windows are tiled over the desktop."
        icon: "visibility_off"
        inputType: SettingMeta.Switch
    }

    SettingMeta on scale {
        label: "Card scale"
        description: "Size of card widgets such as the desktop clock's frame."
        icon: "photo_size_select_large"
        inputType: SettingMeta.Slider
        min: 0.7
        max: 1.5
        step: 0.05
        displayScale: 100
        suffix: "%"
    }
}
