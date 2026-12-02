import Caelestia.Plugins

SettingsObject {
    property string shell: "fish"

    SettingMeta on shell {
        label: "Terminal shell"
        description: "Executable used by the dashboard terminal tab. Must accept -c COMMAND."
        inputType: SettingMeta.TextField
    }
}
