pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Models
import Caelestia.Plugins
import Caelestia.Scheme
import Caelestia.State
import qs.components
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.modules.nexus.common

// Page extension for Nexus > Wallpaper & style. Videos are handled by the shell's normal background
// renderer; GIF/WebP use the desktop-widget overlay; Wallpaper Engine scenes run through
// linux-wallpaperengine and register an external provider so the shell background yields to it.
ColumnLayout {
    id: root

    required property SettingsObject settings

    readonly property string currentName: Wallpapers.currentCommitted ? Wallpapers.currentCommitted.split("/").pop() : ""
    readonly property string engineScene: String(root.settings.live.engineSource ?? "")
    readonly property bool engineActive: WallpaperHooks.externalProvider === "deeadly137/wallfinder"
    property string errorText: ""

    // The shell's wallpaper transitions (background.wallpaperTransition), which it has no Nexus
    // control for. [enum value, label], one per WallpaperTransition value.
    readonly property var transitions: [[WallpaperTransition.ChromaticBloom, "Chromatic bloom"], [WallpaperTransition.ColourDistance, "Colour distance"], [WallpaperTransition.Crossfade, "Crossfade"], [WallpaperTransition.Crosshatch, "Crosshatch"], [WallpaperTransition.Crosswarp, "Crosswarp"], [WallpaperTransition.Directional, "Directional"], [WallpaperTransition.DirectionalWipe, "Directional wipe"], [WallpaperTransition.FadeColour, "Fade colour"], [WallpaperTransition.Glitch, "Glitch"], [WallpaperTransition.GlitchDisplace, "Glitch displace"], [WallpaperTransition.HeatMelt, "Heat melt"], [WallpaperTransition.InkSplash, "Ink splash"], [WallpaperTransition.InkwellDrop, "Inkwell drop"], [WallpaperTransition.Iris, "Iris"], [WallpaperTransition.Morph, "Morph"], [WallpaperTransition.ParametricGlitch, "Parametric glitch"], [WallpaperTransition.Perlin, "Perlin"], [WallpaperTransition.Pixelate, "Pixelate"], [WallpaperTransition.PixelfadeWave, "Pixelfade wave"], [WallpaperTransition.PlasmaFlow, "Plasma flow"], [WallpaperTransition.PolkaDotsCurtain, "Polka dots curtain"], [WallpaperTransition.PuzzleRight, "Puzzle right"], [WallpaperTransition.RandomSquares, "Random squares"], [WallpaperTransition.Smoke, "Smoke"], [WallpaperTransition.SoftWarpFade, "Soft warp fade"], [WallpaperTransition.VoronoiShatter, "Voronoi shatter"], [WallpaperTransition.ZoomBlurPull, "Zoom blur pull"]]

    spacing: Tokens.spacing.extraSmall / 2

    function chooseEngineScene(path: string): void {
        let dir = String(path);
        if (dir.endsWith("/project.json"))
            dir = dir.slice(0, -"/project.json".length);

        if (!CUtils.fileExists(dir + "/project.json")) {
            root.errorText = Tr.tr("That folder does not contain project.json");
            return;
        }

        let preview = "";
        try {
            const project = JSON.parse(CUtils.readFile(dir + "/project.json"));
            if (project && typeof project.preview === "string" && project.preview.length > 0)
                preview = `${dir}/${project.preview}`;
        } catch (e) {
            console.warn("wallfinder: failed to parse project.json", e);
        }

        root.errorText = "";
        root.settings.live.engineSource = dir;

        // Use the scene preview as the wallpaper so the colour scheme and the wallpaper list stay
        // meaningful; the engine surface covers it while it is running.
        if (preview !== "" && CUtils.fileExists(preview))
            Wallpapers.setWallpaper(preview);
    }

    SectionHeader {
        text: Tr.tr("Transition")
    }

    SelectRow {
        first: true
        last: true
        label: Tr.tr("Wallpaper transition")
        subtext: Tr.tr("The animation when the wallpaper changes")
        menuItems: transitionItems.instances
        active: transitionItems.instances.find(item => item.value === GlobalConfig.background.wallpaperTransition) ?? null
        onSelected: item => GlobalConfig.background.wallpaperTransition = item.value

        Variants {
            id: transitionItems

            model: root.transitions

            MenuItem {
                required property var modelData

                text: modelData[1]
                value: modelData[0]
            }
        }
    }

    SectionHeader {
        text: Tr.tr("Live wallpaper")
    }

    RowButton {
        first: true
        icon: "video_file"
        text: Tr.tr("Video or animated image")
        subtext: root.settings.live.source || Tr.tr("None selected")
        trailingIcon: "folder_open"
        onClicked: picker.open()
    }

    ToggleRow {
        last: true
        text: Tr.tr("Play wallpaper")
        subtext: Tr.tr("Pause playback without changing the wallpaper")
        checked: PersistentState.wallpaperPlaying
        onToggled: PersistentState.wallpaperPlaying = checked
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        Layout.leftMargin: Tokens.padding.small
        text: root.currentName ? Tr.tr("Current wallpaper: %1").arg(root.currentName) : Tr.tr("Using the default wallpaper")
        color: Colours.palette.outline
        font: Tokens.font.label.small
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }

    SectionHeader {
        Layout.topMargin: Tokens.spacing.small
        text: Tr.tr("Wallpaper Engine")
    }

    RowButton {
        first: true
        icon: "movie_filter"
        text: Tr.tr("Scene")
        subtext: root.engineScene ? root.engineScene.split("/").pop() : Tr.tr("None selected")
        trailingIcon: "folder_open"
        onClicked: enginePicker.open()
    }

    ToggleRow {
        last: root.engineScene === ""
        text: Tr.tr("Mute engine audio")
        subtext: Tr.tr("Start linux-wallpaperengine with --silent")
        checked: root.settings.live.engineSilent ?? false
        onToggled: root.settings.live.engineSilent = checked
    }

    RowButton {
        last: true
        visible: root.engineScene !== ""
        icon: "close"
        text: Tr.tr("Clear scene")
        onClicked: {
            root.errorText = "";
            root.settings.live.engineSource = "";
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        Layout.leftMargin: Tokens.padding.small
        visible: root.errorText !== "" || root.engineScene !== ""
        text: root.errorText !== "" ? root.errorText : (root.engineActive ? Tr.tr("The engine is drawing the wallpaper on every monitor.") : Tr.tr("The scene starts once linux-wallpaperengine is available."))
        color: root.errorText !== "" ? Colours.palette.error : Colours.palette.outline
        font: Tokens.font.label.small
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }

    FileDialog {
        id: picker

        title: Tr.tr("Choose a live wallpaper")
        filters: FileSystemModel.Files
        nameFilters: ["*.mp4", "*.m4v", "*.webm", "*.mkv", "*.mov", "*.avi", "*.gif", "*.webp"]
        onAccepted: path => {
            root.settings.live.source = path;
            Wallpapers.setWallpaper(path);
        }
    }

    FileDialog {
        id: enginePicker

        title: Tr.tr("Choose a Wallpaper Engine project")
        filters: FileSystemModel.Files
        nameFilters: ["*.json"]
        onAccepted: path => root.chooseEngineScene(path)
    }
}
