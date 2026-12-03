pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Components
import Caelestia.Config
import Caelestia.Plugins
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    function openPlugin(plugin): void {
        nState.selectedPluginDir = plugin.dir;
        nState.openSubPage(1);
    }

    title: qsTr("Plugins")
    maxWidth: Tokens.sizes.nexus.maxContentWidth * 2
    horizontalPadding: Tokens.padding.extraLarge

    // The list is fetched once per session; refresh it when it is older than 10 minutes so updates
    // published meanwhile are offered.
    Component.onCompleted: PluginList.refreshIfStale(10 * 60 * 1000)

    readonly property var installedPlugins: Array.from(Plugins.plugins).map(installedCard)
    readonly property var installedIds: installedPlugins.map(plugin => plugin.id)
    readonly property var updates: installedPlugins.filter(plugin => plugin.update).map(plugin => plugin.update)
    readonly property var storePlugins: Array.from(PluginList.plugins).filter(plugin => installedIds.indexOf(plugin.id) === -1).map(plugin => Object.assign({}, plugin, {
            key: `store:${plugin.listedId || plugin.id}`,
            installed: false
        }))

    // Index collections (the MiDnight ports, for example) get their own section with an
    // Install all button; everything not in a collection is listed after them.
    readonly property var collectionSections: Array.from(PluginList.collections).map(collection => ({
                collection: collection,
                available: root.storePlugins.filter(plugin => collection.plugins.includes(plugin.listedId)),
                installable: root.storePlugins.filter(plugin => collection.plugins.includes(plugin.listedId) && !plugin.compatibility && !plugin.metadataLoading)
            }))
    readonly property var otherStorePlugins: root.storePlugins.filter(plugin => !Array.from(PluginList.collections).some(collection => collection.plugins.includes(plugin.listedId)))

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
            banner: banner,
            logo: logo,
            image: banner,
            valid: plugin.valid,
            error: plugin.error ?? "",
            update: PluginList.updateFor(plugin),
            installed: true
        };
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Connections {
            function onBatchFinished(installed: int, failures: var): void {
                if (failures.length > 0)
                    Toaster.toast(qsTr("Some plugins failed to install"), failures.join("\n"), "error");
                else
                    Toaster.toast(qsTr("Plugins installed"), qsTr("%n plugin(s) installed - enable them in the list above", "", installed), "extension");
            }

            target: PluginList
        }

        Connections {
            target: Plugins

            function onInstallFinished(pluginId, success, message, update): void {
                // A collection install reports once, when the whole batch is done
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
        }

        // // Empty state
        // StyledText {
        //     Layout.topMargin: Tokens.spacing.large
        //     Layout.alignment: Qt.AlignHCenter
        //     visible: root.allPlugins.length === 0
        //     text: qsTr("No plugins found in %1").arg("~/.config/caelestia/plugins")
        //     color: Colours.palette.m3outline
        //     font: Tokens.font.body.medium
        // }

        // Installed
        RowLayout {
            Layout.fillWidth: true

            SectionHeader {
                Layout.fillWidth: true
                first: true
                text: qsTr("Installed plugins")
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.medium
            }

            TextButton {
                visible: root.updates.length > 0
                isRound: true
                text: PluginList.batchInstalling ? qsTr("Updating %1/%2").arg(Math.min(PluginList.installDone + 1, PluginList.installTotal)).arg(PluginList.installTotal) : qsTr("Update all (%1)").arg(root.updates.length)
                disabled: Plugins.installing || PluginList.batchInstalling
                onClicked: PluginList.updateAll(root.updates)
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: root.installedPlugins.length === 0
            text: qsTr("No plugins installed.")
            color: Colours.palette.m3outline
            font: Tokens.font.body.medium
        }

        PluginGrid {
            plugins: root.installedPlugins
        }

        // Store
        SectionHeader {
            text: qsTr("Browse plugins")
            color: Colours.palette.m3onSurface
            font: Tokens.font.title.medium
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: PluginList.loading
            text: qsTr("Loading plugins...")
            color: Colours.palette.m3outline
            font: Tokens.font.body.medium
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: PluginList.error.length > 0
            text: PluginList.fromCache ? qsTr("Offline (%1) - showing the list from %2").arg(PluginList.error).arg(new Date(PluginList.fetchedAt).toLocaleString(Qt.locale(), Locale.ShortFormat)) : qsTr("Could not load plugin list: %1").arg(PluginList.error)
            color: Colours.palette.m3error
            font: Tokens.font.body.medium
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: !PluginList.loading && PluginList.error.length === 0 && root.storePlugins.length === 0 && root.collectionSections.length === 0
            text: qsTr("No plugins available.")
            color: Colours.palette.m3outline
            font: Tokens.font.body.medium
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: Plugins.installError.length > 0
            text: qsTr("Installation failed: %1").arg(Plugins.installError)
            color: Colours.palette.m3error
            font: Tokens.font.body.medium
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }

        Repeater {
            model: root.collectionSections

            delegate: ColumnLayout {
                id: section

                required property var modelData
                property bool confirming: false
                // Model data arrives as list wrappers without the newer Array methods, so copy first
                readonly property var installable: Array.from(section.modelData.installable ?? [])
                readonly property var unionPermissions: Array.from(new Set(section.installable.reduce((all, p) => all.concat(Array.from(p.permissions ?? [])), []))) // no flatMap in this JS engine
                readonly property var sources: Array.from(new Set(section.installable.map(p => p.repo)))

                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.large
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.medium

                    MaterialIcon {
                        text: section.modelData.collection.icon
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.large
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: section.modelData.collection.name
                            font: Tokens.font.title.small
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: section.modelData.collection.description
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                            wrapMode: Text.WordWrap
                        }
                    }

                    TextButton {
                        isRound: true
                        text: {
                            if (PluginList.batchInstalling)
                                return qsTr("Installing %1/%2").arg(Math.min(PluginList.installDone + 1, PluginList.installTotal)).arg(PluginList.installTotal);
                            if (section.modelData.available.length === 0)
                                return qsTr("All installed");
                            return qsTr("Install all (%1)").arg(section.modelData.installable.length);
                        }
                        disabled: section.confirming || Plugins.installing || PluginList.batchInstalling || section.modelData.installable.length === 0
                        onClicked: section.confirming = true
                    }
                }

                ConsentNote {
                    visible: section.confirming
                    sources: section.sources
                    permissions: section.unionPermissions
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: section.confirming
                    text: section.installable.map(p => p.name).join(", ")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }

                ButtonRow {
                    Layout.fillWidth: true
                    visible: section.confirming
                    spacing: Tokens.spacing.extraSmall

                    TextButton {
                        isRound: true
                        fillWidth: true
                        text: qsTr("Install %1 plugins").arg(section.installable.length)
                        onClicked: {
                            section.confirming = false;
                            PluginList.installAll(section.installable);
                        }
                    }

                    TextButton {
                        isRound: true
                        fillWidth: true
                        type: TextButton.Tonal
                        text: qsTr("Cancel")
                        onClicked: section.confirming = false
                    }
                }

                PluginGrid {
                    plugins: section.modelData.available
                }
            }
        }

        SectionHeader {
            visible: root.collectionSections.length > 0 && root.otherStorePlugins.length > 0
            text: qsTr("More plugins")
        }

        PluginGrid {
            plugins: root.otherStorePlugins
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
        //         iconColour: Colours.palette.m3error
        //         label: modelData.name || modelData.dir
        //         subtext: modelData.error
        //     }
        // }
    }

    component PluginGrid: LazyGridView {
        id: grid

        property alias plugins: model.values

        Layout.fillWidth: true
        implicitHeight: animatedContentHeight

        cellWidth: 300 // Minimum cell width, elements stretch to fill complete view width
        rowSpacing: Tokens.spacing.large
        columnSpacing: Tokens.spacing.large
        estimatedRowHeight: 426 // Height per plugin card with default tokens and 2 line description, at nexus initial size

        asynchronous: true
        cacheBuffer: 400
        readyDelay: 1

        // Expressive default spatial spring params
        stiffness: 380
        damping: 0.8

        enterDuration: Tokens.anim.durations.expressiveDefaultEffects
        removeDuration: Tokens.anim.durations.expressiveDefaultEffects
        easing: Tokens.anim.expressiveDefaultEffects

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

    component PluginCard: StyledRect {
        id: plugin

        required property int index
        required property var modelData

        // TODO: it won't have the installed property, it would be more like checking instanceof PluginManifest vs another type
        readonly property bool isInstalled: modelData.installed ?? false
        // Install asks first: the card shows where the plugin comes from and what it declares it
        // uses, because enabling a plugin runs its code with the shell's permissions.
        property bool confirming: false

        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.extraLarge

        implicitHeight: heroWrapper.implicitHeight + detailLayout.implicitHeight + detailLayout.anchors.topMargin + detailLayout.anchors.margins

        ClipRect {
            id: heroWrapper

            anchors.left: parent.left
            anchors.right: parent.right
            implicitHeight: width * 9 / 16

            color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
            radius: Tokens.rounding.extraLarge

            MaterialIcon {
                anchors.centerIn: parent
                text: "image"
                color: Colours.palette.m3outline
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
                color: Colours.tPalette.m3surfaceContainerHigh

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
                    color: Colours.palette.m3primary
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
                color: Colours.palette.m3errorContainer

                RowLayout {
                    id: invalidRow

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        text: "error"
                        color: Colours.palette.m3onErrorContainer
                        fontStyle: Tokens.font.icon.small
                    }

                    StyledText {
                        text: qsTr("Invalid")
                        color: Colours.palette.m3onErrorContainer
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
                color: Colours.palette.m3outline
                font: Tokens.font.body.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }

            StyledText {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.extraSmall
                visible: !(plugin.modelData.valid ?? true)
                text: plugin.modelData.error || qsTr("Invalid manifest")
                color: Colours.palette.m3error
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
                color: Colours.palette.m3error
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
                color: Colours.palette.m3onSurfaceVariant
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
                        required property string modelData

                        color: Colours.palette.m3tertiaryContainer
                        radius: Tokens.rounding.full

                        implicitWidth: tagText.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: tagText.implicitHeight + Tokens.padding.extraSmall * 2

                        StyledText {
                            id: tagText

                            anchors.centerIn: parent
                            text: parent.modelData
                            color: Colours.palette.m3onTertiaryContainer
                            font: Tokens.font.label.small
                        }
                    }
                }
            }

            ConsentNote {
                Layout.topMargin: Tokens.spacing.medium
                visible: plugin.confirming && !plugin.isInstalled
                sources: [`${plugin.modelData.repo}${plugin.modelData.path ? ` → ${plugin.modelData.path}` : ""}`]
                permissions: plugin.modelData.permissions ?? []
                license: plugin.modelData.license ?? ""
            }

            Loader {
                Layout.topMargin: Tokens.spacing.medium
                Layout.fillWidth: true

                active: !plugin.isInstalled && plugin.confirming
                visible: active

                sourceComponent: ButtonRow {
                    spacing: Tokens.spacing.extraSmall

                    TextButton {
                        isRound: true
                        shapeMorph: true
                        fillWidth: true
                        text: qsTr("Install")
                        disabled: Plugins.installing
                        font: Tokens.font.body.builders.small.width(110).build()
                        onClicked: {
                            plugin.confirming = false;
                            Plugins.installPlugin(plugin.modelData.repo, plugin.modelData.path ?? "", plugin.modelData.id);
                        }
                    }

                    TextButton {
                        isRound: true
                        shapeMorph: true
                        fillWidth: true
                        type: TextButton.Tonal
                        text: qsTr("Cancel")
                        font: Tokens.font.body.builders.small.width(110).build()
                        onClicked: plugin.confirming = false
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

                active: !plugin.isInstalled && !plugin.confirming
                visible: active

                sourceComponent: ButtonRow {
                    spacing: Tokens.spacing.extraSmall

                    TextButton {
                        isRound: true
                        shapeMorph: true
                        fillWidth: true
                        readonly property bool installingThis: Plugins.installingPlugin === plugin.modelData.id
                        text: installingThis ? qsTr("Cancel") : qsTr("Install")
                        disabled: (Plugins.installing && !installingThis) || !(plugin.modelData.repo ?? "") || (!installingThis && (plugin.modelData.compatibility ?? "").length > 0)
                        font: Tokens.font.body.builders.small.width(110).build()
                        onClicked: {
                            if (installingThis) {
                                Plugins.cancelInstall();
                                return;
                            }

                            plugin.confirming = true;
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

    // What the user agrees to before installing: where the code comes from, what it says it uses,
    // and that plugins are not sandboxed.
    component ConsentNote: ColumnLayout {
        property var sources: []
        property var permissions: []
        property string license

        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        StyledText {
            Layout.fillWidth: true
            text: qsTr("From %1").arg(Array.from(sources ?? []).join(", "))
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }

        StyledText {
            Layout.fillWidth: true
            text: (permissions ?? []).length > 0 ? qsTr("It says it: %1").arg(Array.from(permissions).map(p => PluginList.permissionLabel(p)).join(", ")) : qsTr("It does not declare what it uses.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        StyledText {
            Layout.fillWidth: true
            visible: (license ?? "").length > 0
            text: qsTr("License: %1").arg(license)
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }

        StyledText {
            Layout.fillWidth: true
            text: qsTr("Plugins run with your permissions and are not checked by Caelestia. Install only plugins you trust; nothing runs until you enable it.")
            color: Colours.palette.m3error
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }
    }
}
