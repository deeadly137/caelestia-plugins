import Caelestia.Plugins

// Defaults follow vacuited's background visualiser.
SettingsObject {
    property string style: "aurora"
    property string position: "bottom"
    property string layout: "split"
    property bool mirrored: false
    property real heightScale: 0.4
    property real opacity: 0.75
    property real centerGap: 0.2
    property real rounding: 1
    property real spacing: 1
    property string gradientMode: "tritone"
    property real glow: 0.35
    property real sensitivity: 1
    property int attackMs: 45
    property int decayMs: 220
    property real beatReactivity: 0.5
    property string idleMode: "ambient"
    property real idleTimeout: 3
    property bool autoHide: true
    property bool blur: false
    property bool peakCaps: true
    property real auroraLayers: 3
    property real auroraSpeed: 0.85
    property real auroraShimmer: 0.65
    property real waveLayers: 2
    property real waveFill: 0.45
    property real waveCrest: 2.5
    property real dotSize: 1
    property bool dotTrails: true
    property real glowSpread: 0.8
    property bool glowAllEdges: false

    SettingMeta on style {
        label: "Style"
        description: "How the audio is drawn. Classic is the shell's own visualiser."
        icon: "graphic_eq"
        inputType: SettingMeta.Dropdown
        options: ["classic", "aurora", "bars", "wave", "dots", "glow"]
    }

    SettingMeta on position {
        label: "Position"
        description: "The screen edge the visualiser grows from (center draws across the middle)."
        icon: "vertical_align_bottom"
        inputType: SettingMeta.Dropdown
        options: ["bottom", "top", "left", "right", "center"]
    }

    SettingMeta on layout {
        label: "Layout"
        description: "Split leaves a gap in the middle, full spans the edge, symmetric mirrors both halves without a gap."
        icon: "view_column"
        inputType: SettingMeta.Dropdown
        options: ["split", "full", "symmetric"]
    }

    SettingMeta on mirrored {
        label: "Mirrored"
        description: "Grow both ways from a baseline."
        icon: "flip"
        inputType: SettingMeta.Switch
    }

    SettingMeta on heightScale {
        label: "Height"
        description: "Largest bar height as a share of the screen."
        icon: "height"
        inputType: SettingMeta.Slider
        min: 0.1
        max: 0.8
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on opacity {
        label: "Opacity"
        icon: "opacity"
        inputType: SettingMeta.Slider
        min: 0.1
        max: 1
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on centerGap {
        label: "Centre gap"
        description: "Width of the gap in the split layout."
        icon: "space_bar"
        inputType: SettingMeta.Slider
        min: 0
        max: 0.9
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on rounding {
        label: "Rounding"
        icon: "rounded_corner"
        inputType: SettingMeta.Slider
        min: 0
        max: 3
        step: 0.25
        suffix: "x"
    }

    SettingMeta on spacing {
        label: "Spacing"
        icon: "format_letter_spacing"
        inputType: SettingMeta.Slider
        min: 0
        max: 4
        step: 0.25
        suffix: "x"
    }

    SettingMeta on gradientMode {
        label: "Colours"
        description: "Tritone blends primary, secondary and accent; vertical and horizontal blend two; amplitude colours by loudness."
        icon: "palette"
        inputType: SettingMeta.Dropdown
        options: ["tritone", "vertical", "horizontal", "amplitude"]
    }

    SettingMeta on glow {
        label: "Glow"
        icon: "flare"
        inputType: SettingMeta.Slider
        min: 0
        max: 1
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on sensitivity {
        label: "Sensitivity"
        icon: "tune"
        inputType: SettingMeta.Slider
        min: 0.25
        max: 3
        step: 0.05
        suffix: "x"
    }

    SettingMeta on attackMs {
        label: "Attack"
        description: "How fast bars rise."
        icon: "trending_up"
        inputType: SettingMeta.Slider
        min: 5
        max: 300
        step: 5
        suffix: " ms"
    }

    SettingMeta on decayMs {
        label: "Decay"
        description: "How fast bars fall."
        icon: "trending_down"
        inputType: SettingMeta.Slider
        min: 20
        max: 1000
        step: 10
        suffix: " ms"
    }

    SettingMeta on beatReactivity {
        label: "Beat reactivity"
        description: "How much a detected beat pushes the visualiser."
        icon: "music_note"
        inputType: SettingMeta.Slider
        min: 0
        max: 1
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on idleMode {
        label: "When silent"
        description: "Ambient keeps a gentle motion, fade hides the visualiser, still stops it."
        icon: "bedtime"
        inputType: SettingMeta.Dropdown
        options: ["ambient", "fade", "still"]
    }

    SettingMeta on idleTimeout {
        label: "Silence before idle"
        icon: "timer"
        inputType: SettingMeta.Slider
        min: 0.5
        max: 30
        step: 0.5
        suffix: " s"
    }

    SettingMeta on autoHide {
        label: "Hide behind windows"
        description: "Only show on workspaces without tiled windows (and never over a fullscreen one)."
        icon: "visibility_off"
        inputType: SettingMeta.Switch
    }

    SettingMeta on blur {
        label: "Blur the wallpaper"
        description: "Blur the wallpaper behind the visualiser, like the shell's own one. Image wallpapers only."
        icon: "blur_on"
        inputType: SettingMeta.Switch
    }

    SettingMeta on peakCaps {
        label: "Peak caps (bars)"
        icon: "horizontal_rule"
        inputType: SettingMeta.Switch
    }

    SettingMeta on auroraLayers {
        label: "Aurora layers"
        icon: "layers"
        inputType: SettingMeta.Slider
        min: 2
        max: 4
        step: 1
    }

    SettingMeta on auroraSpeed {
        label: "Aurora speed"
        icon: "speed"
        inputType: SettingMeta.Slider
        min: 0.2
        max: 2.5
        step: 0.05
        suffix: "x"
    }

    SettingMeta on auroraShimmer {
        label: "Aurora shimmer"
        icon: "auto_awesome"
        inputType: SettingMeta.Slider
        min: 0
        max: 1
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on waveLayers {
        label: "Wave layers"
        icon: "waves"
        inputType: SettingMeta.Slider
        min: 1
        max: 3
        step: 1
    }

    SettingMeta on waveFill {
        label: "Wave fill"
        icon: "format_color_fill"
        inputType: SettingMeta.Slider
        min: 0.1
        max: 0.95
        step: 0.05
        displayScale: 100
        suffix: "%"
    }

    SettingMeta on waveCrest {
        label: "Wave crest"
        icon: "show_chart"
        inputType: SettingMeta.Slider
        min: 0.5
        max: 6
        step: 0.25
    }

    SettingMeta on dotSize {
        label: "Dot size"
        icon: "circle"
        inputType: SettingMeta.Slider
        min: 0.4
        max: 2.5
        step: 0.1
        suffix: "x"
    }

    SettingMeta on dotTrails {
        label: "Dot trails"
        icon: "more_vert"
        inputType: SettingMeta.Switch
    }

    SettingMeta on glowSpread {
        label: "Glow spread"
        icon: "blur_on"
        inputType: SettingMeta.Slider
        min: 0.25
        max: 1.5
        step: 0.05
        suffix: "x"
    }

    SettingMeta on glowAllEdges {
        label: "Glow on all edges"
        icon: "border_outer"
        inputType: SettingMeta.Switch
    }
}
