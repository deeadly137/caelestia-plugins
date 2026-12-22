// Launcher results for the clipboard history: choosing a clip copies it, and buttons on its row star or
// delete it.
pragma ComponentBehavior: Bound

import QtQuick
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
    readonly property string actionDescription: "Search, copy, star and delete clipboard entries"
    readonly property string actionIcon: "content_paste"
    readonly property int limit: Math.max(1, Number(root.settings?.clipboard?.historySize) || 20)

    // The stars that sort first. Read once per launcher open, so a clip doesn't move away while it is
    // being starred. A plain object, because `query()` runs in a binding and must not trigger it again.
    readonly property var session: ({
            pinned: null
        })

    // Shown by the launcher next to the results: the selected image, or the whole text of a clip (the
    // rows only have its first 100 characters). In this file and not its own, because a running shell
    // can't load a file an update adds.
    readonly property Component preview: root.settings?.clipboard?.showPreview ?? true ? previewComponent : null
    readonly property Component previewComponent: Component {
        ClippingRectangle {
            id: pane

            property var result: null

            readonly property var clip: pane.result?.clip ?? null
            readonly property int clipId: Number(pane.clip?.id ?? -1)

            // What `output` was decoded from. The last preview stays up until the next one is ready.
            property var shownClip: null
            readonly property int decodedId: Number(shownClip?.id ?? -1)
            readonly property bool decodedImage: shownClip?.isImage ?? false
            property string output: ""

            // Twice the pane, for sharp scaling without keeping a full screenshot in memory, but no
            // larger than the image is. From cliphist's `[[ binary data 2 MiB png 1600x1200 ]]`.
            readonly property size imageSize: {
                const max = pane.implicitWidth * 2;
                const dims = String(pane.shownClip?.preview ?? "").match(/ (\d+)x(\d+) \]\]$/);
                return dims ? Qt.size(Math.min(max, dims[1]), Math.min(max, dims[2])) : Qt.size(max, max);
            }

            function decode(): void {
                if (!pane.clip || decoder.running || pane.decodedId === pane.clipId)
                    return;
                decoder.clip = pane.clip;
                // Images go straight into a data URL, so nothing from the clipboard is written to disk
                const filter = pane.clip.isImage ? "base64 -w0" : pane.clip.utf16 ? "iconv -f UTF-16LE -t UTF-8 | head -c 20000" : "head -c 20000";
                decoder.command = ["sh", "-c", `cliphist decode ${pane.clipId} | ${filter}`];
                decoder.running = true;
            }

            implicitWidth: 360
            implicitHeight: 360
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

            Image {
                id: image

                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - Tokens.padding.medium * 2)
                height: Math.min(implicitHeight, parent.height - Tokens.padding.medium * 2)
                visible: pane.decodedImage
                asynchronous: true
                cache: false
                retainWhileLoading: true
                fillMode: Image.PreserveAspectFit
                sourceSize: pane.imageSize
                source: pane.decodedImage && pane.output ? `data:image;base64,${pane.output}` : ""
            }

            Column {
                anchors.centerIn: parent
                visible: pane.decodedImage && (image.status === Image.Error || !pane.output)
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

            StyledFlickable {
                id: textView

                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                visible: !pane.decodedImage
                contentHeight: fullText.implicitHeight
                clip: true

                StyledScrollBar.vertical: StyledScrollBar {
                    flickable: textView
                }

                StyledText {
                    id: fullText

                    width: textView.width - Tokens.padding.small
                    text: pane.decodedImage ? "" : pane.output
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    onTextChanged: textView.contentY = 0
                }
            }
        }
    }

    function query(text: string): var {
        const store = root.store;
        if (!store)
            return [];

        store.refresh(false);
        Qt.callLater(store.claimKeybind);

        const needle = String(text ?? "").trim().toLowerCase();
        const favourites = new Set(Array.isArray(store.favouriteClips) ? store.favouriteClips.map(String) : []);
        if (store.favouritesLoaded)
            root.session.pinned = root.session.pinned ?? favourites;
        const pinned = root.session.pinned ?? favourites;
        const items = Array.isArray(store.items) ? store.items : [];
        const favs = [];
        const rest = [];

        for (const item of items) {
            if (item.isImage && !(root.settings?.clipboard?.showImages ?? true))
                continue;
            if (needle.length > 0 && item.preview.toLowerCase().indexOf(needle) < 0)
                continue;

            if (pinned.has(String(item.id)))
                favs.push(item);
            else
                rest.push(item);
        }

        return favs.concat(rest).slice(0, root.limit).map(item => root.result(item, favourites.has(String(item.id))));
    }

    function result(item: var, favourite: bool): var {
        const kind = root.kind(item);
        return {
            name: root.label(item),
            description: kind.description,
            icon: kind.icon,
            clip: item,
            activate: () => root.copy(item),
            actions: [
                {
                    icon: "star",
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

    function label(item: var): string {
        if (item.isImage) {
            const dims = String(item.preview).match(/(\d+)x(\d+)/);
            return dims ? `Image ${dims[1]}×${dims[2]}` : "Image";
        }

        const text = String(item.preview).replace(/\s+/g, " ").trim();
        return text.length > 80 ? text.slice(0, 79) + "…" : text;
    }

    // What a clip is, for the row's subtitle and icon: "PNG image · 2 MiB", "Link · example.com",
    // "Text · 12 words", …
    function kind(item: var): var {
        const text = String(item.preview).trim();

        if (item.isImage) {
            // cliphist's placeholder: `[[ binary data 2 MiB png 1600x1200 ]]`
            const meta = text.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "");
            const m = meta.match(/^(.+?)\s+([a-z0-9+.-]+)\s+\d+x\d+$/i);
            return {
                icon: "image",
                description: m ? `${m[2].toUpperCase()} image · ${m[1]}` : "Image"
            };
        }

        const link = text.match(/^(?:blob:)?([a-z][a-z0-9+.-]*):\/\/([^\/\s?#]+)\S*$/i);
        if (link)
            return {
                icon: "link",
                description: `Link · ${link[2].replace(/^www\./, "")}`
            };
        if (/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(text))
            return {
                icon: "mail",
                description: "Email address"
            };
        if (/^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(text))
            return {
                icon: "palette",
                description: "Colour"
            };
        if (/^(~|\.{0,2})\/\S+$/.test(text))
            return {
                icon: "folder",
                description: "Path"
            };

        // cliphist cuts previews at 100 characters
        const words = text.split(/\s+/).filter(word => word.length > 0).length;
        return {
            icon: "notes",
            description: text.length >= 100 ? "Long text" : words === 1 ? "Text · 1 word" : `Text · ${words} words`
        };
    }

    function copy(item: var): void {
        // UTF-16 clips (see ClipboardStore.parse) are converted, or they paste as garbage
        const decode = `cliphist decode ${Number(item.id)}` + (item.utf16 ? " | iconv -f UTF-16LE -t UTF-8" : "");
        Quickshell.execDetached(["sh", "-c", `${decode} | wl-copy`]);
        Toaster.toast("Copied to clipboard", root.label(item), "content_paste");
    }

    // The launcher loads providers again every time it opens, so refresh once per open. The store
    // keeps the listing between opens; `force` makes it current after a copy elsewhere.
    Component.onCompleted: if (root.store)
        root.store.refresh(true)

    onStoreChanged: if (root.store)
        root.store.refresh(true)
}
