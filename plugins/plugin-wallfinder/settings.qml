import Caelestia.Plugins

SettingsObject {
    property SettingsObject wallhaven: SettingsObject {
        property string apiKey: ""

        property bool general: true
        property bool anime: true
        property bool people: true

        property bool sfw: true
        property bool sketchy: false
        property bool nsfw: false

        property string sorting: "relevance"
        property string minimumResolution: "any"
        property string topRange: "1M"
        property string order: "desc"
        property string ratios: "any"

        SettingMeta on general {
            label: "General"
            description: "General wallpapers."
            inputType: SettingMeta.Switch
        }

        SettingMeta on anime {
            label: "Anime"
            description: "Anime wallpapers."
            inputType: SettingMeta.Switch
        }

        SettingMeta on people {
            label: "People"
            description: "People wallpapers."
            inputType: SettingMeta.Switch
        }

        SettingMeta on sfw {
            label: "SFW"
            description: "Safe for work results."
            inputType: SettingMeta.Switch
        }

        SettingMeta on sketchy {
            label: "Sketchy"
            description: "Sketchy results. Requires an API key."
            inputType: SettingMeta.Switch
        }

        SettingMeta on nsfw {
            label: "NSFW"
            description: "Not safe for work results. Requires an API key."
            inputType: SettingMeta.Switch
        }

        SettingMeta on sorting {
            label: "Sorting"
            description: "How search results are ordered."
            icon: "sort"
            inputType: SettingMeta.SplitButton
            options: ["relevance", "date_added", "views", "favorites", "toplist", "random"]
        }

        SettingMeta on minimumResolution {
            label: "Minimum resolution"
            description: "Smallest result that will be returned."
            icon: "aspect_ratio"
            inputType: SettingMeta.SplitButton
            options: ["any", "1920x1080", "2560x1440", "3440x1440", "3840x2160"]
        }

        SettingMeta on topRange {
            label: "Toplist range"
            description: "How far back the toplist looks. Browsing without a search shows the toplist."
            icon: "date_range"
            inputType: SettingMeta.SplitButton
            options: ["1d", "3d", "1w", "1M", "3M", "6M", "1y"]
        }

        SettingMeta on order {
            label: "Order"
            description: "Highest first (desc) or lowest first (asc)."
            icon: "swap_vert"
            inputType: SettingMeta.SplitButton
            options: ["desc", "asc"]
        }

        SettingMeta on ratios {
            label: "Aspect ratio"
            description: "Only show wallpapers with this shape."
            icon: "crop"
            inputType: SettingMeta.SplitButton
            options: ["any", "landscape", "portrait", "16x9", "16x10", "21x9", "9x16"]
        }

        SettingMeta on apiKey {
            label: "API key"
            description: "Optional. Required for sketchy and NSFW results. Create one in your Wallhaven account settings."
            icon: "key"
            inputType: SettingMeta.TextField
        }
    }

    property SettingsObject live: SettingsObject {
        property string source
        property string engineSource
        property bool engineSilent: false
        property real engineVolume: 0.15
        // Pause video and animated wallpapers while a fullscreen window is visible
        property bool pauseOnFullscreen: true

        SettingMeta on source {
            label: "Video or animated image"
            description: "Absolute path to a video, GIF, or animated WebP. Use the controls in Wallpaper & style to pick one."
            inputType: SettingMeta.TextField
        }

        SettingMeta on engineSource {
            label: "Wallpaper Engine scene"
            description: "Scene directory (the folder containing project.json). Use the controls in Wallpaper & style to pick one."
            inputType: SettingMeta.TextField
        }

        SettingMeta on engineSilent {
            label: "Mute engine audio"
            description: "Pass --silent to linux-wallpaperengine."
            inputType: SettingMeta.Switch
        }

        SettingMeta on engineVolume {
            label: "Engine volume"
            description: "Audio volume for scenes that support it (0 to 1)."
            inputType: SettingMeta.Slider
            min: 0
            max: 1
            step: 0.05
        }

        SettingMeta on pauseOnFullscreen {
            label: "Pause on fullscreen"
            description: "Pause video and animated wallpapers while a fullscreen window is visible."
            inputType: SettingMeta.Switch
        }
    }

    SettingMeta on wallhaven {
        label: "Wallhaven"
        description: "Search wallhaven.cc from Wallpaper & style → Wallhaven."
    }

    SettingMeta on live {
        label: "Live wallpaper"
        description: "Video, animated-image and Wallpaper Engine wallpapers."
    }
}
