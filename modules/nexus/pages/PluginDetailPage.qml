pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var plugin: {
        const list = Array.from(Plugins.plugins);
        return list.find(p => p.dir === nState.selectedPluginDir) ?? null;
    }
    readonly property var settings: plugin?.settings
    readonly property bool managed: plugin != null && Plugins.isManaged(plugin.id)
    readonly property var update: PluginList.updateFor(plugin)

    // The plugin's quick toggles. Each can be hidden from the utilities card here; it is the same
    // `utilities.quickToggles` entry as the switch in Nexus → Panels → Utilities, so a plugin does
    // not need a setting of its own for it.
    readonly property var quickToggles: Array.from(root.plugin?.entryPoints ?? []).filter(entry => entry.type === EntryPointType.QuickToggle && (entry.properties?.name ?? "") !== "")

    // A manifest `settingsUi` page replaces the generated rows. It is part of the plugin's QML
    // module, which only exists while the plugin is enabled, so a disabled plugin shows the
    // generated rows instead. If the page fails to load, the generated rows come back and the
    // load error is listed under Problems.
    readonly property bool hasCustomPage: (plugin?.valid ?? false) && (plugin?.hasSettingsUi ?? false)
    readonly property bool customPage: hasCustomPage && (plugin?.enabled ?? false)
    readonly property bool customPageFailed: customPage && settingsUiLoader.status === EntryPointLoader.Error
    readonly property bool generatedRows: !customPage || customPageFailed

    property var rows: []

    // The manifest error (parse/duplicate id) comes first: it is why the plugin is not running.
    // Entry point load failures and settings validation problems share the same list after it.
    readonly property var problems: {
        const list = [];
        if (root.plugin?.error)
            list.push(root.plugin.error);
        for (const problem of root.plugin?.entryPointErrors ?? [])
            list.push(problem);
        for (const problem of root.settings?.warnings ?? [])
            list.push(problem);
        return list;
    }
    readonly property bool anyModified: rows.some(row => !row.header && row.modified)

    property Connections settingsConnections: Connections {
        target: root.settings

        function onChanged(): void {
            root.reload();
        }

        function onWarningsChanged(): void {
            root.reload();
        }
    }

    // A plugin toggle without a config entry is shown; writing the entry takes it over
    function isToggleOn(id: string): bool {
        const item = Config.utilities.quickToggles.values.find(t => t.id === id);
        return item?.enabled ?? true;
    }

    function setToggleOn(id: string, on: bool): void {
        const list = GlobalConfig.utilities.quickToggles;
        for (let i = 0; i < list.count; i++) {
            const item = list.at(i);
            if (item.id === id) {
                item.enabled = on;
                return;
            }
        }
        list.insert({
            id,
            enabled: on
        });
    }

    function groupLabel(path: string): string {
        const leaf = path.slice(path.lastIndexOf(".") + 1);
        const spaced = leaf.replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/[_-]+/g, " ").trim();

        return spaced.length > 0 ? spaced[0].toUpperCase() + spaced.slice(1) : leaf;
    }

    function reload(): void {
        if (!settings) {
            rows = [];
            return;
        }

        const values = settings.flatValues();
        const keys = settings.keys();
        const result = [];
        let group = "";

        for (let i = 0; i < keys.length; i++) {
            const key = keys[i];
            const dot = key.indexOf(".");
            const parent = dot === -1 ? "" : key.slice(0, dot);

            if (parent !== group) {
                group = parent;
                if (parent) {
                    const meta = settings.metaFor(parent);
                    result.push({
                        header: true,
                        key: parent,
                        label: meta && meta.label ? meta.label : groupLabel(parent),
                        description: meta && meta.description ? meta.description : ""
                    });
                }
            }

            result.push({
                header: false,
                key,
                meta: settings.metaFor(key),
                value: values[key],
                modified: settings.isModified(key)
            });
        }

        // Rows around a group header start and end a new card, so each group keeps its own
        // rounded container instead of running into the next one.
        for (let i = 0; i < result.length; i++) {
            if (result[i].header)
                continue;

            result[i].first = i === 0 || result[i - 1].header;
            result[i].last = i === result.length - 1 || result[i + 1].header;
        }

        rows = result;
    }

    function setValue(key: string, value: var): void {
        if (!settings)
            return;

        settings.setValue(key, value);
        reload();
    }

    function resetSetting(key: string): void {
        if (!settings)
            return;

        settings.reset(key);
        reload();
    }

    onSettingsChanged: reload()
    Component.onCompleted: reload()

    title: plugin ? (plugin.displayName || plugin.name || plugin.dir.slice(plugin.dir.lastIndexOf("/") + 1)) : Tr.tr("Plugin")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.large
            spacing: Tokens.spacing.large

            StyledRect {
                implicitWidth: Math.round(Tokens.font.icon.large.pointSize * 3.2)
                implicitHeight: implicitWidth
                radius: Tokens.rounding.extraLarge
                color: Colours.tPalette.surfaceContainerHigh

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.plugin?.icon || "extension" // `??` would keep an empty icon, which a missing manifest icon produces
                    color: Colours.palette.primary
                    fontStyle: Tokens.font.icon.large
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall / 2

                StyledText {
                    Layout.fillWidth: true
                    text: root.plugin?.displayName || root.plugin?.name || root.plugin?.dir.slice(root.plugin?.dir.lastIndexOf("/") + 1) || ""
                    font: Tokens.font.title.medium
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    Layout.fillWidth: true
                    text: {
                        if (!root.plugin)
                            return "";
                        const author = root.plugin.author ?? Tr.tr("Unknown");
                        return root.plugin.version ? Tr.tr("By %1 · v%2").arg(author).arg(root.plugin.version) : Tr.tr("By %1").arg(author);
                    }
                    color: Colours.palette.outline
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: text
                    text: root.plugin?.description ?? ""
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.body.small
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                }
            }
        }

        SectionHeader {
            first: true
            text: Tr.tr("Plugin")
        }

        ToggleRow {
            first: true
            last: true
            text: Tr.tr("Enabled")
            subtext: {
                if (!root.plugin)
                    return "";
                if (!root.plugin.valid)
                    return Tr.tr("Cannot load until the manifest is fixed");
                return root.plugin.enabled ? Tr.tr("Loaded into the shell") : Tr.tr("Not loaded");
            }
            checked: root.plugin?.enabled ?? false
            disabled: !(root.plugin?.valid ?? false)
            onToggled: {
                if (root.plugin)
                    Plugins.setPluginEnabled(root.plugin.id, checked);
            }
        }

        SectionHeader {
            text: Tr.tr("Settings")
            visible: root.hasCustomPage || root.rows.length > 0 || root.anyModified
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.topMargin: Tokens.spacing.small
            Layout.bottomMargin: Tokens.spacing.small
            visible: root.hasCustomPage && !root.customPage
            text: Tr.tr("This plugin has its own settings page. Enable the plugin to use it.")
            color: Colours.palette.outline
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        EntryPointLoader {
            id: settingsUiLoader

            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            visible: root.customPage && !root.customPageFailed
            entryPoint: root.customPage ? root.plugin.settingsPage : undefined

            // `settings` and `entryPoint` are injected by the loader itself. A page can also
            // declare `plugin` (its manifest) and `nState` (to open a Nexus sub-page or go back).
            onItemChanged: settingsUiLoader.injectProperties(item, {
                plugin: root.plugin,
                nState: root.nState
            })
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.topMargin: Tokens.spacing.small
            // Not when the quick toggles below are all there is to configure
            visible: root.generatedRows && root.rows.length === 0 && root.quickToggles.length === 0
            text: Tr.tr("This plugin has no configurable settings.")
            color: Colours.palette.outline
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: root.generatedRows ? root.rows : []

            DelegateChooser {
                role: "header"

                DelegateChoice {
                    roleValue: true
                    delegate: SectionHeader {
                        required property var modelData

                        Layout.topMargin: Tokens.padding.small
                        text: modelData.label
                    }
                }
                DelegateChoice {
                    delegate: PluginSettingRow {
                        required property var modelData

                        settingKey: modelData.key
                        meta: modelData.meta
                        value: modelData.value
                        modified: modelData.modified
                        first: modelData.first
                        last: modelData.last
                        onEdited: value => root.setValue(modelData.key, value)
                        onReset: root.resetSetting(modelData.key)
                    }
                }
            }
        }

        TextButton {
            Layout.alignment: Qt.AlignRight
            visible: root.anyModified
            text: Tr.tr("Reset all")
            onClicked: {
                root.settings?.resetAll();
                root.reload();
            }
        }

        SectionHeader {
            visible: root.quickToggles.length > 0
            text: Tr.tr("Quick toggles")
        }

        Repeater {
            model: root.quickToggles

            delegate: ToggleRow {
                required property var modelData
                required property int index

                readonly property string toggleId: modelData.properties.name

                first: index === 0
                last: index === root.quickToggles.length - 1
                text: modelData.properties.title ?? toggleId
                subtext: Config.utilities.cards.quickToggles ? (modelData.properties.description ?? Tr.tr("Show it in the utilities card")) : Tr.tr("The quick toggles card is turned off in Nexus → Panels → Utilities")
                disabled: !Config.utilities.cards.quickToggles
                checked: root.isToggleOn(toggleId)
                onToggled: root.setToggleOn(toggleId, checked)
            }
        }

        SectionHeader {
            text: Tr.tr("Problems")
            visible: root.problems.length > 0
        }

        Repeater {
            model: root.problems

            delegate: StyledText {
                required property string modelData

                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.small
                Layout.topMargin: Tokens.spacing.small
                text: modelData
                color: Colours.palette.error
                font: Tokens.font.body.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }
        }

        SectionHeader {
            text: Tr.tr("Details")
        }

        InfoRow {
            first: true
            icon: "badge"
            label: Tr.tr("Plugin ID")
            value: root.plugin?.id ?? ""
        }

        InfoRow {
            icon: "folder"
            label: Tr.tr("Directory")
            value: root.plugin?.dir ?? ""
        }

        InfoRow {
            visible: (root.plugin?.license ?? "").length > 0
            icon: "gavel"
            label: Tr.tr("License")
            value: root.plugin?.license ?? ""
        }

        InfoRow {
            visible: (root.plugin?.homepage ?? "").length > 0
            icon: "home"
            label: Tr.tr("Homepage")
            value: root.plugin?.homepage ?? ""
        }

        InfoRow {
            visible: (root.plugin?.repository ?? "").length > 0
            icon: "code"
            label: Tr.tr("Repository")
            value: root.plugin?.repository ?? ""
        }

        InfoRow {
            visible: (root.plugin?.permissions ?? []).length > 0
            icon: "shield"
            label: Tr.tr("Declares it uses")
            value: Array.from(root.plugin?.permissions ?? []).map(p => PluginList.permissionLabel(p)).join(", ")
        }

        InfoRow {
            last: !root.managed
            icon: "extension"
            label: Tr.tr("Entry points")
            value: root.plugin ? String(root.plugin.entryPoints.length) : ""
        }

        SectionHeader {
            visible: root.managed
            text: Tr.tr("Manage")
        }

        TextButton {
            Layout.fillWidth: true
            visible: root.managed && !!root.update
            isRound: true
            text: Plugins.installingPlugin === (root.plugin?.id ?? "") ? Tr.tr("Updating…") : Tr.tr("Update to %1 (installed %2)").arg(root.update?.version ?? "").arg(root.plugin?.version ?? "")
            disabled: Plugins.installing
            onClicked: Plugins.updatePlugin(root.update.repo, root.update.path ?? "", root.plugin.id)
        }

        DialogRowButton {
            visible: root.managed
            rootParent: root
            icon: "delete_forever"
            label: Tr.tr("Remove plugin")
            header: Tr.tr("Remove %1?").arg(root.plugin?.displayName || root.plugin?.name || root.plugin?.dir.slice(root.plugin?.dir.lastIndexOf("/") + 1) || "")
            acceptLabel: Tr.tr("Remove")
            separateContent: true

            content: Component {
                StyledText {
                    anchors.fill: parent
                    text: Tr.tr("This deletes the plugin directory. Its saved settings are kept.")
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.body.medium
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    verticalAlignment: Text.AlignTop
                }
            }

            onAccepted: {
                const id = root.plugin?.id;
                if (!id)
                    return;

                if (Plugins.removePlugin(id))
                    root.nState.closeSubPage();
                else
                    Toaster.toast(Tr.tr("Could not remove plugin"), Plugins.removeError, "error");
            }
        }
    }
}
