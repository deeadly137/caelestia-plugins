// The plugin's Nexus page (settingsUi). Based on vacuited's FocusPanel
// (https://github.com/vacuited/shell, GPL-3.0); settings are the plugin's own, and history lives in
// the objects Focus.qml publishes as the `focus.state` hook value.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import Caelestia.Scheme
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

ColumnLayout {
    id: root

    required property var settings
    readonly property var focusState: Hooks.value("focus.state", null)
    readonly property var ledger: focusState?.ledger ?? null
    readonly property var screenTime: focusState?.screenTime ?? null
    readonly property var timer: focusState?.timer ?? null
    property bool confirmClear: false

    // Sound theme names: freedesktop's stereo theme ships with every desktop
    readonly property var soundNames: ["complete", "alarm-clock-elapsed", "bell", "message", "message-new-instant", "dialog-information", "service-login", "phone-incoming-call"]

    spacing: Tokens.spacing.extraSmall / 2

    readonly property list<MenuItem> presetItems: [
        MenuItem { text: "25 / 5 (Pomodoro)"; property int fM: 25; property int sM: 5 },
        MenuItem { text: "50 / 10 (Deep Study)"; property int fM: 50; property int sM: 10 },
        MenuItem { text: "60 / 10 (1h MCQ Paper)"; property int fM: 60; property int sM: 10 },
        MenuItem { text: "120 / 15 (2h Past Paper)"; property int fM: 120; property int sM: 15 },
        MenuItem { text: "180 / 15 (3h Past Paper)"; property int fM: 180; property int sM: 15 }
    ]

    property list<MenuItem> focusSoundItems: []
    property list<MenuItem> breakSoundItems: []

    function addSubject(): void {
        let name = subjectInput.text.trim();
        if (name === "" || name.length > 20) return;
        let list = Array.from(root.settings.subjects);
        if (list.length >= 8) return;
        let exists = list.some(s => s.toLowerCase() === name.toLowerCase());
        if (!exists) {
            list.push(name);
            root.settings.subjects = list;
        }
        subjectInput.text = "";
    }

    function addCountdown(): void {
        const title = countdownTitleInput.text.trim();
        const date = countdownDateInput.text.trim();
        if (title === "" || date === "") return;
        if (root.ledger.addCountdown(title, date)) {
            countdownTitleInput.text = "";
            countdownDateInput.text = "";
        } else {
            Toaster.toast(Tr.tr("Invalid countdown date"), Tr.tr("Use YYYY-MM-DD format (e.g. 2027-08-02)."), "event_busy", Toast.Warning);
        }
    }

    Component {
        id: soundItemComp
        MenuItem {
            property string file: ""
        }
    }

    Component.onCompleted: {
        root.focusSoundItems = root.soundNames.map(name => soundItemComp.createObject(root, {
                text: name.replace(/-/g, " "),
                file: name
            }));
        root.breakSoundItems = root.soundNames.map(name => soundItemComp.createObject(root, {
                text: name.replace(/-/g, " "),
                file: name
            }));
    }

    // Cycle
    SectionHeader {
        first: true
        text: Tr.tr("Cycle")
    }

    SelectRow {
        first: true
        label: Tr.tr("Preset")
        fallbackText: Tr.tr("Custom")
        active: {
            for (let i = 0; i < root.presetItems.length; i++) {
                if (root.settings.focusMins === root.presetItems[i].fM
                    && root.settings.shortBreakMins === root.presetItems[i].sM)
                    return root.presetItems[i];
            }
            return null;
        }
        menuItems: root.presetItems
        onSelected: item => {
            root.settings.focusMins = item.fM;
            root.settings.shortBreakMins = item.sM;
        }
    }

    StepperRow {
        label: Tr.tr("Focus length")
        value: root.settings.focusMins
        from: 5
        to: 180
        stepSize: 5
        onMoved: v => {
            root.settings.focusMins = Math.round(v);
        }
    }

    StepperRow {
        label: Tr.tr("Short break")
        value: root.settings.shortBreakMins
        from: 1
        to: 60
        stepSize: 1
        onMoved: v => {
            root.settings.shortBreakMins = Math.round(v);
        }
    }

    StepperRow {
        label: Tr.tr("Big break")
        value: root.settings.longBreakMins
        from: 5
        to: 180
        stepSize: 5
        onMoved: v => {
            root.settings.longBreakMins = Math.round(v);
        }
    }

    StepperRow {
        label: Tr.tr("Cycles before Big Break")
        value: root.settings.cyclesBeforeLongBreak
        from: 2
        to: 8
        stepSize: 1
        onMoved: v => {
            root.settings.cyclesBeforeLongBreak = Math.round(v);
        }
    }

    ToggleRow {
        text: Tr.tr("Auto-play next phase")
        checked: root.settings.autoPlay
        onToggled: {
            root.settings.autoPlay = checked;
        }
    }

    ToggleRow {
        last: true
        text: Tr.tr("Pause timer when screen sleeps")
        subtext: Tr.tr("Keep off when studying from physical books while display sleeps")
        checked: root.ledger.pauseOnSleep
        onToggled: root.ledger.setPauseOnSleep(checked)
    }

    // Goals
    SectionHeader {
        text: Tr.tr("Goals")
    }

    StepperRow {
        first: true
        label: Tr.tr("Daily goal (minutes)")
        value: root.settings.dailyGoalMins
        from: 15
        to: 720
        stepSize: 15
        onMoved: v => {
            root.settings.dailyGoalMins = Math.round(v);
        }
    }

    StepperRow {
        last: true
        label: Tr.tr("Streak threshold (minutes)")
        value: root.settings.streakThresholdMins
        from: 5
        to: 480
        stepSize: 5
        onMoved: v => {
            root.settings.streakThresholdMins = Math.round(v);
        }
    }

    // Subjects
    SectionHeader {
        text: Tr.tr("Subjects")
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        StyledTextField {
            id: subjectInput
            Layout.fillWidth: true
            placeholderText: Tr.tr("Add subject (max 20 chars)")
            maximumLength: 20
            onAccepted: root.addSubject()
        }

        IconTextButton {
            text: Tr.tr("Add")
            icon: "add"
            disabled: (root.settings.subjects.length >= 8) || (subjectInput.text.trim() === "")
            onClicked: root.addSubject()
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small
        visible: root.settings.subjects.length > 0

        Repeater {
            model: root.settings.subjects
            delegate: StyledRect {
                required property string modelData
                required property int index

                color: Colours.layer(Colours.palette.surfaceContainer, 2)
                radius: Tokens.rounding.large
                implicitWidth: chipLayout.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: chipLayout.implicitHeight + Tokens.padding.extraSmall * 2

                RowLayout {
                    id: chipLayout
                    x: Tokens.padding.medium
                    y: Tokens.padding.extraSmall
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        text: modelData
                        font: Tokens.font.label.medium
                    }

                    MaterialIcon {
                        text: "close"
                        fontStyle: Tokens.font.icon.small

                        StateLayer {
                            onClicked: {
                                let list = Array.from(root.settings.subjects);
                                list.splice(index, 1);
                                root.settings.subjects = list;
                                                }
                        }
                    }
                }
            }
        }
    }

    // Sound & DND
    SectionHeader {
        text: Tr.tr("Sound & DND")
    }

    ToggleRow {
        first: true
        text: Tr.tr("Play chime")
        checked: root.settings.chime
        onToggled: {
            root.settings.chime = checked;
        }
    }

    ConnectedRect {
        Layout.fillWidth: true
        implicitHeight: soundRow1.implicitHeight + soundRow1.anchors.margins * 2
        clip: false
        z: focusSplit.expanded ? 2 : 1

        RowLayout {
            id: soundRow1
            anchors.fill: parent
            anchors.margins: Tokens.padding.medium
            anchors.leftMargin: Tokens.padding.largeIncreased
            anchors.rightMargin: Tokens.padding.largeIncreased
            spacing: Tokens.spacing.medium

            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("Study end sound")
                font: Tokens.font.body.small
            }

            IconButton {
                icon: "play_arrow"
                type: IconButton.Tonal
                onClicked: root.timer?.preview(root.settings.focusEndSound)
            }

            SplitButton {
                id: focusSplit
                type: SplitButton.Tonal
                fallbackText: root.settings.focusEndSound
                active: {
                    for (let i = 0; i < root.focusSoundItems.length; i++) {
                        if (root.focusSoundItems[i].file === root.settings.focusEndSound)
                            return root.focusSoundItems[i];
                    }
                    return null;
                }
                menuItems: root.focusSoundItems
                stateLayer.onClicked: focusSplit.expanded = !focusSplit.expanded
                menu.onItemSelected: item => {
                    root.settings.focusEndSound = item.file;
                        }
            }
        }
    }

    ConnectedRect {
        Layout.fillWidth: true
        implicitHeight: soundRow2.implicitHeight + soundRow2.anchors.margins * 2
        clip: false
        z: breakSplit.expanded ? 2 : 1

        RowLayout {
            id: soundRow2
            anchors.fill: parent
            anchors.margins: Tokens.padding.medium
            anchors.leftMargin: Tokens.padding.largeIncreased
            anchors.rightMargin: Tokens.padding.largeIncreased
            spacing: Tokens.spacing.medium

            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("Break end sound")
                font: Tokens.font.body.small
            }

            IconButton {
                icon: "play_arrow"
                type: IconButton.Tonal
                onClicked: root.timer?.preview(root.settings.breakEndSound)
            }

            SplitButton {
                id: breakSplit
                type: SplitButton.Tonal
                fallbackText: root.settings.breakEndSound
                active: {
                    for (let i = 0; i < root.breakSoundItems.length; i++) {
                        if (root.breakSoundItems[i].file === root.settings.breakEndSound)
                            return root.breakSoundItems[i];
                    }
                    return null;
                }
                menuItems: root.breakSoundItems
                stateLayer.onClicked: breakSplit.expanded = !breakSplit.expanded
                menu.onItemSelected: item => {
                    root.settings.breakEndSound = item.file;
                        }
            }
        }
    }

    ToggleRow {
        last: true
        text: Tr.tr("Auto Do Not Disturb")
        checked: root.settings.autoDnd
        onToggled: {
            root.settings.autoDnd = checked;
        }
    }

    // Exam Countdowns
    SectionHeader {
        text: Tr.tr("Exam Countdowns")
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        StyledTextField {
            id: countdownTitleInput
            Layout.fillWidth: true
            placeholderText: Tr.tr("Exam or milestone name")
            maximumLength: 32
            onAccepted: countdownDateInput.forceActiveFocus()
        }

        StyledTextField {
            id: countdownDateInput
            Layout.preferredWidth: 140
            placeholderText: "YYYY-MM-DD"
            maximumLength: 10
            onAccepted: root.addCountdown()
        }

        IconTextButton {
            text: Tr.tr("Add")
            icon: "add"
            disabled: countdownTitleInput.text.trim() === "" || !root.ledger.parseLocalDate(countdownDateInput.text.trim())
            onClicked: root.addCountdown()
        }
    }

    Repeater {
        id: countdownRepeater
        model: {
            root.ledger.revision;
            return root.ledger.countdowns;
        }

        delegate: ConnectedRect {
            id: cdRow
            required property var modelData
            required property int index

            readonly property int daysLeft: {
                void root.ledger.todayKey;
                return root.ledger.daysUntil(modelData?.date ?? "");
            }

            Layout.fillWidth: true
            implicitHeight: 52
            first: index === 0
            last: index === countdownRepeater.count - 1

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: cdRow.modelData?.title ?? ""
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.ledger.formatDateShort(cdRow.modelData?.date ?? "") + " (" + (cdRow.modelData?.date ?? "") + ")"
                        color: Colours.palette.outline
                        font: Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                }

                StyledRect {
                    implicitWidth: cdBadgeTxt.implicitWidth + Tokens.padding.medium * 2
                    implicitHeight: 26
                    radius: Tokens.rounding.full
                    color: cdRow.daysLeft >= 0 ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHighest

                    StyledText {
                        id: cdBadgeTxt
                        anchors.centerIn: parent
                        text: cdRow.daysLeft > 0
                            ? Tr.tr("%1d left").arg(cdRow.daysLeft)
                            : (cdRow.daysLeft === 0 ? Tr.tr("Today!") : Tr.tr("%1d ago").arg(Math.abs(cdRow.daysLeft)))
                        font: Tokens.font.label.small
                        color: cdRow.daysLeft >= 0 ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
                    }
                }

                IconButton {
                    icon: "delete"
                    type: IconButton.Text
                    onClicked: root.ledger.removeCountdown(cdRow.modelData?.id ?? "")
                }
            }
        }
    }

    // Screen Time
    SectionHeader {
        text: Tr.tr("Screen Time")
    }

    StepperRow {
        first: true
        label: Tr.tr("History retention (days)")
        value: root.screenTime?.retentionDays ?? 30
        from: 7
        to: 90
        stepSize: 7
        onMoved: v => root.screenTime?.setRetentionDays(Math.round(v))
    }

    StepperRow {
        label: Tr.tr("Stop counting after no input for (minutes, 0 = never)")
        value: root.settings.idleMins
        from: 0
        to: 60
        stepSize: 1
        onMoved: v => root.settings.idleMins = Math.round(v)
    }

    ConnectedRect {
        Layout.fillWidth: true
        implicitHeight: clearRow.implicitHeight + clearRow.anchors.margins * 2
        first: false
        last: true

        RowLayout {
            id: clearRow
            anchors.fill: parent
            anchors.margins: Tokens.padding.medium
            anchors.leftMargin: Tokens.padding.largeIncreased
            anchors.rightMargin: Tokens.padding.largeIncreased
            spacing: Tokens.spacing.medium

            StyledText {
                Layout.fillWidth: true
                text: root.confirmClear ? Tr.tr("Delete all screen time history? This cannot be undone.") : Tr.tr("Reset Screen Time history")
                font: Tokens.font.body.small
                wrapMode: Text.WordWrap
            }

            IconTextButton {
                visible: root.confirmClear
                icon: "close"
                text: Tr.tr("Cancel")
                type: ButtonBase.Tonal
                onClicked: root.confirmClear = false
            }

            IconTextButton {
                icon: "delete_sweep"
                text: root.confirmClear ? Tr.tr("Delete") : Tr.tr("Clear data")
                type: ButtonBase.Tonal
                onClicked: {
                    if (!root.confirmClear) {
                        root.confirmClear = true;
                        return;
                    }
                    root.confirmClear = false;
                    root.screenTime?.clearHistory();
                }
            }
        }
    }
}
