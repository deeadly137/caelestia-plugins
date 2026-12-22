pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Blobs
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar as Bar

Item {
    id: root

    required property Panels panels
    required property Bar.BarWrapper bar
    required property color color
    required property real smoothing
    required property real deformScale
    required property real borderThickness
    required property real borderRounding
    required property real sdfBorderOffset

    readonly property string barPosition: Hooks.barPosition(Config)

    readonly property alias dashboard: dashBg
    readonly property alias launcher: launcherBg
    readonly property alias session: sessionBg
    readonly property alias sidebar: sidebarBg
    readonly property alias osd: osdBg
    readonly property alias notifications: notifsBg
    readonly property alias utilities: utilsBg
    readonly property alias popouts: popoutBg

    BlobGroup {
        id: blobGroup

        color: root.color
        smoothing: root.smoothing
    }

    BlobInvertedRect {
        anchors.fill: parent
        anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
        group: blobGroup
        radius: root.borderRounding
        // The bar can sit on any edge (`Hooks.barPosition`); that edge gets the bar's thickness
        borderLeft: (root.barPosition === "left" ? root.bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
        borderRight: (root.barPosition === "right" ? root.bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
        borderTop: (root.barPosition === "top" ? root.bar.implicitHeight : root.borderThickness) - anchors.margins - root.sdfBorderOffset
        borderBottom: (root.barPosition === "bottom" ? root.bar.implicitHeight : root.borderThickness) - anchors.margins - root.sdfBorderOffset
    }

    PanelBg {
        id: dashBg

        panel: root.panels.dashboard
        deformAmount: 0.1
    }

    PanelBg {
        id: launcherBg

        panel: root.panels.launcher
        deformAmount: 0.1
    }

    PanelBg {
        id: sessionBg

        panel: root.panels.sessionWrapper
        deformAmount: 0.2
        x: root.panels.sessionWrapper.x + root.panels.leftMargin
        implicitWidth: root.panels.sessionWrapper.width
    }

    PanelBg {
        id: sidebarBg

        panel: root.panels.sidebar
        deformAmount: 0.03
        implicitHeight: panel.height * (1 / rawDeformMatrix.m22) + 2
        exclude: root.panels.sidebar.offsetScale > 0.08 ? [] : [utilsBg]
        bottomLeftRadius: Math.max(0, Math.min(1, root.panels.sidebar.offsetScale / 0.3)) * radius
    }

    PanelBg {
        id: osdBg

        panel: root.panels.osdWrapper
        deformAmount: 0.25
        x: root.panels.osdWrapper.x + root.panels.leftMargin
        implicitWidth: root.panels.osdWrapper.width
    }

    PanelBg {
        id: notifsBg

        panel: root.panels.notifications
    }

    PanelBg {
        id: utilsBg

        panel: root.panels.utilities
        deformAmount: root.panels.sidebar.visible ? 0.1 : 0.15
        exclude: root.panels.sidebar.offsetScale > 0.08 ? [] : [sidebarBg]
        topLeftRadius: Math.max(0, Math.min(1, root.panels.sidebar.offsetScale / 0.3)) * radius
    }

    PanelBg {
        id: popoutBg

        // Extra size to keep the deformed panel attached to the bar. It must grow towards the bar:
        // left on a left bar, right on a right bar, up on a top bar and down on a bottom bar.
        // Growing the wrong way pushes the content off-centre and leaves an empty strip on one side.
        property real extraShift: root.panels.popouts.isDetached ? 0 : 0.2

        panel: root.panels.popoutsWrapper
        deformAmount: root.panels.popouts.isDetached ? 0.05 : root.panels.popouts.hasCurrent ? 0.15 : 0.1
        x: {
            const baseX = root.panels.popoutsWrapper.x + root.panels.popouts.x + root.panels.leftMargin;
            if (root.barPosition === "left")
                return baseX - root.panels.popouts.implicitWidth * extraShift;
            return baseX;
        }
        y: {
            const baseY = root.panels.popoutsWrapper.y + root.panels.popouts.y + root.panels.topMargin;
            if (root.barPosition === "top")
                return baseY - root.panels.popouts.implicitHeight * extraShift;
            return baseY;
        }
        implicitWidth: {
            if (root.barPosition === "left" || root.barPosition === "right")
                return root.panels.popouts.implicitWidth * (1 + extraShift);
            return root.panels.popouts.implicitWidth;
        }
        implicitHeight: {
            if (root.barPosition === "top" || root.barPosition === "bottom")
                return root.panels.popouts.implicitHeight * (1 + extraShift);
            return root.panels.popouts.implicitHeight;
        }

        Behavior on extraShift {
            Anim {}
        }
    }

    component PanelBg: BlobRect {
        required property Item panel
        property real deformAmount: 0.15

        visible: panel.visible
        group: panel.visible ? blobGroup : null
        x: panel.x + root.panels.leftMargin
        y: panel.y + root.panels.topMargin
        implicitWidth: panel.width
        implicitHeight: panel.height
        radius: Tokens.rounding.extraLarge
        deformScale: (deformAmount * root.deformScale) / 10000
    }
}
