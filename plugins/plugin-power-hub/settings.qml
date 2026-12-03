import Caelestia.Plugins

SettingsObject {
    property string dialStyle: "rim"
    property bool confirmDangerous: true
    property bool hyprshutdown: false
    property bool statusChips: true
    property bool centreLogo: false
    property bool pitchBlack: false

    SettingMeta on dialStyle {
        label: "Dial style"
        description: "Rim draws a wavy track along the dial; halo rings the centre instead."
        icon: "donut_large"
        inputType: SettingMeta.Dropdown
        options: ["rim", "halo"]
    }

    SettingMeta on confirmDangerous {
        label: "Confirm power off and reboot"
        description: "Ask for a second press before powering off or rebooting."
        icon: "verified_user"
        inputType: SettingMeta.Switch
    }

    SettingMeta on hyprshutdown {
        label: "Close apps first"
        description: "Log out, power off and reboot through hyprshutdown, which closes every app gracefully and shows what is still open. Without hyprshutdown installed the normal command runs."
        icon: "apps_outage"
        inputType: SettingMeta.Switch
    }

    SettingMeta on statusChips {
        label: "Status chips"
        description: "Show when a screen recording or keep-awake is active."
        icon: "info"
        inputType: SettingMeta.Switch
    }

    SettingMeta on centreLogo {
        label: "Caelestia logo in the centre"
        description: "Use the Caelestia logo instead of the session GIF (Nexus → Appearance)."
        icon: "image"
        inputType: SettingMeta.Switch
    }

    SettingMeta on pitchBlack {
        label: "Pitch black backdrop"
        icon: "contrast"
        inputType: SettingMeta.Switch
    }
}
