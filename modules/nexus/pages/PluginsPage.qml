pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Components
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property InstallDialog installDialog: InstallDialog {
        parent: root.Window.contentItem
    }

    readonly property var installedPlugins: Array.from(Plugins.plugins).map(installedCard)
    readonly property var installedIds: installedPlugins.map(plugin => plugin.id)
    readonly property var updates: installedPlugins.filter(plugin => plugin.update).map(plugin => plugin.update)
    readonly property var storePlugins: Array.from(PluginList.plugins).filter(plugin => installedIds.indexOf(plugin.id) === -1).map(plugin => Object.assign({}, plugin, {
            key: `store:${plugin.listedId || plugin.id}`,
            installed: false
        }))

    // Search and category apply to both sections; the installed filter only to Installed
    property string query
    property string category: "all"
    readonly property var queryTerms: root.query.toLowerCase().split(/\s+/).filter(term => term.length > 0)
    readonly property bool filtering: root.queryTerms.length > 0 || root.category !== "all"
    readonly property var shownInstalled: root.sorted(root.installedPlugins.filter(entry => root.matches(entry) && root.installedFilterAccepts(entry)))
    readonly property var shownStore: root.sorted(root.storePlugins.filter(entry => root.matches(entry)))

    // Only categories something belongs to get a chip; the counts follow the search
    readonly property var categoryChips: {
        const all = root.installedPlugins.concat(root.storePlugins);
        const found = all.filter(entry => root.matchesQuery(entry));
        const chips = [
            {
                id: "all",
                label: qsTr("All"),
                icon: "grid_view",
                count: found.length
            }
        ];
        for (const category of PluginList.categories) {
            if (all.some(entry => root.categoriesOf(entry).includes(category.id)))
                chips.push(Object.assign({
                    count: found.filter(entry => root.categoriesOf(entry).includes(category.id)).length
                }, category));
        }
        return chips;
    }

    readonly property var installedFilterChips: [
        {
            id: "all",
            label: qsTr("All"),
            count: root.installedPlugins.length
        },
        {
            id: "enabled",
            label: qsTr("Enabled"),
            count: root.installedPlugins.filter(entry => entry.enabled).length
        },
        {
            id: "disabled",
            label: qsTr("Disabled"),
            count: root.installedPlugins.filter(entry => !entry.enabled).length
        },
        {
            id: "updates",
            label: qsTr("Updates"),
            count: root.updates.length
        }
    ]

    readonly property var featuredPlugins: Array.from(PluginList.featured).map(id => root.installedPlugins.find(entry => entry.id === id) ?? root.storePlugins.find(entry => entry.listedId === id)).filter(entry => !!entry)

    function openPlugin(plugin): void {
        nState.selectedPluginDir = plugin.dir;
        nState.openSubPage(1);
    }

    function install(entry): void {
        root.installDialog.ask(qsTr("Are you sure you want to install %1?").arg(entry.name), () => Plugins.installPlugin(entry.repo, entry.path ?? "", entry.id));
    }

    // Tapping a tag searches for it
    function searchFor(text: string): void {
        searchField.text = text;
        root.category = "all";
        root.flickable.contentY = -root.flickable.topMargin;
    }

    function clearFilters(): void {
        searchField.text = "";
        root.category = "all";
        PluginList.installedFilter = "all";
    }

    function categoriesOf(entry): var {
        const list = Array.from(entry?.categories ?? []);
        return list.length > 0 ? list : ["other"];
    }

    function matches(entry): bool {
        if (root.category !== "all" && !root.categoriesOf(entry).includes(root.category))
            return false;
        return root.matchesQuery(entry);
    }

    function matchesQuery(entry): bool {
        if (root.queryTerms.length === 0)
            return true;
        const haystack = [entry.name, entry.id, entry.author, entry.description, ...Array.from(entry.tags ?? []), ...root.categoriesOf(entry).map(id => PluginList.categoryInfo(id).label)].join(" ").toLowerCase();
        return root.queryTerms.every(term => haystack.includes(term));
    }

    function indexOrder(entry): int {
        if (entry.order !== undefined)
            return entry.order;
        return Array.from(PluginList.plugins).find(listed => listed.listedId === entry.id)?.order ?? -1;
    }

    function sorted(list): var {
        const out = list.slice();
        const byName = (a, b) => String(a.name).localeCompare(String(b.name));
        switch (PluginList.sortMode) {
        case "name":
            return out.sort(byName);
        case "author":
            return out.sort((a, b) => String(a.author).localeCompare(String(b.author)) || byName(a, b));
        case "newest":
            return out.sort((a, b) => root.indexOrder(b) - root.indexOrder(a));
        default:
            return out;
        }
    }

    function installedFilterAccepts(entry): bool {
        switch (PluginList.installedFilter) {
        case "enabled":
            return entry.enabled;
        case "disabled":
            return !entry.enabled;
        case "updates":
            return !!entry.update;
        default:
            return true;
        }
    }

    function installedCard(plugin) {
        const banner = plugin.bannerSource ?? "";
        const logo = plugin.logoSource ?? "";
        const name = plugin.displayName || plugin.name || plugin.dir.slice(plugin.dir.lastIndexOf("/") + 1);

        return {
            key: `installed:${plugin.dir}`,
            dir: plugin.dir,
            id: plugin.id,
            name: name,
            author: plugin.author || qsTr("Unknown"),
            description: plugin.description ?? "",
            icon: plugin.icon || "extension",
            version: plugin.version ?? "",
            tags: Array.from(plugin.tags ?? []),
            categories: PluginList.categoriesFor(plugin.categories, Array.from(plugin.entryPoints ?? []).map(entryPoint => EntryPointType.toString(entryPoint.type))),
            enabled: plugin.enabled,
            banner: banner,
            logo: logo,
            image: banner,
            valid: plugin.valid,
            error: plugin.error ?? "",
            update: PluginList.updateFor(plugin),
            installed: true
        };
    }

    title: qsTr("Plugins")
    maxWidth: Tokens.sizes.nexus.maxContentWidth * 2
    horizontalPadding: Tokens.padding.extraLarge

    // The list is fetched once per session; refresh it when it is older than 10 minutes so updates
    // published meanwhile are offered.
    Component.onCompleted: PluginList.refreshIfStale(10 * 60 * 1000)

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Connections {
            function onBatchFinished(installed: int, failures: var): void {
                // Automatic updates are announced by the PluginUpdates daemon
                if (PluginList.batchAutomatic)
                    return;
                if (failures.length > 0)
                    Toaster.toast(PluginList.batchUpdates ? qsTr("Some plugins failed to update") : qsTr("Some plugins failed to install"), failures.join("\n"), "error");
                else if (PluginList.batchUpdates)
                    Toaster.toast(qsTr("Plugins updated"), qsTr("%n plugin(s) updated", "", installed), "update");
                else
                    Toaster.toast(qsTr("Plugins installed"), qsTr("%n plugin(s) installed - enable them in the list above", "", installed), "extension");
            }

            target: PluginList
        }

        Connections {
            function onInstallFinished(pluginId, success, message, update): void {
                // An Update all batch reports once, when it is done
                if (PluginList.batchInstalling)
                    return;

                if (!success) {
                    Toaster.toast(update ? qsTr("Plugin update failed") : qsTr("Plugin installation failed"), message, "error");
                    return;
                }

                if (update) {
                    Toaster.toast(qsTr("Plugin updated"), pluginId, "update");
                    return;
                }

                const plugin = Array.from(Plugins.plugins).find(p => p.id === pluginId);

                // Installed plugins start disabled, since enabling one runs its QML
                const toastMessage = plugin && !plugin.enabled ? qsTr("%1 - enable it to use it").arg(pluginId) : pluginId;
                Toaster.toast(qsTr("Plugin installed"), toastMessage, "extension");

                if (plugin)
                    root.openPlugin(plugin);
            }

            target: Plugins
        }

        // // Empty state
        // StyledText {
        //     Layout.topMargin: Tokens.spacing.large
        //     Layout.alignment: Qt.AlignHCenter
        //     visible: root.allPlugins.length === 0
        //     text: qsTr("No plugins found in %1").arg("~/.config/caelestia/plugins")
        //     color: Colours.palette.outline
        //     font: Tokens.font.body.medium
        // }

        // Search, sort and categories
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spacing.small
            spacing: Tokens.spacing.small

            SearchBar {
                id: searchField

                Layout.fillWidth: true
                placeholderText: qsTr("Search plugins, authors or tags")
                onTextChanged: root.query = text
            }

            SplitButton {
                id: sortButton

                type: SplitButton.Tonal
                menuItems: [
                    MenuItem {
                        text: qsTr("Index order")
                        icon: "sort"
                        value: "default"
                    },
                    MenuItem {
                        text: qsTr("Name")
                        icon: "sort_by_alpha"
                        value: "name"
                    },
                    MenuItem {
                        text: qsTr("Author")
                        icon: "person"
                        value: "author"
                    },
                    MenuItem {
                        text: qsTr("Newest")
                        icon: "schedule"
                        value: "newest"
                    }
                ]
                active: sortButton.menuItems.find(item => item.value === PluginList.sortMode) ?? null
                stateLayer.onClicked: sortButton.expanded = !sortButton.expanded
                menu.onItemSelected: item => PluginList.sortMode = item.value
            }
        }

        Flow {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spacing.small
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: root.categoryChips

                FilterChip {
                    required property var modelData

                    icon: modelData.icon
                    text: modelData.label
                    count: modelData.count
                    dimmed: modelData.count === 0 && !selected
                    selected: root.category === modelData.id
                    onClicked: root.category = modelData.id
                }
            }
        }

        // Installed
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.large

            SectionHeader {
                Layout.fillWidth: true
                first: true
                text: qsTr("Installed plugins")
                color: Colours.palette.onSurface
                font: Tokens.font.title.medium
            }

            StyledText {
                text: qsTr("Update automatically")
                color: Colours.palette.onSurfaceVariant
                font: Tokens.font.body.small
            }

            StyledSwitch {
                checked: Plugins.autoUpdate
                onToggled: Plugins.autoUpdate = checked
            }

            TextButton {
                visible: root.updates.length > 0
                isRound: true
                text: PluginList.batchInstalling ? qsTr("Updating %1/%2").arg(Math.min(PluginList.installDone + 1, PluginList.installTotal)).arg(PluginList.installTotal) : qsTr("Update all (%1)").arg(root.updates.length)
                disabled: Plugins.installing || PluginList.batchInstalling
                onClicked: PluginList.updateAll(root.updates)
            }
        }

        Flow {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            Layout.bottomMargin: Tokens.spacing.small
            visible: root.installedPlugins.length > 0
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: root.installedFilterChips

                FilterChip {
                    required property var modelData

                    visible: modelData.id !== "updates" || modelData.count > 0
                    text: modelData.label
                    count: modelData.count
                    selected: PluginList.installedFilter === modelData.id
                    onClicked: PluginList.installedFilter = modelData.id
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: root.installedPlugins.length === 0 || root.shownInstalled.length === 0
            text: root.installedPlugins.length === 0 ? qsTr("No plugins installed.") : qsTr("No installed plugins match.")
            color: Colours.palette.outline
            font: Tokens.font.body.medium
        }

        PluginGrid {
            plugins: root.shownInstalled
        }

        // Store
        SectionHeader {
            text: qsTr("Browse plugins")
            color: Colours.palette.onSurface
            font: Tokens.font.title.medium
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: PluginList.loading
            text: qsTr("Loading plugins...")
            color: Colours.palette.outline
            font: Tokens.font.body.medium
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: PluginList.error.length > 0
            text: PluginList.fromCache ? qsTr("Offline (%1) - showing the list from %2").arg(PluginList.error).arg(new Date(PluginList.fetchedAt).toLocaleString(Qt.locale(), Locale.ShortFormat)) : qsTr("Could not load plugin list: %1").arg(PluginList.error)
            color: Colours.palette.error
            font: Tokens.font.body.medium
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: !PluginList.loading && PluginList.error.length === 0 && root.storePlugins.length === 0
            text: qsTr("No plugins available.")
            color: Colours.palette.outline
            font: Tokens.font.body.medium
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: Plugins.installError.length > 0
            text: qsTr("Installation failed: %1").arg(Plugins.installError)
            color: Colours.palette.error
            font: Tokens.font.body.medium
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }

        FeaturedCarousel {
            Layout.topMargin: Tokens.spacing.small
            Layout.bottomMargin: Tokens.spacing.large
            visible: !root.filtering && root.featuredPlugins.length > 0
            entries: root.featuredPlugins
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: root.storePlugins.length > 0 && root.shownStore.length === 0
            spacing: Tokens.spacing.medium

            StyledText {
                Layout.fillWidth: true
                text: root.query.length > 0 ? qsTr("No plugins match “%1”.").arg(root.query) : qsTr("No plugins to install in this category.")
                color: Colours.palette.outline
                font: Tokens.font.body.medium
                wrapMode: Text.WordWrap
            }

            TextButton {
                isRound: true
                type: TextButton.Tonal
                text: qsTr("Clear filters")
                onClicked: root.clearFilters()
            }
        }

        PluginGrid {
            plugins: root.shownStore
        }

        // Repeater {
        //     model: root.enabledList

        //     NavRow {
        //         required property PluginManifest modelData
        //         required property int index

        //         first: index === 0
        //         last: index === root.enabledList.length - 1
        //         icon: modelData.icon || "extension"
        //         label: modelData.name
        //         status: qsTr("%1 · v%2").arg(modelData.author).arg(modelData.version)
        //         onClicked: root.openPlugin(modelData)
        //     }
        // }

        // // Available
        // SectionHeader {
        //     visible: root.availableList.length
        //     text: qsTr("Available")
        // }

        // Repeater {
        //     model: root.availableList

        //     NavRow {
        //         required property PluginManifest modelData
        //         required property int index

        //         first: index === 0
        //         last: index === root.availableList.length - 1
        //         icon: "extension_off"
        //         label: modelData.name
        //         status: qsTr("%1 · v%2").arg(modelData.author).arg(modelData.version)
        //         onClicked: root.openPlugin(modelData)
        //     }
        // }

        // // Issues
        // SectionHeader {
        //     visible: root.issueList.length
        //     text: qsTr("Issues")
        // }

        // Repeater {
        //     model: root.issueList

        //     InfoRow {
        //         required property PluginManifest modelData
        //         required property int index

        //         first: index === 0
        //         last: index === root.issueList.length - 1
        //         icon: "error"
        //         iconColour: Colours.palette.error
        //         label: modelData.name || modelData.dir
        //         subtext: modelData.error
        //     }
        // }
    }

    component PluginGrid: LazyGridView {
        id: grid

        property alias plugins: model.values

        Layout.fillWidth: true
        implicitHeight: contentHeight

        cellWidth: 300 // Minimum cell width, elements stretch to fill complete view width
        fillWidth: true
        rowSpacing: Tokens.spacing.large
        columnSpacing: Tokens.spacing.large
        estimatedItemHeight: 426 // Height per plugin card with default tokens and 2 line description, at nexus initial size

        asynchronous: true
        cacheBuffer: 400
        readyDelay: 1

        // Expressive default spatial spring params
        stiffness: 380
        damping: 0.8

        removeDuration: Tokens.anim.durations.expressiveDefaultEffects

        useCustomViewport: true
        viewport: {
            tWatcher.transform; // mapToItem is not reactive so use this to trigger updates
            return Qt.rect(0, root.flickable.contentY - mapToItem(root.flickable.contentItem, 0, 0).y, width, root.flickable.height);
        }

        // Rows are matched by `key`, so a plugin whose data changes (metadata arriving, an update
        // or compatibility flag) keeps its card and gets the new data in place. Compared by
        // content, it was removed and re-inserted, replaying the enter animation on every list
        // refresh.
        model: ScriptModel {
            id: model

            objectProp: "key"
        }

        delegate: PluginCard {}

        // Frame animation to trigger move/resize springs
        FrameAnimation {
            running: grid.animating
            onTriggered: grid.step(frameTime)
        }

        TransformWatcher {
            id: tWatcher

            a: root.flickable.contentItem
            b: grid
        }
    }

    component FilterChip: StyledRect {
        id: chip

        property string icon
        property string text
        property int count: -1
        property bool selected
        // Nothing matches the search here
        property bool dimmed

        signal clicked

        implicitWidth: chipRow.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: chipRow.implicitHeight + Tokens.padding.extraSmall * 2
        radius: Tokens.rounding.full
        color: chip.selected ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainer

        StateLayer {
            color: chip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
            onClicked: chip.clicked()
        }

        RowLayout {
            id: chipRow

            anchors.centerIn: parent
            spacing: Tokens.spacing.extraSmall
            opacity: chip.dimmed ? 0.4 : 1

            MaterialIcon {
                visible: chip.icon.length > 0
                text: chip.icon
                color: chip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                fontStyle: Tokens.font.icon.small
                fill: chip.selected ? 1 : 0
            }

            StyledText {
                text: chip.text
                color: chip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                font: Tokens.font.label.medium
            }

            StyledText {
                visible: chip.count >= 0
                text: chip.count
                color: chip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.outline
                font: Tokens.font.label.small
                opacity: 0.8
            }
        }

        Behavior on color {
            CAnim {}
        }
    }

    // A few index picks (`featured` in index.json) as wide banners, one at a time
    component FeaturedCarousel: ColumnLayout {
        id: carousel

        property var entries: []
        property int current: 0

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        onEntriesChanged: carousel.current = Math.min(carousel.current, Math.max(0, carousel.entries.length - 1))

        ClipRect {
            id: frame

            Layout.fillWidth: true
            implicitHeight: Math.round(width * 0.36)
            radius: Tokens.rounding.extraLarge
            color: Colours.layer(Colours.palette.surfaceContainerHighest, 2)

            ListView {
                id: slides

                anchors.fill: parent
                orientation: ListView.Horizontal
                interactive: false
                model: carousel.entries
                currentIndex: carousel.current
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: 0
                preferredHighlightEnd: width
                highlightMoveDuration: Tokens.anim.durations.large
                highlightMoveVelocity: -1

                delegate: Item {
                    id: slide

                    required property var modelData

                    width: slides.width
                    height: slides.height

                    Image {
                        anchors.fill: parent
                        source: slide.modelData.banner ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    // Keeps the text readable over any banner
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal

                            GradientStop {
                                position: 0
                                color: Qt.alpha(Colours.palette.surface, 0.94)
                            }
                            GradientStop {
                                position: 0.45
                                color: Qt.alpha(Colours.palette.surface, 0.7)
                            }
                            GradientStop {
                                position: 0.8
                                color: Qt.alpha(Colours.palette.surface, 0)
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Tokens.padding.extraLarge * 1.5
                        width: parent.width * 0.42
                        spacing: Tokens.spacing.small

                        StyledRect {
                            implicitWidth: featuredRow.implicitWidth + Tokens.padding.medium * 2
                            implicitHeight: featuredRow.implicitHeight + Tokens.padding.extraSmall * 2
                            radius: Tokens.rounding.full
                            color: Colours.palette.primaryContainer

                            RowLayout {
                                id: featuredRow

                                anchors.centerIn: parent
                                spacing: Tokens.spacing.extraSmall

                                MaterialIcon {
                                    text: "star"
                                    fill: 1
                                    color: Colours.palette.onPrimaryContainer
                                    fontStyle: Tokens.font.icon.small
                                }

                                StyledText {
                                    text: qsTr("Featured")
                                    color: Colours.palette.onPrimaryContainer
                                    font: Tokens.font.label.medium
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: slide.modelData.name
                            font: Tokens.font.headline.small
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: slide.modelData.description ?? ""
                            color: Colours.palette.onSurfaceVariant
                            font: Tokens.font.body.medium
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }

                        TextButton {
                            readonly property bool installingThis: Plugins.installingPlugin === slide.modelData.id

                            Layout.topMargin: Tokens.spacing.small
                            isRound: true
                            text: slide.modelData.installed ? qsTr("Open") : installingThis ? qsTr("Installing…") : qsTr("Install")
                            disabled: !slide.modelData.installed && (Plugins.installing || (slide.modelData.compatibility ?? "").length > 0 || !(slide.modelData.repo ?? ""))
                            onClicked: slide.modelData.installed ? root.openPlugin(slide.modelData) : root.install(slide.modelData)
                        }
                    }
                }
            }

            HoverHandler {
                id: carouselHover
            }

            IconButton {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.small
                visible: carousel.entries.length > 1 && carouselHover.hovered
                type: IconButton.Tonal
                icon: "chevron_left"
                onClicked: carousel.current = (carousel.current - 1 + carousel.entries.length) % carousel.entries.length
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: Tokens.padding.small
                visible: carousel.entries.length > 1 && carouselHover.hovered
                type: IconButton.Tonal
                icon: "chevron_right"
                onClicked: carousel.current = (carousel.current + 1) % carousel.entries.length
            }
        }

        Row {
            Layout.alignment: Qt.AlignHCenter
            visible: carousel.entries.length > 1
            spacing: Tokens.spacing.small

            Repeater {
                model: carousel.entries.length

                StyledRect {
                    id: dot

                    required property int index

                    implicitWidth: dot.index === carousel.current ? 20 : 8
                    implicitHeight: 8
                    radius: Tokens.rounding.full
                    color: dot.index === carousel.current ? Colours.palette.primary : Colours.palette.outlineVariant

                    StateLayer {
                        onClicked: carousel.current = dot.index
                    }

                    Behavior on implicitWidth {
                        Anim {}
                    }
                }
            }
        }

        // Moves on by itself unless the pointer is over it
        Timer {
            interval: 7000
            repeat: true
            running: carousel.visible && !carouselHover.hovered && carousel.entries.length > 1
            onTriggered: carousel.current = (carousel.current + 1) % carousel.entries.length
        }
    }

    component PluginCard: StyledRect {
        id: plugin

        required property int index
        required property var modelData

        // TODO: it won't have the installed property, it would be more like checking instanceof PluginManifest vs another type
        readonly property bool isInstalled: modelData.installed ?? false

        color: Colours.tPalette.surfaceContainer
        radius: Tokens.rounding.extraLarge

        implicitHeight: heroWrapper.implicitHeight + detailLayout.implicitHeight + detailLayout.anchors.topMargin + detailLayout.anchors.margins

        // New cards grow in and removed ones shrink out; the grid only flags the state
        opacity: LazyGridView.adding || LazyGridView.removing ? 0 : 1
        scale: LazyGridView.adding || LazyGridView.removing ? 0.8 : 1

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on scale {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        ClipRect {
            id: heroWrapper

            anchors.left: parent.left
            anchors.right: parent.right
            implicitHeight: width * 9 / 16

            color: Colours.layer(Colours.palette.surfaceContainerHighest, 2)
            radius: Tokens.rounding.extraLarge

            MaterialIcon {
                anchors.centerIn: parent
                text: "image"
                color: Colours.palette.outline
                fontStyle: Tokens.font.icon.extraLarge
                opacity: 1 - heroImage.opacity
            }

            Image {
                id: heroImage

                anchors.fill: parent
                source: plugin.modelData.banner ?? plugin.modelData.image ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                retainWhileLoading: true
                opacity: status === Image.Ready ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            StyledRect {
                id: logoBadge

                readonly property real badgeSize: Math.round(Tokens.font.icon.large.pointSize * 3.2)

                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: Tokens.padding.large
                implicitWidth: badgeSize
                implicitHeight: badgeSize
                radius: Tokens.rounding.large
                color: Colours.tPalette.surfaceContainerHigh

                Image {
                    id: logoImage

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.small
                    source: plugin.modelData.logo ?? ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    mipmap: true
                    visible: source !== "" && status === Image.Ready
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !logoImage.visible
                    text: plugin.modelData.icon || "extension" // manifests report "" for a missing icon
                    color: Colours.palette.primary
                    fontStyle: Tokens.font.icon.medium
                }
            }

            // Invalid manifests and contested ids are still listed, so the shell does not silently
            // drop a plugin the user installed; say why it will not load.
            StyledRect {
                visible: !(plugin.modelData.valid ?? true)
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.padding.large
                implicitWidth: invalidRow.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: invalidRow.implicitHeight + Tokens.padding.extraSmall * 2
                radius: Tokens.rounding.full
                color: Colours.palette.errorContainer

                RowLayout {
                    id: invalidRow

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        text: "error"
                        color: Colours.palette.onErrorContainer
                        fontStyle: Tokens.font.icon.small
                    }

                    StyledText {
                        text: qsTr("Invalid")
                        color: Colours.palette.onErrorContainer
                        font: Tokens.font.label.small
                    }
                }
            }
        }

        ColumnLayout {
            id: detailLayout

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: heroWrapper.bottom
            anchors.bottom: parent.bottom
            anchors.margins: Tokens.padding.large
            anchors.topMargin: Tokens.spacing.medium

            spacing: Tokens.spacing.extraSmall

            StyledText {
                Layout.fillWidth: true
                text: plugin.modelData.name
                font: Tokens.font.title.builders.medium.width(110).build()
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }

            StyledText {
                Layout.topMargin: -parent.spacing / 2
                Layout.fillWidth: true
                text: qsTr("By %1").arg(plugin.modelData.author)
                color: Colours.palette.outline
                font: Tokens.font.body.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }

            StyledText {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.extraSmall
                visible: !(plugin.modelData.valid ?? true)
                text: plugin.modelData.error || qsTr("Invalid manifest")
                color: Colours.palette.error
                font: Tokens.font.body.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            // Checked before downloading: the same rules the shell would reject the plugin with
            StyledText {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.extraSmall
                visible: !plugin.isInstalled && (plugin.modelData.compatibility ?? "").length > 0
                text: qsTr("Cannot be installed: %1").arg(plugin.modelData.compatibility ?? "")
                color: Colours.palette.error
                font: Tokens.font.body.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            StyledText {
                Layout.topMargin: Tokens.spacing.extraSmall
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: plugin.modelData.description
                color: Colours.palette.onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }

            Flow {
                Layout.topMargin: Tokens.spacing.small
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                Repeater {
                    model: plugin.modelData.tags

                    StyledRect {
                        id: tag

                        required property string modelData

                        color: Colours.palette.tertiaryContainer
                        radius: Tokens.rounding.full

                        implicitWidth: tagText.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: tagText.implicitHeight + Tokens.padding.extraSmall * 2

                        StateLayer {
                            color: Colours.palette.onTertiaryContainer
                            onClicked: root.searchFor(tag.modelData)
                        }

                        StyledText {
                            id: tagText

                            anchors.centerIn: parent
                            text: parent.modelData
                            color: Colours.palette.onTertiaryContainer
                            font: Tokens.font.label.small
                        }
                    }
                }
            }

            // A newer version in the index. Updating keeps settings and the enabled state.
            Loader {
                Layout.topMargin: Tokens.spacing.medium
                Layout.fillWidth: true

                active: plugin.isInstalled && !!plugin.modelData.update
                visible: active

                sourceComponent: TextButton {
                    readonly property bool updatingThis: Plugins.installingPlugin === plugin.modelData.id

                    isRound: true
                    text: updatingThis ? qsTr("Updating…") : qsTr("Update to %1").arg(plugin.modelData.update?.version ?? "")
                    disabled: Plugins.installing || PluginList.batchInstalling
                    font: Tokens.font.body.builders.small.width(110).build()
                    onClicked: Plugins.updatePlugin(plugin.modelData.update.repo, plugin.modelData.update.path ?? "", plugin.modelData.id)
                }
            }

            Loader {
                Layout.topMargin: Tokens.spacing.medium
                Layout.fillWidth: true

                active: !plugin.isInstalled
                visible: active

                sourceComponent: ButtonRow {
                    spacing: Tokens.spacing.extraSmall

                    TextButton {
                        readonly property bool installingThis: Plugins.installingPlugin === plugin.modelData.id

                        isRound: true
                        shapeMorph: true
                        fillWidth: true
                        text: installingThis ? qsTr("Cancel") : qsTr("Install")
                        disabled: (Plugins.installing && !installingThis) || !(plugin.modelData.repo ?? "") || (!installingThis && (plugin.modelData.compatibility ?? "").length > 0)
                        font: Tokens.font.body.builders.small.width(110).build()
                        onClicked: {
                            if (installingThis) {
                                Plugins.cancelInstall();
                                return;
                            }

                            root.install(plugin.modelData);
                        }
                    }

                    IconButton {
                        isRound: true
                        shapeMorph: true
                        icon: "home"
                        type: IconButton.Tonal
                        implicitWidth: implicitHeight + Tokens.padding.small * 2
                        onClicked: Qt.openUrlExternally(plugin.modelData.repo)
                    }
                }
            }
        }

        HoverHandler {
            cursorShape: plugin.isInstalled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        TapHandler {
            enabled: plugin.isInstalled
            acceptedButtons: Qt.LeftButton
            onTapped: root.openPlugin(plugin.modelData)
        }
    }

    // Install asks first: enabling a plugin runs its code with the shell's permissions. One dialog
    // for the page, over the whole Nexus window.
    component InstallDialog: Item {
        id: dialog

        property bool open: false
        property string title
        property var onAccept: null

        function ask(title: string, accept: var): void {
            dialog.title = title;
            dialog.onAccept = accept;
            dialog.open = true;
        }

        function close(): void {
            dialog.open = false;
        }

        anchors.fill: parent
        z: 1000
        visible: opacity > 0
        opacity: dialog.open ? 1 : 0

        // Clicking outside the dialog cancels it; scrolling does not reach the page behind
        MouseArea {
            anchors.fill: parent
            onClicked: dialog.close()
            onWheel: event => event.accepted = true

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha("black", 0.4)
            }
        }

        Elevation {
            anchors.fill: card
            radius: card.radius
            level: 3
            scale: card.scale
        }

        StyledRect {
            id: card

            anchors.centerIn: parent
            width: Math.min(parent.width - Tokens.padding.extraLarge * 2, 440)
            implicitHeight: content.implicitHeight + Tokens.padding.extraLarge * 2
            radius: Tokens.rounding.extraLarge
            color: Colours.palette.surfaceContainerHigh
            scale: dialog.open ? 1 : 0.92

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: content

                anchors.fill: parent
                anchors.margins: Tokens.padding.extraLarge
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.fillWidth: true
                    text: dialog.title
                    font: Tokens.font.title.builders.medium.weight(Font.Normal).build()
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Plugins run with your permissions and are not checked by Caelestia. Install only plugins you trust; nothing runs until you enable it.")
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.body.medium
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.topMargin: Tokens.spacing.small
                    Layout.alignment: Qt.AlignRight
                    spacing: Tokens.spacing.small

                    TextButton {
                        isRound: true
                        horizontalPadding: Tokens.padding.largeIncreased
                        verticalPadding: Tokens.padding.small
                        text: qsTr("Install")
                        onClicked: {
                            const accept = dialog.onAccept;
                            dialog.close();
                            accept?.();
                        }
                    }

                    TextButton {
                        isRound: true
                        type: TextButton.Tonal
                        horizontalPadding: Tokens.padding.largeIncreased
                        verticalPadding: Tokens.padding.small
                        text: qsTr("Cancel")
                        onClicked: dialog.close()
                    }
                }
            }

            Behavior on scale {
                Anim {}
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
