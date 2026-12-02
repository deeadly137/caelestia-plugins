import Caelestia.Plugins

SettingsObject {
    property string clientId: "1126685412586733678"
    property bool steamAutoDetect: true
    property string steamBlacklist: ""
    property string targetWindows: ""
    property bool shellInfo: true
    property string shellImage: "https://raw.githubusercontent.com/dim-ghub/midnight-shell/main/assets/logo.png"
    property bool manualOverride: false
    property string details: ""
    property string state: ""
    property string largeImage: ""
    property string smallImage: ""

    SettingMeta on clientId {
        label: "Application ID"
        description: "Discord application whose name and art keys the presence uses."
        icon: "badge"
        inputType: SettingMeta.TextField
    }

    SettingMeta on steamAutoDetect {
        label: "Detect Steam games"
        description: "Show a running steam_app_* window with its store name and review score."
        icon: "sports_esports"
        inputType: SettingMeta.Switch
    }

    SettingMeta on steamBlacklist {
        label: "Steam blacklist"
        description: "Comma-separated app ids (or ^regex$) that are never shown."
        icon: "block"
        inputType: SettingMeta.TextField
    }

    SettingMeta on targetWindows {
        label: "Target windows"
        description: "Comma-separated window classes (or ^regex$) shown as \"Using <class>\"."
        icon: "select_window"
        inputType: SettingMeta.TextField
    }

    SettingMeta on shellInfo {
        label: "Shell info"
        description: "When nothing else matches, show the OS, kernel and colour scheme."
        icon: "info"
        inputType: SettingMeta.Switch
    }

    SettingMeta on shellImage {
        label: "Shell info image"
        description: "Large image URL or art key for the shell info presence."
        icon: "image"
        inputType: SettingMeta.TextField
    }

    SettingMeta on manualOverride {
        label: "Manual override"
        description: "Always show the custom details below instead of detected activity."
        icon: "edit"
        inputType: SettingMeta.Switch
    }

    SettingMeta on details {
        label: "Details"
        description: "First line of the manual presence."
        icon: "title"
        inputType: SettingMeta.TextField
    }

    SettingMeta on state {
        label: "State"
        description: "Second line of the manual presence."
        icon: "short_text"
        inputType: SettingMeta.TextField
    }

    SettingMeta on largeImage {
        label: "Large image"
        description: "Art key or URL for the manual presence."
        icon: "photo"
        inputType: SettingMeta.TextField
    }

    SettingMeta on smallImage {
        label: "Small image"
        description: "Art key or URL for the small badge of the manual presence."
        icon: "photo_size_select_small"
        inputType: SettingMeta.TextField
    }
}
