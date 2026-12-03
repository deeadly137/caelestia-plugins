import Caelestia.Plugins

// The Focus page in Nexus (FocusSettings.qml) edits these; the timer presets in the tab write the
// lengths too.
SettingsObject {
    property int focusMins: 25
    property int shortBreakMins: 5
    property int longBreakMins: 15
    property int cyclesBeforeLongBreak: 4
    property bool autoPlay: true
    property bool autoDnd: true
    property bool chime: true
    // Sound theme names (freedesktop) or absolute paths to audio files
    property string focusEndSound: "complete"
    property string breakEndSound: "alarm-clock-elapsed"
    property int dailyGoalMins: 240
    property int streakThresholdMins: 30
    property var subjects: []
    // Screen time stops counting after this long without input (0 = never)
    property int idleMins: 5
}
