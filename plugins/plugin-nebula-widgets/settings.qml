import Caelestia.Plugins

SettingsObject {
    property bool corner: true
    property bool hideWithWindows: true
    property real scale: 1
    property string surface: "glass"
    property bool blur: true
    property real opacity: 0.7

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
        description: "Size of card widgets such as the desktop clock or the weather card."
        icon: "photo_size_select_large"
        inputType: SettingMeta.Slider
        min: 0.7
        max: 1.5
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on surface {
        label: "Card surface"
        description: "How widget cards are drawn unless a card picks its own in its quick-edit options."
        icon: "layers"
        inputType: SettingMeta.Dropdown
        options: ["glass", "blur", "frosted", "material"]
    }

    SettingMeta on blur {
        label: "Blur glass cards"
        description: "Blur the wallpaper behind glass cards."
        icon: "blur_on"
        inputType: SettingMeta.Switch
    }

    SettingMeta on opacity {
        label: "Card opacity"
        description: "How solid the cards' backgrounds are."
        icon: "opacity"
        inputType: SettingMeta.Slider
        min: 0.2
        max: 1
        step: 0.05
        displayScale: 100
        suffix: "%"
    }
}
