import QtQuick
import Caelestia.Config

// One row in the launcher list. Dispatches between a stock desktop entry and a result contributed
// by a `launcher-provider` plugin without making AppItem know about plugins.
Item {
    id: root

    required property var modelData
    required property var screenState
    required property int index

    readonly property bool isPluginResult: modelData?.pluginLauncher === true

    function activate(): void {
        if (!root.isPluginResult)
            return;

        root.modelData.activate?.(root.screenState);
        if (!root.modelData.keepOpen)
            root.screenState.launcher = false;
    }

    // An extra action of a plugin result. Its results usually change, which selects the first row
    // again; stay on this one instead.
    function runAction(action: var): void {
        const view = root.ListView.view;
        const index = root.index;
        action.run?.();
        if (view)
            view.currentIndex = Math.min(index, view.count - 1);
    }

    implicitHeight: loader.item?.implicitHeight ?? Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    Loader {
        id: loader

        anchors.fill: parent
        sourceComponent: root.isPluginResult ? pluginItem : appItem
    }

    Component {
        id: appItem

        AppItem {
            modelData: root.modelData
            screenState: root.screenState
        }
    }

    Component {
        id: pluginItem

        PluginLauncherItem {
            modelData: root.modelData
            screenState: root.screenState
            current: root.ListView.isCurrentItem

            onActivate: root.activate()
            onActionTriggered: action => root.runAction(action)
        }
    }
}
