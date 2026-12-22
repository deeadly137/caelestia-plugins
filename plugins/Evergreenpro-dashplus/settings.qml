import Caelestia.Plugins

SettingsObject {
    property string profilePicShape: "Pill"
    property bool showPastafarianHolidays: true
    property bool showHyprlandSplash: false
    property bool useMediaShapes: false
    property bool syncMediaShapesToBeat: false
    property bool randomizeMediaShapeColors: true
    property bool colorizeMediaGif: false

    SettingMeta on profilePicShape {
        label: "Profile picture shape"
        description: "The shape of the profile picture on the Dashboard tab."
        icon: "account_circle"
        inputType: SettingMeta.Dropdown
        options: ["Circle", "Square", "Pill", "Diamond", "ClamShell", "Pentagon", "Gem", "Cookie4Sided", "Cookie6Sided", "Cookie7Sided", "Cookie9Sided", "Cookie12Sided"]
    }

    SettingMeta on showPastafarianHolidays {
        label: "Pastafarian holidays"
        description: "Mark Pastafarian holidays on the calendar with a dot and a tooltip. Off also stops the holiday list from being fetched."
        icon: "celebration"
        inputType: SettingMeta.Switch
    }

    SettingMeta on showHyprlandSplash {
        label: "Hyprland splash"
        description: "Show Hyprland's random splash text next to the profile picture instead of the window manager name."
        icon: "auto_awesome"
        inputType: SettingMeta.Switch
    }

    SettingMeta on useMediaShapes {
        label: "Media shapes"
        description: "Replace the media GIF on the Dashboard tab with MiDnight's drifting shapes."
        icon: "interests"
        inputType: SettingMeta.Switch
    }

    SettingMeta on syncMediaShapesToBeat {
        label: "Sync shapes to the beat"
        description: "Make the shapes follow the music's beat and bass."
        icon: "graphic_eq"
        inputType: SettingMeta.Switch
    }

    SettingMeta on randomizeMediaShapeColors {
        label: "Randomise shape colours"
        description: "Give each shape a random theme colour."
        icon: "palette"
        inputType: SettingMeta.Switch
    }

    SettingMeta on colorizeMediaGif {
        label: "Colourise the media GIF"
        description: "Tint the media GIF with the primary colour."
        icon: "format_color_fill"
        inputType: SettingMeta.Switch
    }
}
