import Caelestia.Plugins

SettingsObject {
    property bool welcome: true
    property bool updateNotices: true
    property bool pluginUpdateNotices: true
    property bool dotsNotices: true

    SettingMeta on welcome {
        label: "Welcome on first start"
        description: "Introduce plugins the first time the shell starts. Run `qs -c caelestia ipc call welcome show` to see it again."
        icon: "waving_hand"
        inputType: SettingMeta.Switch
    }

    SettingMeta on updateNotices {
        label: "Shell update notices"
        description: "The avatar peeks in from the screen edge when an update is available, with a popup to run caelestia update."
        icon: "new_releases"
        inputType: SettingMeta.Switch
    }

    SettingMeta on pluginUpdateNotices {
        label: "Plugin update notices"
        description: "The avatar also appears when updates for your installed plugins are available in Nexus."
        icon: "extension"
        inputType: SettingMeta.Switch
    }

    SettingMeta on dotsNotices {
        label: "Offer the unstable dots"
        description: "If your Caelestia dots are on another branch, offer to switch them to unstable, which this shell needs for now."
        icon: "science"
        inputType: SettingMeta.Switch
    }
}
