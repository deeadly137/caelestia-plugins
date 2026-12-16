pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property var bar
    required property Brightness.Monitor monitor
    property color colour: Colours.palette.m3primary

    readonly property string windowTitle: {
        const title = Hypr.activeToplevel?.title;
        if (!title)
            return Tr.trCtx("Desktop", "shown when no window is focused");
        if (Config.bar.activeWindow.compact) {
            // " - " (standard hyphen), " — " (em dash), " – " (en dash)
            const parts = title.split(/\s+[\-\u2013\u2014]\s+/);
            if (parts.length > 1)
                return parts[parts.length - 1].trim();
        }
        return title;
    }

    readonly property bool isHorizontal: bar.isHorizontal

    property bool animateTitleChange: true
    readonly property int maxSize: {
        const sections = bar.sections;
        const barLen = isHorizontal ? bar.width : bar.height;
        if (!sections || sections.length < 3) {
            const otherModules = bar.children.filter(c => c.entryId && c.item !== this && c.entryId !== "spacer");
            const otherSize = otherModules.reduce((acc, curr) => acc + (isHorizontal ? (curr.item.implicitWidth ?? curr.width) : (curr.item.nonAnimHeight ?? curr.height)), 0);
            // Length - 2 cause repeater counts as a child
            return Math.max(0, barLen - otherSize - bar.spacing * (bar.children.length - 1) - bar.vPadding * 2);
        }

        const mySection = parent?.parent;
        const otherInSection = section => {
            let size = 0;
            let count = 0;
            for (let i = 0; i < section.count; i++) {
                const w = section.itemAt(i);
                if (!w || !w.visible || w.entryId === "spacer" || w.item === this)
                    continue;
                size += isHorizontal ? (w.item?.implicitWidth ?? w.width) : (w.item?.nonAnimHeight ?? w.height);
                count++;
            }
            return size + bar.spacing * count;
        };

        const sectionLen = section => {
            if (!section || section.count === 0)
                return 0;
            return isHorizontal ? section.width : section.height;
        };

        const startSec = sections[0];
        const centerSec = sections[1];
        const endSec = sections[2];
        const others = mySection ? otherInSection(mySection) : 0;

        let available;
        if (mySection === centerSec) {
            // Center section is anchored to the bar midpoint, so it is bounded symmetrically by the taller end section.
            const maxEdge = Math.max(sectionLen(startSec), sectionLen(endSec));
            available = barLen - 2 * (maxEdge + bar.vPadding + bar.spacing) - others;
        } else if (mySection === startSec) {
            const centerLen = sectionLen(centerSec);
            available = centerLen > 0
                ? (barLen - centerLen) / 2 - bar.vPadding - bar.spacing - others
                : barLen - sectionLen(endSec) - bar.vPadding * 2 - bar.spacing - others;
        } else if (mySection === endSec) {
            const centerLen = sectionLen(centerSec);
            available = centerLen > 0
                ? (barLen - centerLen) / 2 - bar.vPadding - bar.spacing - others
                : barLen - sectionLen(startSec) - bar.vPadding * 2 - bar.spacing - others;
        } else {
            available = barLen - bar.vPadding * 2 - others;
        }

        return Math.max(0, Math.floor(available));
    }
    property Title current: text1

    function levenshteinGreaterThan(first: string, second: string, threshold: int): bool {
        if (Math.abs(first.length - second.length) > threshold)
            return true;
        if (first === second)
            return false;

        const rows = first.length;
        const columns = second.length;
        const beyond = threshold + 1;

        let previous = new Array(columns + 1).fill(beyond);
        let current = new Array(columns + 1).fill(beyond);

        for (let j = 0; j <= Math.min(columns, threshold); j++)
            previous[j] = j;

        for (let i = 1; i <= rows; i++) {
            const start = Math.max(1, i - threshold);
            const end = Math.min(columns, i + threshold);

            current[0] = Math.min(i, beyond);
            if (start > 1)
                current[start - 1] = beyond;

            let minDistance = current[0];

            for (let j = start; j <= end; j++) {
                const substitutionCost = first[i - 1] === second[j - 1] ? 0 : 1;
                current[j] = Math.min(current[j - 1] + 1, previous[j] + 1, previous[j - 1] + substitutionCost);
                minDistance = Math.min(minDistance, current[j]);
            }

            if (minDistance > threshold)
                return true;

            if (end < columns)
                current[end + 1] = beyond;

            const swap = previous;
            previous = current;
            current = swap;
        }

        return previous[columns] > threshold;
    }

    clip: true
    implicitWidth: isHorizontal ? (icon.implicitWidth + current.width + current.anchors.leftMargin) : Math.max(icon.implicitWidth, current.width)
    implicitHeight: isHorizontal ? Math.max(icon.implicitHeight, current.height) : (icon.implicitHeight + current.height + current.anchors.topMargin)

    Loader {
        asynchronous: true
        anchors.fill: parent
        active: !Config.bar.activeWindow.showOnHover

        sourceComponent: MouseArea {
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onPositionChanged: {
                const popouts = root.bar.popouts;
                if (popouts.hasCurrent && popouts.currentName !== "activewindow")
                    popouts.hasCurrent = false;
            }
            onClicked: {
                const popouts = root.bar.popouts;
                if (popouts.hasCurrent) {
                    popouts.hasCurrent = false;
                } else if (Hypr.activeToplevel) {
                    popouts.currentName = "activewindow";
                    popouts.currentCenter = root.isHorizontal ? root.mapToItem(root.bar, root.implicitWidth / 2, 0).x : root.mapToItem(root.bar, 0, root.implicitHeight / 2).y;
                    popouts.hasCurrent = true;
                }
            }
        }
    }

    MaterialIcon {
        id: icon

        anchors.horizontalCenter: root.isHorizontal ? undefined : parent.horizontalCenter
        anchors.verticalCenter: root.isHorizontal ? parent.verticalCenter : undefined

        animate: true
        text: Icons.getAppCategoryIcon(Hypr.activeToplevel?.lastIpcObject.class, "desktop_windows")
        color: root.colour
    }

    Title {
        id: text1
    }

    Title {
        id: text2
    }

    TextMetrics {
        id: metrics

        text: root.windowTitle
        font: root.Tokens.font.body.builders.small.letterSpacing(1.4).build()
        elide: Qt.ElideRight
        elideWidth: Math.max(0, root.maxSize - (root.isHorizontal ? icon.width : icon.height) - Tokens.spacing.small)

        onTextChanged: {
            root.animateTitleChange = root.levenshteinGreaterThan(root.current.text, elidedText, 2);
            const next = root.current === text1 ? text2 : text1;
            next.text = elidedText;
            root.current = next;
        }
        onElideWidthChanged: root.current.text = elidedText
    }

    Behavior on implicitHeight {
        enabled: !root.isHorizontal

        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on implicitWidth {
        enabled: root.isHorizontal

        Anim {
            type: Anim.DefaultSpatial
        }
    }

    component Title: Item {
        id: textContainer

        property alias text: styledText.text

        width: root.isHorizontal ? styledText.implicitWidth : styledText.implicitHeight
        height: root.isHorizontal ? styledText.implicitHeight : styledText.implicitWidth

        anchors.horizontalCenter: root.isHorizontal ? undefined : icon.horizontalCenter
        anchors.verticalCenter: root.isHorizontal ? icon.verticalCenter : undefined
        anchors.top: root.isHorizontal ? undefined : icon.bottom
        anchors.topMargin: root.isHorizontal ? 0 : Tokens.spacing.small
        anchors.left: root.isHorizontal ? icon.right : undefined
        anchors.leftMargin: root.isHorizontal ? Tokens.spacing.small : 0

        opacity: root.current === this ? 1 : 0

        StyledText {
            id: styledText

            anchors.centerIn: parent

            font.pointSize: metrics.font.pointSize
            font.family: metrics.font.family
            font.letterSpacing: metrics.font.letterSpacing
            color: root.colour

            rotation: root.isHorizontal ? 0 : (root.Config.bar.activeWindow.inverted ? 270 : 90)
        }

        Behavior on opacity {
            enabled: root.animateTitleChange

            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
