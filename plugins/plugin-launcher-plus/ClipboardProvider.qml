// Launcher results for the clipboard history: choosing a clip copies it, row buttons pin or
// delete it, an optional footer provides category filters and clear-unpinned, and an optional
// preview pane shows images, colours, links, or full text with quick actions.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Caelestia
import Caelestia.Config
import Caelestia.Plugins
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services

QtObject {
    id: root

    required property SettingsObject settings

    readonly property var store: Hooks.value("clipboard.store")
    readonly property string action: root.settings?.clipboard?.action ?? "clipboard"
    readonly property string actionDescription: "Search, copy, pin and delete clipboard entries"
    readonly property string actionIcon: "content_paste"
    readonly property int limit: Math.max(1, Number(root.settings?.clipboard?.historySize) || 20)
    readonly property bool showImages: root.settings?.clipboard?.showImages ?? true
    readonly property bool showThumbnails: root.settings?.clipboard?.showThumbnails ?? true
    readonly property bool showFilters: root.settings?.clipboard?.showFilters ?? true
    readonly property bool richPreview: root.settings?.clipboard?.richPreview ?? true

    property string activeFilter: "all"

    readonly property var filterDefs: [
        {
            id: "all",
            label: "All"
        },
        {
            id: "text",
            label: "Text"
        },
        {
            id: "images",
            label: "Images"
        },
        {
            id: "pinned",
            label: "Pinned"
        }
    ]

    readonly property var counts: {
        const store = root.store;
        if (!store)
            return {
                all: 0,
                text: 0,
                images: 0,
                pinned: 0,
                unpinned: 0
            };

        void store.revision;
        const items = Array.isArray(store.items) ? store.items : [];
        const favourites = new Set(Array.isArray(store.favouriteClips) ? store.favouriteClips.map(String) : []);
        let all = 0;
        let text = 0;
        let images = 0;
        let pinned = 0;

        for (const item of items) {
            if (item.isImage && !root.showImages)
                continue;
            all++;
            if (item.isImage)
                images++;
            else
                text++;
            if (favourites.has(String(item.id)))
                pinned++;
        }

        return {
            all: all,
            text: text,
            images: images,
            pinned: pinned,
            unpinned: Math.max(0, all - pinned)
        };
    }

    // The pins that sort first. Read once per launcher open, so a clip doesn't move away while it
    // is being pinned. A plain object, because `query()` runs in a binding and must not trigger it
    // again.
    readonly property var session: ({
            pinned: null
        })

    function cycleFilter(delta: int): void {
        const defs = root.filterDefs;
        const idx = Math.max(0, defs.findIndex(f => f.id === root.activeFilter));
        const next = (idx + delta + defs.length) % defs.length;
        root.activeFilter = defs[next].id;
    }

    // Filter tabs (`All`, `Text`, `Images`, `Pinned`) and 2-click Clear Unpinned button shown
    // below the list when `showFilters` is enabled.
    readonly property Component footer: root.showFilters ? footerComponent : null
    readonly property Component footerComponent: Component {
        Item {
            id: footerBar

            property var screenState: null
            property bool confirmClear: false
            property bool tabsReady: false

            implicitHeight: Math.max(tabsRow.implicitHeight + 10, clearBtn.implicitHeight)

            Component.onCompleted: Qt.callLater(() => footerBar.tabsReady = true)

            Timer {
                id: confirmReset

                interval: 3500
                onTriggered: footerBar.confirmClear = false
            }

            Item {
                anchors.left: parent.left
                anchors.right: clearBtn.visible ? clearBtn.left : parent.right
                anchors.rightMargin: clearBtn.visible ? Tokens.spacing.small : 0
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: tabsRow.implicitHeight + 8

                Row {
                    id: tabsRow

                    spacing: Tokens.spacing.small

                    Repeater {
                        id: tabsRepeater

                        model: root.filterDefs

                        delegate: Item {
                            id: tab

                            required property var modelData
                            required property int index

                            readonly property bool current: root.activeFilter === tab.modelData.id
                            readonly property int badgeCount: root.counts[tab.modelData.id] ?? 0

                            implicitWidth: tabLabelRow.implicitWidth + Tokens.padding.small * 2
                            implicitHeight: tabLabelRow.implicitHeight + Tokens.padding.extraSmall * 2

                            CustomMouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                function onWheel(event: WheelEvent): void {
                                    if (event.angleDelta.y < 0 || event.angleDelta.x < 0)
                                        root.cycleFilter(1);
                                    else if (event.angleDelta.y > 0 || event.angleDelta.x > 0)
                                        root.cycleFilter(-1);
                                }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: Tokens.rounding.medium
                                    color: tab.current ? Colours.palette.primary : Colours.palette.onSurface
                                    onClicked: root.activeFilter = tab.modelData.id
                                }
                            }

                            Row {
                                id: tabLabelRow

                                anchors.centerIn: parent
                                spacing: 4

                                StyledText {
                                    text: tab.modelData.label
                                    color: tab.current ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                                    font: Tokens.font.label.large
                                }

                                StyledText {
                                    visible: tab.badgeCount > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(tab.badgeCount)
                                    color: tab.current ? Qt.alpha(Colours.palette.primary, 0.78) : Colours.palette.outline
                                    font: Tokens.font.label.small
                                }
                            }
                        }
                    }
                }

                Item {
                    id: indicator

                    readonly property int currentIndex: Math.max(0, root.filterDefs.findIndex(t => t.id === root.activeFilter))
                    readonly property Item currentTab: tabsRepeater.itemAt(currentIndex)

                    anchors.top: tabsRow.bottom
                    anchors.topMargin: 3
                    implicitWidth: currentTab ? currentTab.implicitWidth : 0
                    implicitHeight: 3
                    x: currentTab ? tabsRow.x + currentTab.x : 0
                    clip: true

                    StyledRect {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        implicitHeight: parent.implicitHeight * 2
                        color: Colours.palette.primary
                        radius: Tokens.rounding.full
                    }

                    Behavior on x {
                        enabled: footerBar.tabsReady

                        Anim {}
                    }

                    Behavior on implicitWidth {
                        enabled: footerBar.tabsReady

                        Anim {}
                    }
                }
            }

            IconButton {
                id: clearBtn

                visible: (root.counts.unpinned ?? 0) > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                isRound: true
                isToggle: false
                checked: footerBar.confirmClear
                type: IconButton.Filled
                icon: footerBar.confirmClear ? "delete_forever" : "delete_sweep"
                font: Tokens.font.icon.small
                padding: Tokens.padding.extraSmall + 1
                checkedRadius: Tokens.rounding.small
                inactiveColour: "transparent"
                inactiveOnColour: Colours.palette.onSurfaceVariant
                activeColour: Colours.palette.errorContainer
                activeOnColour: Colours.palette.onErrorContainer
                onClicked: {
                    if (!footerBar.confirmClear) {
                        footerBar.confirmClear = true;
                        confirmReset.restart();
                    } else {
                        confirmReset.stop();
                        footerBar.confirmClear = false;
                        root.store?.clearUnpinned();
                    }
                }
            }
        }
    }

    // Shown by the launcher next to the results: the selected image, colour, URL, or full text
    // (the rows only have the first 100 characters). Kept in this file because a running shell
    // can't load a new file added by an update.
    readonly property Component preview: root.settings?.clipboard?.showPreview ?? true ? previewComponent : null
    readonly property Component previewComponent: Component {
        ClippingRectangle {
            id: pane

            property var result: null
            property var screenState: null

            readonly property var clip: pane.result?.clip ?? null
            readonly property var meta: pane.result?.meta ?? null
            readonly property int clipId: Number(pane.clip?.id ?? -1)
            readonly property bool isPinned: {
                const favs = root.store?.favouriteClips;
                return Array.isArray(favs) && pane.clipId >= 0 && favs.includes(String(pane.clipId));
            }
            readonly property string cachedThumb: {
                void root.store?.thumbRevision;
                return root.showThumbnails && pane.clip?.isImage ? (root.store?.cachedThumbUrl(pane.clip) ?? "") : "";
            }

            // What `output` was decoded from. The last preview stays up until the next one is ready.
            property var shownClip: null
            readonly property int decodedId: Number(shownClip?.id ?? -1)
            readonly property bool decodedImage: shownClip?.isImage ?? false
            property string output: ""

            readonly property string effectiveImageSource: {
                if (!pane.clip?.isImage)
                    return "";
                if (pane.cachedThumb.length > 0)
                    return pane.cachedThumb;
                if (pane.decodedImage && pane.decodedId === pane.clipId && pane.output.length > 0)
                    return `data:image;base64,${pane.output}`;
                return "";
            }

            // Twice the pane, for sharp scaling without keeping a full screenshot in memory, but no
            // larger than the image is. From cliphist's `[[ binary data 2 MiB png 1600x1200 ]]`.
            readonly property size imageSize: {
                const max = pane.implicitWidth * 2;
                const dims = String(pane.clip?.preview ?? pane.shownClip?.preview ?? "").match(/ (\d+)x(\d+) \]\]$/);
                return dims ? Qt.size(Math.min(max, dims[1]), Math.min(max, dims[2])) : Qt.size(max, max);
            }

            readonly property bool isColour: root.richPreview && pane.meta?.type === "colour" && Boolean(pane.meta?.colour)
            readonly property bool isLink: root.richPreview && pane.meta?.type === "link" && Boolean(pane.meta?.url)
            readonly property bool isCode: root.richPreview && !pane.clip?.isImage && root.looksLikeCode(pane.decodedImage ? "" : pane.output)

            readonly property string headerBadgeText: {
                if (!pane.clip)
                    return "";
                if (pane.clip.isImage) {
                    const parts = [];
                    if (pane.meta?.size)
                        parts.push(pane.meta.size);
                    if (pane.meta?.dims)
                        parts.push(pane.meta.dims);
                    return parts.join(" · ") || "Image";
                }
                if (pane.isColour)
                    return "HEX · RGB · HSL";
                if (pane.isLink)
                    return pane.meta?.host ?? "Link";
                const text = pane.decodedImage ? "" : pane.output;
                const len = text.length > 0 ? text.length : String(pane.clip.preview ?? "").length;
                return len === 1 ? "1 char" : `${len} chars`;
            }

            function decode(): void {
                if (!pane.clip || decoder.running || pane.decodedId === pane.clipId)
                    return;
                // Reuse already-decoded tmpfs thumbnail for images instead of decoding twice.
                if (pane.clip.isImage && pane.cachedThumb.length > 0) {
                    pane.shownClip = pane.clip;
                    pane.output = "";
                    return;
                }
                decoder.clip = pane.clip;
                // Images go straight into a data URL when thumbnails are disabled
                const filter = pane.clip.isImage ? "base64 -w0" : pane.clip.utf16 ? "iconv -f UTF-16LE -t UTF-8 | head -c 20000" : "head -c 20000";
                decoder.command = ["sh", "-c", `cliphist decode ${pane.clipId} | ${filter}`];
                decoder.running = true;
            }

            implicitWidth: root.richPreview ? 400 : 360
            implicitHeight: root.richPreview ? 380 : 360
            radius: Tokens.rounding.large
            color: Colours.tPalette.surfaceContainer

            onClipIdChanged: debounce.restart()
            Component.onCompleted: pane.decode()

            // Holding an arrow key should not decode every clip on the way
            Timer {
                id: debounce

                interval: 40
                onTriggered: pane.decode()
            }

            Process {
                id: decoder

                property var clip: null

                stdout: StdioCollector {
                    onStreamFinished: {
                        // Or an image would be read as text (or the reverse) for a moment
                        if (pane.decodedImage !== decoder.clip.isImage)
                            pane.output = "";
                        pane.shownClip = decoder.clip;
                        pane.output = text;
                    }
                }

                // The selection may have moved on meanwhile
                onExited: debounce.restart()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                // 1. Header bar (rich mode)
                RowLayout {
                    visible: root.richPreview && pane.clip !== null
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledRect {
                        implicitWidth: 32
                        implicitHeight: 32
                        radius: Tokens.rounding.medium
                        color: Colours.tPalette.surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: pane.meta?.icon ?? "notes"
                            color: Colours.palette.onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                        }
                    }

                    StyledRect {
                        visible: pane.isPinned
                        implicitWidth: 32
                        implicitHeight: 32
                        radius: Tokens.rounding.medium
                        color: Qt.alpha(Colours.palette.primary, 0.16)

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "keep"
                            fill: 1
                            color: Colours.palette.primary
                            fontStyle: Tokens.font.icon.small
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledRect {
                        visible: pane.headerBadgeText.length > 0
                        implicitWidth: badgeLabel.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: 28
                        radius: Tokens.rounding.full
                        color: Colours.tPalette.surfaceContainerHigh

                        StyledText {
                            id: badgeLabel

                            anchors.centerIn: parent
                            text: pane.headerBadgeText
                            font: Tokens.font.label.medium
                            color: Colours.palette.onSurfaceVariant
                        }
                    }
                }

                // 2. Main preview area
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Image preview
                    ClippingRectangle {
                        anchors.fill: parent
                        visible: Boolean(pane.clip?.isImage)
                        radius: Tokens.rounding.medium
                        color: Colours.tPalette.surfaceContainerLow

                        Image {
                            id: image

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - Tokens.padding.small * 2)
                            height: Math.min(implicitHeight, parent.height - Tokens.padding.small * 2)
                            asynchronous: true
                            cache: false
                            retainWhileLoading: true
                            fillMode: Image.PreserveAspectFit
                            sourceSize: pane.imageSize
                            source: pane.effectiveImageSource
                        }

                        Column {
                            anchors.centerIn: parent
                            visible: image.status === Image.Error || (!decoder.running && !debounce.running && pane.decodedId === pane.clipId && pane.effectiveImageSource.length === 0)
                            spacing: Tokens.spacing.small

                            MaterialIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "broken_image"
                                color: Colours.palette.onSurfaceVariant
                                fontStyle: Tokens.font.icon.extraLarge
                            }

                            StyledText {
                                text: "Can't preview this image"
                                color: Colours.palette.onSurfaceVariant
                            }
                        }
                    }

                    // Colour preview (rich mode)
                    ColumnLayout {
                        anchors.fill: parent
                        visible: pane.isColour
                        spacing: Tokens.spacing.medium

                        StyledRect {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Tokens.rounding.medium
                            color: pane.meta?.colour?.qcolor ?? "transparent"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.extraSmall

                            Repeater {
                                model: pane.meta?.colour?.formats ?? []

                                delegate: StyledRect {
                                    id: fmtRow

                                    required property var modelData

                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: Tokens.rounding.medium
                                    color: Colours.tPalette.surfaceContainerHigh

                                    StateLayer {
                                        radius: parent.radius
                                        onClicked: root.store?.copyText(fmtRow.modelData.value, `${fmtRow.modelData.tag}: ${fmtRow.modelData.value}`)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Tokens.padding.medium
                                        anchors.rightMargin: Tokens.padding.medium
                                        spacing: Tokens.spacing.small

                                        StyledText {
                                            text: fmtRow.modelData.tag
                                            font: Tokens.font.label.medium
                                            color: Colours.palette.primary
                                            Layout.preferredWidth: 38
                                        }

                                        StyledText {
                                            text: fmtRow.modelData.value
                                            font: Tokens.font.mono.small
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        MaterialIcon {
                                            text: "content_copy"
                                            color: Colours.palette.onSurfaceVariant
                                            fontStyle: Tokens.font.icon.small
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Link preview (rich mode)
                    StyledRect {
                        anchors.fill: parent
                        visible: pane.isLink
                        radius: Tokens.rounding.medium
                        color: Colours.tPalette.surfaceContainerLow

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Tokens.padding.large
                            spacing: Tokens.spacing.small

                            StyledText {
                                text: pane.meta?.host ?? ""
                                font: Tokens.font.label.large
                                color: Colours.palette.primary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            StyledFlickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentHeight: urlText.implicitHeight
                                clip: true

                                StyledText {
                                    id: urlText

                                    width: parent.width
                                    text: pane.decodedImage ? "" : (pane.output || pane.meta?.url || "")
                                    font: Tokens.font.mono.small
                                    color: Colours.palette.onSurface
                                    wrapMode: Text.WrapAnywhere
                                }
                            }
                        }
                    }

                    // Text / code preview
                    StyledFlickable {
                        id: textView

                        anchors.fill: parent
                        anchors.margins: root.richPreview ? Tokens.padding.small : Tokens.padding.medium
                        visible: !Boolean(pane.clip?.isImage) && !pane.isColour && !pane.isLink
                        contentHeight: fullText.implicitHeight
                        clip: true

                        StyledScrollBar.vertical: StyledScrollBar {
                            flickable: textView
                        }

                        StyledText {
                            id: fullText

                            width: textView.width - Tokens.padding.small
                            text: pane.decodedImage ? "" : pane.output
                            font: pane.isCode ? Tokens.font.mono.small : Tokens.font.body.medium
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            onTextChanged: textView.contentY = 0
                        }
                    }
                }

                // 3. Action bar (rich mode)
                RowLayout {
                    visible: root.richPreview && pane.clip !== null
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    IconButton {
                        type: IconButton.Filled
                        icon: "content_copy"
                        onClicked: {
                            root.copy(pane.clip);
                            if (pane.screenState)
                                pane.screenState.launcher = false;
                        }
                    }

                    IconButton {
                        type: IconButton.Tonal
                        icon: "content_paste_go"
                        onClicked: {
                            root.store?.paste(pane.clip);
                            if (pane.screenState)
                                pane.screenState.launcher = false;
                        }
                    }

                    IconButton {
                        visible: pane.isLink
                        type: IconButton.Tonal
                        icon: "open_in_new"
                        onClicked: {
                            const url = (pane.decodedImage ? "" : pane.output.trim()) || pane.meta?.url || "";
                            if (url)
                                Quickshell.execDetached(["xdg-open", url]);
                            if (pane.screenState)
                                pane.screenState.launcher = false;
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    IconButton {
                        type: IconButton.Tonal
                        icon: "keep"
                        label.fill: pane.isPinned ? 1 : 0
                        inactiveColour: pane.isPinned ? Qt.alpha(Colours.palette.primary, 0.2) : Colours.tPalette.surfaceContainerHigh
                        inactiveOnColour: pane.isPinned ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                        onClicked: root.store?.toggleFavourite(pane.clip.id)
                    }

                    IconButton {
                        type: IconButton.Tonal
                        icon: "delete"
                        inactiveColour: Colours.palette.errorContainer
                        inactiveOnColour: Colours.palette.onErrorContainer
                        onClicked: root.store?.remove(pane.clip.id)
                    }
                }
            }
        }
    }

    function query(text: string): var {
        const store = root.store;
        if (!store)
            return [];

        void store.revision;
        void store.thumbRevision;
        store.refresh(false);
        Qt.callLater(store.claimKeybind);

        const needle = String(text ?? "").trim().toLowerCase();
        const favourites = new Set(Array.isArray(store.favouriteClips) ? store.favouriteClips.map(String) : []);
        if (store.favouritesLoaded)
            root.session.pinned = root.session.pinned ?? favourites;
        const pinned = root.session.pinned ?? favourites;
        const items = Array.isArray(store.items) ? store.items : [];
        const filter = root.showFilters ? root.activeFilter : "all";
        const favs = [];
        const rest = [];

        for (const item of items) {
            if (item.isImage && !root.showImages)
                continue;
            const isPinned = favourites.has(String(item.id));
            if (filter === "text" && item.isImage)
                continue;
            if (filter === "images" && !item.isImage)
                continue;
            if (filter === "pinned" && !isPinned)
                continue;
            if (needle.length > 0 && item.preview.toLowerCase().indexOf(needle) < 0)
                continue;

            if (pinned.has(String(item.id)))
                favs.push(item);
            else
                rest.push(item);
        }

        const visible = favs.concat(rest).slice(0, root.limit);
        if (root.showThumbnails) {
            const images = visible.filter(item => item.isImage);
            if (images.length > 0)
                Qt.callLater(() => store.queueThumbnails(images));
        }

        return visible.map(item => root.result(item, favourites.has(String(item.id))));
    }

    function result(item: var, favourite: bool): var {
        const meta = root.classify(item);
        const thumb = root.showThumbnails && item.isImage ? (root.store?.cachedThumbUrl(item) ?? "") : "";
        return {
            name: root.label(item, meta),
            description: meta.description,
            icon: meta.icon,
            thumbnail: thumb,
            clip: item,
            meta: meta,
            activate: () => root.copy(item),
            actions: [
                {
                    icon: "keep",
                    active: favourite,
                    shortcut: "Ctrl+S",
                    run: () => root.store?.toggleFavourite(item.id)
                },
                {
                    icon: "delete",
                    shortcut: "Ctrl+D",
                    run: () => root.store?.remove(item.id)
                }
            ]
        };
    }

    function label(item: var, meta: var): string {
        if (item.isImage) {
            if (meta?.format && meta?.dims)
                return `${meta.format} · ${meta.dims}`;
            const dims = String(item.preview).match(/(\d+)x(\d+)/);
            return dims ? `Image · ${dims[1]}×${dims[2]}` : "Image";
        }

        const text = String(item.preview).replace(/\s+/g, " ").trim();
        return text.length > 80 ? text.slice(0, 79) + "…" : text;
    }

    function parseColour(text: string): var {
        const s = String(text ?? "").trim();
        const hex = s.match(/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i);
        if (!hex)
            return null;

        let h = hex[1];
        if (h.length === 3)
            h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
        const r = parseInt(h.slice(0, 2), 16);
        const g = parseInt(h.slice(2, 4), 16);
        const b = parseInt(h.slice(4, 6), 16);
        const rn = r / 255;
        const gn = g / 255;
        const bn = b / 255;
        const max = Math.max(rn, gn, bn);
        const min = Math.min(rn, gn, bn);
        const l = (max + min) / 2;
        let hue = 0;
        let sat = 0;
        if (max !== min) {
            const d = max - min;
            sat = l > 0.5 ? d / (2 - max - min) : d / (max + min);
            if (max === rn)
                hue = ((gn - bn) / d + (gn < bn ? 6 : 0)) / 6;
            else if (max === gn)
                hue = ((bn - rn) / d + 2) / 6;
            else
                hue = ((rn - gn) / d + 4) / 6;
        }
        const hexStr = `#${h.slice(0, 6).toUpperCase()}`;
        const rgbStr = `rgb(${r}, ${g}, ${b})`;
        const hslStr = `hsl(${Math.round(hue * 360)}, ${Math.round(sat * 100)}%, ${Math.round(l * 100)}%)`;
        return {
            qcolor: hexStr,
            formats: [
                {
                    tag: "HEX",
                    value: hexStr
                },
                {
                    tag: "RGB",
                    value: rgbStr
                },
                {
                    tag: "HSL",
                    value: hslStr
                }
            ]
        };
    }

    function looksLikeCode(text: string): bool {
        if (!text || text.length < 12)
            return false;
        const lines = text.split("\n");
        if (lines.length >= 2 && /^\s*(import |function |const |let |var |class |def |fn |pub |#include|if \(|for \(|return |\{|\})/.test(text))
            return true;
        return /[;{}]\s*\n/.test(text);
    }

    // Classifies a clip for row subtitle, icon, and rich preview metadata.
    function classify(item: var): var {
        const text = String(item.preview).trim();

        if (item.isImage) {
            // cliphist's placeholder: `[[ binary data 2 MiB png 1600x1200 ]]`
            const meta = text.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "");
            const m = meta.match(/^(.+?)\s+([a-z0-9+.-]+)\s+(\d+x\d+)$/i);
            const size = m ? m[1] : "";
            const format = m ? m[2].toUpperCase() : "";
            const dims = m ? m[3].replace("x", "×") : "";
            return {
                type: "image",
                icon: "image",
                format: format,
                size: size,
                dims: dims,
                description: size || "Image"
            };
        }

        const link = text.match(/^(?:blob:)?([a-z][a-z0-9+.-]*):\/\/([^\/\s?#]+)\S*$/i);
        if (link) {
            const host = link[2].replace(/^www\./, "");
            return {
                type: "link",
                icon: "link",
                host: host,
                url: text,
                description: `Link · ${host}`
            };
        }

        if (/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(text))
            return {
                type: "email",
                icon: "mail",
                description: "Email address"
            };

        const colour = root.parseColour(text);
        if (colour)
            return {
                type: "colour",
                icon: "palette",
                colour: colour,
                description: `Colour · ${colour.formats[0].value}`
            };

        if (/^(~|\.{0,2})\/\S+$/.test(text))
            return {
                type: "path",
                icon: "folder",
                description: "Path"
            };

        // cliphist cuts previews at 100 characters
        const words = text.split(/\s+/).filter(word => word.length > 0).length;
        return {
            type: "text",
            icon: "notes",
            description: text.length >= 100 ? "Long text" : words === 1 ? `${text.length} chars` : `Text · ${words} words`
        };
    }

    function copy(item: var): void {
        const store = root.store;
        if (!store || !item)
            return;
        Quickshell.execDetached(["sh", "-c", store.copyCommand(item)]);
        Toaster.toast("Copied to clipboard", root.label(item, root.classify(item)), "content_paste");
    }

    // The launcher loads providers again every time it opens, so refresh once per open. The store
    // keeps the listing between opens; `force` makes it current after a copy elsewhere.
    Component.onCompleted: if (root.store)
        root.store.refresh(true)

    onStoreChanged: if (root.store)
        root.store.refresh(true)
}
