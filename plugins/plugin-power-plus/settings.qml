import Caelestia.Plugins

// Three features, each with its own switch: turning one off gives the shell's own version back.
SettingsObject {
    property SettingsObject battery: SettingsObject {
        property bool enabled: true
        property bool clockTime: false

        SettingMeta on enabled {
            label: "Battery popout"
            description: "A tank that fills with the charge, with the time left and the power profiles, in place of the stock battery popout."
            icon: "battery_charging_full"
            inputType: SettingMeta.Switch
        }

        SettingMeta on clockTime {
            label: "Show the clock time"
            description: "\"until 22:30\" or \"full at 22:30\" instead of the time left."
            icon: "schedule"
            inputType: SettingMeta.Switch
        }
    }

    property SettingsObject keepAwake: SettingsObject {
        property bool enabled: true

        SettingMeta on enabled {
            label: "Keep awake modes"
            description: "Off, no sleep (still locks when idle), and no lock or sleep, in the utilities card and a quick toggle. Off: the stock keep-awake switch."
            icon: "coffee"
            inputType: SettingMeta.Switch
        }
    }

    property SettingsObject powerHub: SettingsObject {
        property bool enabled: true
        property string dialStyle: "rim"
        property bool confirmDangerous: true
        property bool hyprshutdown: false
        property bool statusChips: true
        property bool centreLogo: false
        property bool pitchBlack: false

        SettingMeta on enabled {
            label: "Power hub"
            description: "The radial power hub in place of the stock session menu."
            icon: "power_settings_new"
            inputType: SettingMeta.Switch
        }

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

    SettingMeta on battery {
        label: "Battery"
        icon: "battery_full"
    }

    SettingMeta on keepAwake {
        label: "Keep awake"
        icon: "coffee"
    }

    SettingMeta on powerHub {
        label: "Power hub"
        icon: "power_settings_new"
    }
}
