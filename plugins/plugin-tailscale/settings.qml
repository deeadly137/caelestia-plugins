import Caelestia.Plugins

SettingsObject {
    property int pollSeconds: 15
    property bool notify: true
    property bool hideWhenStopped: false
    property bool showOffline: false

    SettingMeta on pollSeconds {
        label: "Refresh interval"
        description: "How often the status is read while the popout is closed (it refreshes every 3 seconds while open)."
        icon: "schedule"
        inputType: SettingMeta.SpinBox
        min: 5
        max: 300
        step: 5
        suffix: " s"
    }

    SettingMeta on notify {
        label: "Connection notifications"
        description: "Show a toast when Tailscale connects or disconnects."
        icon: "notifications"
        inputType: SettingMeta.Switch
    }

    SettingMeta on hideWhenStopped {
        label: "Hide the bar icon when stopped"
        description: "Only show the icon while Tailscale is connected or needs attention."
        icon: "visibility_off"
        inputType: SettingMeta.Switch
    }

    SettingMeta on showOffline {
        label: "Show offline devices"
        description: "List devices that are offline in the popout too."
        icon: "devices"
        inputType: SettingMeta.Switch
    }
}
