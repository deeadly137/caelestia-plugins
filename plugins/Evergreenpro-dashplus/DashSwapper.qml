// Swaps the stock Dashboard tab for MiDnight's, for one screen, from inside the running shell.
//
// The shell publishes its dashboard through `ShellState.componentsFor(screen).panels.dashboard`.
// Below that is the Loader that holds the dashboard's content, which exists only while the dashboard
// is open, and below that the Loader that holds each tab. This finds the tab whose icon is
// "dashboard" and points its `sourceComponent` at MiDnight's. It runs whenever the dashboard's content
// is (re)created or its tabs change, and puts the stock tab back when the plugin is unloaded.
import evergreenpro.dashplus
import QtQuick
import qs.services

QtObject {
    id: root

    // The screen, from the Variants that creates one swapper per screen
    required property var modelData

    // The plugin (DashPlus), whose options and holidays the dashboard reads
    required property var plus

    readonly property string iconName: "dashboard"

    property var wrapper: null
    property var contentLoader: null
    property var swappedPane: null
    property var originalComponent: null

    // Created per swapper because it needs this screen's dashboard content for its properties
    readonly property Component replacement: Component {
        DashHost {
            plus: root.plus
            screenState: root.contentLoader?.item?.screenState ?? null
            facePicker: root.contentLoader?.item?.facePicker ?? null
        }
    }

    readonly property Timer discover: Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // The dashboard's content is created when the dashboard opens
    readonly property Connections onContent: Connections {
        function onItemChanged(): void {
            // A new dashboard content: the pane we swapped belonged to the old one
            root.swappedPane = null;
            root.apply();
        }

        target: root.contentLoader
    }

    // Plugins or settings changing the tab list rebuild the tabs
    readonly property Connections onTabs: Connections {
        function onDashboardTabsChanged(): void {
            Qt.callLater(root.apply);
        }

        target: root.contentLoader?.item ?? null
        ignoreUnknownSignals: true
    }

    // First item at or below `start` (breadth first) for which `test` is true. Items for which `prune`
    // is true are not looked inside: a tab's Loader holds the whole tab, which is huge.
    function find(start: var, test: var, prune: var, maxDepth: int): var {
        let level = [start];
        for (let depth = 0; depth <= maxDepth && level.length > 0; depth++) {
            const next = [];
            for (let i = 0; i < level.length; i++) {
                const item = level[i];
                if (!item)
                    continue;
                if (test(item))
                    return item;
                if (prune && prune(item))
                    continue;
                const children = item.children;
                if (children)
                    for (let j = 0; j < children.length; j++)
                        next.push(children[j]);
            }
            level = next;
        }
        return null;
    }

    function isLoader(item: var): bool {
        return item.sourceComponent !== undefined && item.active !== undefined;
    }

    function isDashboardPane(item: var): bool {
        return isLoader(item) && item.modelData !== undefined && item.modelData !== null && item.modelData.iconName === root.iconName && !item.modelData.entry;
    }

    // Is the pane we swapped still there and still showing MiDnight's tab?
    function stillSwapped(): bool {
        try {
            return !!swappedPane && swappedPane.sourceComponent === replacement && swappedPane.modelData.iconName === iconName;
        } catch (e) {
            return false;
        }
    }

    function apply(): void {
        const content = contentLoader?.item;
        if (!content || stillSwapped())
            return;

        const pane = find(content, isDashboardPane, isLoader, 7);
        if (!pane || pane.sourceComponent === replacement)
            return;

        swappedPane = pane;
        originalComponent = pane.sourceComponent;
        pane.sourceComponent = replacement;
    }

    function restore(): void {
        try {
            if (swappedPane && originalComponent && swappedPane.sourceComponent === replacement)
                swappedPane.sourceComponent = originalComponent;
        } catch (e) {
            // the pane is already gone with its dashboard
        }
        swappedPane = null;
    }

    // Look the dashboard up: it appears after startup and goes away with its screen. This is only a
    // lookup; the swapping itself is driven by the signals below.
    function refresh(): void {
        const found = ShellState.componentsFor(modelData)?.panels?.dashboard ?? null;
        if (found === wrapper)
            return;

        wrapper = found;
        contentLoader = found ? find(found, isLoader, null, 2) : null;
        if (contentLoader?.item)
            apply();
    }

    Component.onDestruction: restore()
}
