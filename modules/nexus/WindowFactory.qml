pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.services
import qs.modules.nexus

Singleton {
    id: root

    // `page` is a PageRegistry id ("plugins", "about", …); empty opens the default page.
    function create(parent: Item, props: var, page = ""): void {
        const win = nexusComp.createObject(parent ?? dummy, props);
        const idx = page ? PageRegistry.indexOf(page) : -1;
        if (win && idx >= 0)
            win.nState.currentPageIdx = idx;
    }

    QtObject {
        id: dummy
    }

    Component {
        id: nexusComp

        FloatingWindow {
            id: win

            readonly property NexusState nState: nexus.nState
            // A new window has no screen until the compositor has shown it on an output, which can
            // take a moment. Until then it is sized and styled for the focused monitor; without
            // this the window and the wallpaper preview had no size and popped in late.
            readonly property ShellScreen shownScreen: win.screen ?? Quickshell.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null

            color: Colours.tPalette.surface
            surfaceFormat.opaque: false

            onVisibleChanged: {
                if (!visible)
                    destroy();
            }

            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight

            minimumSize.width: contentItem.Tokens.sizes.nexus.minWidth
            minimumSize.height: contentItem.Tokens.sizes.nexus.minHeight

            contentItem.Config.screen: win.shownScreen?.name ?? ""
            contentItem.Tokens.screen: win.shownScreen?.name ?? ""

            title: Tr.tr("Nexus — %1").arg(PageRegistry.pages[nexus.nState.currentPageIdx].label)

            Nexus {
                id: nexus

                anchors.fill: parent
                nState.screen: win.shownScreen
                nState.isWindow: true
                onClose: win.destroy()
            }

            Behavior on color {
                CAnim {}
            }
        }
    }
}
