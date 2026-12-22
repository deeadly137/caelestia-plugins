pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services
import deeadly137.wallfinder

// Wallhaven browser shown as a sub-page of Nexus > Wallpaper & style.
Item {
    id: root

    required property SettingsObject settings

    property var selected: null
    property int selectedIndex: -1

    readonly property string selectionId: root.selected ? String(root.selected.id ?? "") : ""

    // Sorting chips: [setting value, label]. Relevance only applies to a search.
    readonly property var sortOptions: [["toplist", "Toplist"], ["date_added", "Latest"], ["views", "Most viewed"], ["favorites", "Favourites"], ["relevance", "Relevance"], ["random", "Random"]]
    readonly property var rangeOptions: [["1d", "Day"], ["3d", "3 days"], ["1w", "Week"], ["1M", "Month"], ["3M", "3 months"], ["6M", "6 months"], ["1y", "Year"]]
    readonly property string activeSorting: service.effectiveSorting(searchField.text.trim(), false)

    function selectAt(index): void {
        if (index < 0 || index >= service.results.length)
            return;
        root.selected = service.results[index];
        root.selectedIndex = index;
    }

    function clearSelection(): void {
        root.selected = null;
        root.selectedIndex = -1;
    }

    function runSearch(): void {
        root.clearSelection();
        service.search(searchField.text);
    }

    function setSorting(value): void {
        root.settings.wallhaven.sorting = value;
        Qt.callLater(root.runSearch);
    }

    function setRange(value): void {
        root.settings.wallhaven.topRange = value;
        Qt.callLater(root.runSearch);
    }

    implicitHeight: layout.implicitHeight

    // Browse the toplist (or the chosen sorting) as soon as the page opens
    Component.onCompleted: Qt.callLater(root.runSearch)

    WallhavenService {
        id: service

        settings: root.settings
    }

    Connections {
        function onDownloaded(path, applied): void {
            Toaster.toast(applied ? "Wallpaper set" : "Wallpaper saved", String(path).split("/").pop(), applied ? "image" : "download_done");
        }

        function onAlreadySaved(path, applied): void {
            Toaster.toast(applied ? "Wallpaper set" : "Already saved", String(path).split("/").pop(), applied ? "image" : "check_circle");
        }

        function onDownloadFailed(message): void {
            Toaster.toast("Wallhaven download failed", message, "error");
        }

        target: service
    }

    ColumnLayout {
        id: layout

        width: parent.width
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledTextField {
                id: searchField

                Layout.fillWidth: true
                placeholderText: "Search Wallhaven, or press Enter to browse..."
                leadingIcon: "search"
                onAccepted: root.runSearch()
            }

            CircularIndicator {
                implicitSize: 22
                visible: service.loading
            }

            IconButton {
                icon: "shuffle"
                type: IconButton.Tonal
                onClicked: {
                    root.clearSelection();
                    service.search(searchField.text, {
                        "random": true
                    });
                }
            }

            IconButton {
                icon: "search"
                type: IconButton.Tonal
                onClicked: root.runSearch()
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: root.sortOptions

                TextButton {
                    required property var modelData

                    type: TextButton.Tonal
                    isToggle: true
                    checked: root.activeSorting === modelData[0]
                    disabled: modelData[0] === "relevance" && searchField.text.trim() === ""
                    text: modelData[1]
                    onClicked: root.setSorting(modelData[0])
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: root.activeSorting === "toplist"
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: root.rangeOptions

                TextButton {
                    required property var modelData

                    type: TextButton.Text
                    isToggle: true
                    checked: service.topRange === modelData[0]
                    text: modelData[1]
                    onClicked: root.setRange(modelData[0])
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: {
                    if (service.loading)
                        return "Searching...";
                    if (service.error !== "")
                        return service.error;
                    if (service.page === 0)
                        return "Loading...";
                    if (service.results.length === 0)
                        return "No wallpapers found";
                    return `${service.results.length} wallpapers (page ${service.page} of ${service.lastPage})`;
                }
                color: service.error !== "" ? Colours.palette.error : Colours.palette.onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }

            TextButton {
                text: "Load more"
                visible: service.page > 0 && service.page < service.lastPage && !service.loading
                onClicked: service.searchNext()
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: service.wantsApiKey
            text: "Sketchy and NSFW results need an API key. Add one in the plugin settings."
            color: Colours.palette.error
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        GridView {
            id: grid

            Layout.fillWidth: true
            implicitHeight: 420
            visible: service.results.length > 0
            clip: true

            cellWidth: Math.max(120, Math.floor(width / 4))
            cellHeight: Math.floor(cellWidth * 0.62)

            model: service.results
            cacheBuffer: 1000

            StyledScrollBar.vertical: StyledScrollBar {
                flickable: grid
            }

            delegate: Item {
                required property var modelData
                required property int index

                width: grid.cellWidth
                height: grid.cellHeight

                StateLayer {
                    anchors.fill: parent
                    anchors.margins: Tokens.spacing.extraSmall / 2
                    radius: Tokens.rounding.medium
                    onClicked: root.selectAt(index)

                    ClipRect {
                        anchors.fill: parent
                        radius: Tokens.rounding.medium

                        Image {
                            anchors.fill: parent
                            source: modelData.thumbs?.large || modelData.thumbs?.small || ""
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                        }
                    }

                    StyledRect {
                        anchors.fill: parent
                        radius: Tokens.rounding.medium
                        color: "transparent"
                        border.width: root.selectedIndex === index ? 2 : 0
                        border.color: Colours.palette.primary
                    }
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            visible: root.selected !== null
            implicitHeight: detail.implicitHeight + Tokens.padding.medium * 2
            color: Colours.tPalette.surfaceContainer
            radius: Tokens.rounding.large

            ColumnLayout {
                id: detail

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        text: (root.selected?.resolution ?? "") + (service.isSaved(root.selected) ? " · saved" : "")
                        font: Tokens.font.title.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: {
                            const parts = [];
                            if (root.selected?.category)
                                parts.push(root.selected.category);
                            if (root.selected?.purity)
                                parts.push(root.selected.purity);
                            if (root.selected?.file_size)
                                parts.push(`${Math.round(root.selected.file_size / 1024 / 1024 * 10) / 10} MiB`);
                            return parts.join(" · ");
                        }
                        color: Colours.palette.onSurfaceVariant
                        font: Tokens.font.body.small
                    }

                    IconButton {
                        icon: "open_in_new"
                        onClicked: Qt.openUrlExternally(root.selected?.url || `https://wallhaven.cc/w/${root.selectionId}`)
                    }

                    IconButton {
                        icon: "close"
                        onClicked: root.clearSelection()
                    }
                }

                ClipRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 220
                    radius: Tokens.rounding.medium

                    Image {
                        anchors.fill: parent
                        source: root.selected?.path ?? ""
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        text: service.downloadError !== "" ? service.downloadError : `wallhaven.cc/w/${root.selectionId}`
                        color: service.downloadError !== "" ? Colours.palette.error : Colours.palette.onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    TextButton {
                        type: TextButton.Tonal
                        text: service.isSaved(root.selected) ? "Saved" : "Save"
                        disabled: service.downloading || service.isSaved(root.selected)
                        onClicked: service.download(root.selected, false)
                    }

                    TextButton {
                        text: service.downloading && service.downloadId === root.selectionId ? "Downloading..." : "Set as wallpaper"
                        disabled: service.downloading
                        onClicked: service.download(root.selected, true)
                    }
                }
            }
        }
    }
}
