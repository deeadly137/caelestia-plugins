pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services
import qs.modules.nexus.common

// Page extension for Nexus > Panels > Taskbar: what is on the bar and where. It edits the shell's own
// `bar.entries`, so the layout stays when this plugin is disabled. All three sections are one list
// with a header each, which is what lets an entry be dragged from one section to another.
ColumnLayout {
    id: root

    readonly property list<string> sectionNames: ["start", "center", "end"]
    readonly property bool isHorizontal: ["top", "bottom"].includes(Hooks.barPosition(Config))
    readonly property var builtins: ({
            logo: [Tr.tr("Logo"), "apps"],
            workspaces: [Tr.tr("Workspaces"), "workspaces"],
            activeWindow: [Tr.tr("Active window"), "web_asset"],
            tray: [Tr.tr("Tray"), "widgets"],
            clock: [Tr.tr("Clock"), "schedule"],
            statusIcons: [Tr.tr("Status icons"), "signal_cellular_alt"],
            power: [Tr.tr("Power"), "power_settings_new"],
            spacer: [Tr.tr("Spacer"), "space_bar"]
        })

    // Bar entries of the enabled plugins, in the order the bar appends the ones no section lists
    readonly property var pluginEntries: {
        CUtils.dependency(Plugins.entryPointsRevision);
        return Array.from(Plugins.entryPoints(EntryPointType.BarEntry)).sort((a, b) => {
            const byOrder = (a.properties.order ?? 100) - (b.properties.order ?? 100);
            return byOrder !== 0 ? byOrder : (a.properties.name ?? "").localeCompare(b.properties.name ?? "");
        });
    }

    // What the config says now. `rows` follows it except while `apply` is half way through its writes.
    readonly property var liveRows: readRows()
    property var rows: []
    property bool applying

    function readRows(): var {
        const rows = [];
        const seen = {};
        const add = (id, enabled, section, node) => {
            seen[id] = (seen[id] ?? 0) + 1;
            rows.push({
                key: `${id}#${seen[id]}`,
                header: false,
                id,
                enabled,
                section,
                node
            });
        };
        for (const section of root.sectionNames) {
            rows.push({
                key: `@${section}`,
                header: true,
                section
            });
            for (const node of GlobalConfig.bar.entries[section].values)
                add(node.id, node.enabled, section, node);
        }
        // Not in any section: the bar puts these after everything else
        for (const entry of root.pluginEntries)
            if (!seen[entry.properties.name])
                add(entry.properties.name, true, "end", null);
        return rows;
    }

    function rowFor(key: string): var {
        return root.rows.find(row => row.key === key) ?? null;
    }

    function pluginEntryFor(id: string): var {
        return root.pluginEntries.find(entry => entry.properties.name === id) ?? null;
    }

    function labelFor(id: string): string {
        const label = root.builtins[id]?.[0] ?? root.pluginEntryFor(id)?.plugin?.displayName;
        return label || Tr.tr("%1 (plugin not enabled)").arg(id);
    }

    function iconFor(id: string): string {
        return root.builtins[id]?.[1] ?? (root.pluginEntryFor(id)?.plugin?.icon || "extension");
    }

    function sectionLabel(section: string): string {
        if (section === "center")
            return Tr.tr("Centre");
        if (section === "start")
            return root.isHorizontal ? Tr.tr("Left") : Tr.tr("Top");
        return root.isHorizontal ? Tr.tr("Right") : Tr.tr("Bottom");
    }

    function setEnabled(key: string, enabled: bool): void {
        const row = root.rowFor(key);
        if (!row)
            return;
        if (row.node)
            row.node.enabled = enabled;
        else
            GlobalConfig.bar.entries.end.insert({
                id: row.id,
                enabled
            });
    }

    // Writes the order the rows were dropped in, touching only what changed so the rest of the bar
    // is not rebuilt
    function apply(keys: var): void {
        const target = {
            start: [],
            center: [],
            end: []
        };
        let section = "start";
        for (const key of keys) {
            const row = root.rowFor(key);
            if (row?.header)
                section = row.section;
            else if (row)
                target[section].push(row);
        }

        // Unlisted plugin entries still in their place at the end stay unlisted
        const unlisted = root.rows.filter(row => !row.header && !row.node);
        while (unlisted.length > 0 && target.end[target.end.length - 1] === unlisted[unlisted.length - 1]) {
            unlisted.pop();
            target.end.pop();
        }

        root.applying = true;
        for (const name of root.sectionNames) {
            const list = GlobalConfig.bar.entries[name];
            for (let i = list.count - 1; i >= 0; i--)
                if (!target[name].some(row => row.section === name && row.node === list.at(i)))
                    list.remove(i);
        }
        for (const name of root.sectionNames) {
            const list = GlobalConfig.bar.entries[name];
            target[name].forEach((row, i) => {
                const from = row.node && row.section === name ? Array.from(list.values).indexOf(row.node) : -1;
                if (from < 0)
                    list.insert({
                        id: row.id,
                        enabled: row.enabled
                    }, i);
                else if (from !== i)
                    list.move(from, i);
            });
        }
        root.applying = false;
        root.rows = root.liveRows;
    }

    onLiveRowsChanged: {
        if (!root.applying)
            root.rows = root.liveRows;
    }

    spacing: Tokens.spacing.extraSmall / 2

    SectionHeader {
        text: Tr.tr("Layout")
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.small
        text: Tr.tr("Drag entries to reorder them or move them to another part of the bar")
        color: Colours.palette.outline
        font: Tokens.font.label.small
        wrapMode: Text.WordWrap
    }

    ListView {
        id: list

        objectName: "taskbarPlusLayout"

        Layout.fillWidth: true
        implicitHeight: contentHeight

        spacing: Tokens.spacing.extraSmall / 2
        interactive: false
        cacheBuffer: 10000 // Every row, so the height is exact and not estimated

        model: DelegateModel {
            id: visualModel

            model: ScriptModel {
                values: root.rows.map(row => row.key)
            }

            delegate: LayoutRow {}
        }

        move: Transition {
            Anim {
                properties: "y"
            }
        }

        displaced: Transition {
            Anim {
                properties: "y"
            }
        }

        Behavior on implicitHeight {
            Anim {}
        }
    }

    component LayoutRow: Item {
        id: item

        required property string modelData

        readonly property var row: root?.rowFor(modelData) ?? null
        readonly property bool header: modelData.startsWith("@")
        property bool held
        property real pressY

        function dampOvershoot(overshoot: real, maxOvershoot: real): real {
            return overshoot / (1 + overshoot / maxOvershoot);
        }

        function drop(): void {
            if (!item.held)
                return;
            item.held = false;
            returnAnim.start();

            const keys = [];
            for (let i = 0; i < visualModel.items.count; i++)
                keys.push(visualModel.items.get(i).model.modelData);
            if (keys.some((key, i) => key !== root.rows[i]?.key))
                root.apply(keys);
        }

        anchors.left: ListView.view?.contentItem.left
        anchors.right: ListView.view?.contentItem.right
        implicitHeight: header ? headerLabel.implicitHeight + Tokens.padding.small * 2 : rowLayout.implicitHeight + Tokens.padding.medium * 2
        z: held || returnAnim.running ? 1 : 0

        StyledText {
            id: headerLabel

            anchors.left: parent.left
            anchors.leftMargin: Tokens.padding.small
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Tokens.padding.extraSmall
            visible: item.header
            text: item.header && root ? root.sectionLabel(item.modelData.slice(1)) : ""
            color: Colours.palette.primary
            font: Tokens.font.label.medium
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            enabled: !item.header
            hoverEnabled: true
            preventStealing: true
            cursorShape: item.header ? Qt.ArrowCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            onPressed: e => {
                returnAnim.stop();
                item.pressY = e.y;
                item.held = true;
            }

            onPositionChanged: e => {
                if (!item.held)
                    return;

                // Follow the pointer, with some give past either end of the list
                const maxOvershoot = Tokens.padding.extraLarge;
                const maxY = list.contentHeight - item.height;
                const y = item.y + e.y - item.pressY;
                const clamped = y < 0 ? -item.dampOvershoot(-y, maxOvershoot) : y > maxY ? maxY + item.dampOvershoot(y - maxY, maxOvershoot) : y;
                content.y = clamped - item.y;

                const over = list.itemAt(0, item.y + e.y) as LayoutRow;
                // Nothing goes above the first header
                if (over && over !== item && over.DelegateModel.itemsIndex > 0) {
                    const before = item.y;
                    visualModel.items.move(item.DelegateModel.itemsIndex, over.DelegateModel.itemsIndex);
                    list.forceLayout();
                    content.y -= item.y - before;
                }
            }

            onReleased: item.drop()
            onCanceled: item.drop()
        }

        Anim {
            id: returnAnim

            target: content
            property: "y"
            to: 0
        }

        Item {
            id: content

            width: item.width
            height: item.height
            visible: !item.header

            Elevation {
                anchors.fill: parent
                radius: background.radius
                level: 3
                opacity: item.held ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            StyledRect {
                id: background

                anchors.fill: parent
                radius: item.held ? Tokens.rounding.large : Tokens.rounding.small
                color: item.held ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainer

                Behavior on radius {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                StyledRect {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Colours.palette.onSurface
                    opacity: mouse.containsMouse && !item.held ? 0.08 : 0
                }
            }

            RowLayout {
                id: rowLayout

                readonly property color onColour: item.held ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.large
                spacing: Tokens.spacing.medium

                MaterialIcon {
                    text: "drag_indicator"
                    color: Qt.alpha(rowLayout.onColour, 0.6)
                    fontStyle: Tokens.font.icon.medium
                }

                MaterialIcon {
                    text: item.row && !item.header ? root.iconFor(item.row.id) : ""
                    color: Qt.alpha(rowLayout.onColour, enabledSwitch.checked ? 1 : 0.5)
                    fontStyle: Tokens.font.icon.medium
                }

                StyledText {
                    Layout.fillWidth: true
                    text: item.row && !item.header ? root.labelFor(item.row.id) : ""
                    color: Qt.alpha(rowLayout.onColour, enabledSwitch.checked ? 1 : 0.5)
                    elide: Text.ElideRight
                }

                StyledSwitch {
                    id: enabledSwitch

                    checked: item.row?.enabled ?? false
                    font: Tokens.font.icon.medium
                    onToggled: root.setEnabled(item.modelData, checked)
                }
            }
        }
    }
}
