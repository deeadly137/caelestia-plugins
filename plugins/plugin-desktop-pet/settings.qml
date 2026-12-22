import Caelestia.Plugins

SettingsObject {
    property string path: "assets/pusheen"
    property int count: 1
    property real scale: 1
    property bool sharedMonitors: false
    property bool interactions: true
    property bool autoHide: false

    SettingMeta on path {
        label: "Frame pack"
        description: "Directory or .zip containing the standard 46-frame Shimeji pack. Relative paths resolve against the plugin directory."
        inputType: SettingMeta.TextField
    }

    SettingMeta on count {
        label: "Pets"
        description: "Number of pets to show (total across all screens when roaming is on, or per screen when off)."
        inputType: SettingMeta.SpinBox
        min: 1
        max: 8
        step: 1
    }

    SettingMeta on scale {
        label: "Scale"
        description: "Size multiplier for the 128px frame pack."
        inputType: SettingMeta.Slider
        min: 0.5
        max: 2
        step: 0.05
    }

    SettingMeta on sharedMonitors {
        label: "Roam across monitors"
        description: "Share pets across all screens so they walk, climb outer walls, and can be tossed between monitors. Turn off for separate pets on each screen."
        inputType: SettingMeta.Switch
    }

    SettingMeta on interactions {
        label: "Pet & social interactions"
        description: "Allow clicking or rubbing to pet, right-click feeding and quick actions, and playful interactions between multiple pets."
        inputType: SettingMeta.Switch
    }

    SettingMeta on autoHide {
        label: "Hide when windows are open"
        description: "Only show pets on a screen while its active workspace has no tiled windows."
        inputType: SettingMeta.Switch
    }
}
