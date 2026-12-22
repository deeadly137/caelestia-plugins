// One editable picture of the shell (from vacuited's shell, GPL-3.0).
//
// Choosing a file copies it into ~/.local/share/caelestia/assets and points the option at that
// copy; the shell's own assets are never written to. Setting `targetPath` makes the row manage
// that file directly instead of an option: the profile picture is ~/.face, not an option, so the
// chosen file replaces it in place.
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia
import Caelestia.Config
import Caelestia.Models
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus.common

ConnectedRect {
    id: root

    required property string label
    required property string subtext

    // A file managed in place (profile picture)
    property string targetPath
    // Or an option: its key (names the copy), value and default, and how to change it
    property string option
    property string value
    property string defaultValue
    property var write: null
    // Label for special values, e.g. { "": "Distro logo" }
    property var valueLabels: ({})

    property url previewSource
    // An item shown instead of the preview image (the Caelestia logo)
    property Component previewOverride: null
    property bool previewAnimated
    property list<string> filters: ["png", "jpg", "jpeg", "webp", "svg"]
    property string fallbackIcon: "broken_image"

    property bool filePresent
    property int revision

    readonly property string assetsDir: `${Paths.data}/assets`
    readonly property bool fileManaged: root.targetPath !== ""
    readonly property string targetDir: root.targetPath.slice(0, root.targetPath.lastIndexOf("/"))
    readonly property bool customized: root.fileManaged ? root.filePresent : root.value !== root.defaultValue
    // Loaded through a throwaway query so a replaced file is shown again
    readonly property url preview: {
        const source = root.fileManaged ? Qt.resolvedUrl(root.targetPath) : root.previewSource;
        return root.revision > 0 && String(source) !== "" ? `${source}?v=${root.revision}` : source;
    }
    readonly property bool useAnimatedPreview: root.previewAnimated && /\.(gif|webp|apng)(\?.*)?$/i.test(root.preview.toString())
    readonly property string sourceLabel: {
        if (root.fileManaged)
            return root.filePresent ? Paths.shortenHome(root.targetPath) : qsTr("None");
        if (root.value in root.valueLabels)
            return root.valueLabels[root.value];
        if (root.value === root.defaultValue)
            return qsTr("Shell default");
        if (!root.value)
            return qsTr("None");
        return Paths.shortenHome(root.value);
    }
    readonly property bool previewFailed: {
        if (root.previewOverride)
            return false;
        const status = root.useAnimatedPreview ? animatedPreview.status : staticPreview.status;
        return status === Image.Error || status === Image.Null;
    }

    function checkFile(): void {
        if (root.fileManaged)
            checkProcess.running = true;
    }

    // Copies the chosen file and points the option at it. The copy is named after the option, so
    // choosing again replaces it; a managed file is replaced in place instead.
    function choose(source: string): void {
        const dot = source.lastIndexOf(".");
        const ext = dot > source.lastIndexOf("/") ? source.slice(dot).toLowerCase() : "";
        const target = root.fileManaged ? root.targetPath : `${root.assetsDir}/${root.option}${ext}`;
        const dir = root.fileManaged ? root.targetDir : root.assetsDir;
        if (source === target)
            return;

        copyProcess.previous = !root.fileManaged && root.value.startsWith(`${root.assetsDir}/`) ? root.value : "";
        copyProcess.source = source;
        copyProcess.copyTarget = target;
        copyProcess.command = ["sh", "-c", 'mkdir -p "$1" && cp -- "$2" "$3" && chmod 644 "$3"', "sh", dir, source, target];
        copyProcess.running = true;
    }

    // Puts the default back, removing the copy if the option pointed at one
    function resetAsset(): void {
        if (root.fileManaged) {
            if (!CUtils.deleteFile(Qt.resolvedUrl(root.targetPath))) {
                Toaster.toast(qsTr("Could not reset the picture"), Paths.shortenHome(root.targetPath), "error");
                return;
            }
            root.filePresent = false;
            root.revision++;
            return;
        }

        if (root.value.startsWith(`${root.assetsDir}/`))
            CUtils.deleteFile(Qt.resolvedUrl(root.value));
        root.write?.(root.defaultValue);
        root.revision++;
    }

    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight + rowLayout.anchors.margins * 2

    onTargetPathChanged: root.checkFile()
    Component.onCompleted: root.checkFile()

    Process {
        id: checkProcess

        command: ["sh", "-c", 'test -f "$1"', "sh", root.targetPath]
        onExited: code => root.filePresent = code === 0
    }

    Process {
        id: copyProcess

        property string source
        property string copyTarget
        // The copy this option had before, removed once the new one is in place
        property string previous

        onExited: code => {
            if (code !== 0) {
                Toaster.toast(qsTr("Could not set the picture"), Paths.shortenHome(copyProcess.source), "error");
                return;
            }
            if (copyProcess.previous && copyProcess.previous !== copyProcess.copyTarget)
                CUtils.deleteFile(Qt.resolvedUrl(copyProcess.previous));

            if (root.fileManaged)
                root.filePresent = true;
            else
                root.write?.(copyProcess.copyTarget);
            root.revision++;
        }
    }

    FileDialog {
        id: dialog

        title: qsTr("Choose an image")
        filters: FileSystemModel.Files
        nameFilters: root.filters.map(ext => "*." + ext)
        onAccepted: path => root.choose(path)
    }

    RowLayout {
        id: rowLayout

        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        anchors.leftMargin: Tokens.padding.largeIncreased
        anchors.rightMargin: Tokens.padding.largeIncreased
        spacing: Tokens.spacing.medium

        ClipRect {
            implicitWidth: Tokens.padding.extraExtraLarge
            implicitHeight: Tokens.padding.extraExtraLarge
            radius: Tokens.rounding.large
            color: Colours.tPalette.surfaceContainerHigh

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: dialog.open()
            }

            Loader {
                anchors.fill: parent
                anchors.margins: Tokens.padding.small
                active: root.previewOverride !== null
                sourceComponent: root.previewOverride
            }

            Image {
                id: staticPreview

                anchors.fill: parent
                visible: !root.previewOverride && !root.useAnimatedPreview
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectFit
                sourceSize: Qt.size(Tokens.padding.extraExtraLarge * 2, Tokens.padding.extraExtraLarge * 2)
                source: root.previewOverride || root.useAnimatedPreview ? "" : root.preview
            }

            AnimatedImage {
                id: animatedPreview

                anchors.fill: parent
                visible: !root.previewOverride && root.useAnimatedPreview
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectFit
                source: !root.previewOverride && root.useAnimatedPreview ? root.preview : ""
            }

            MaterialIcon {
                anchors.centerIn: parent
                visible: root.previewFailed
                text: root.fallbackIcon
                color: Colours.palette.outline
                fontStyle: Tokens.font.icon.medium
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.label
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.subtext
                color: Colours.palette.outline
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.sourceLabel
                color: Colours.palette.outline
                font: Tokens.font.label.small
                elide: Text.ElideMiddle
            }
        }

        IconButton {
            icon: "folder_open"
            type: IconButton.Tonal
            onClicked: dialog.open()
        }

        IconButton {
            visible: root.customized
            icon: "restart_alt"
            type: IconButton.Tonal
            onClicked: root.resetAsset()
        }
    }
}
