pragma ComponentBehavior: Bound

// From vacuited's shell (https://github.com/vacuited/shell, GPL-3.0), modules/background/components/WidgetTextButton.qml; adapted to
// Nebula Widgets (entry options, plugin settings and the plugin's own stores).
import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.components.controls
import qs.services
import deeadly137.nebulawidgets

TextButton {
    id: root

    property bool translucent: true
    property real scaleFactor: 1.0
    readonly property real s: Math.max(0.65, scaleFactor > 0 ? scaleFactor : 1.0)

    font: Tokens.font.body.builders.small.scale(s).weight(Font.Medium).build()
    horizontalPadding: Math.max(6, Math.round(Tokens.padding.medium * s))
    verticalPadding: Math.max(3, Math.round(Tokens.padding.small * s))

    label.width: Math.min(label.implicitWidth, Math.max(0, width - horizontalPadding * 2))
    label.horizontalAlignment: Text.AlignHCenter
    label.elide: Text.ElideRight

    activeColour: translucent ? Qt.alpha(type === TextButton.Filled ? Colours.palette.primary : Colours.palette.secondary, (Colours.mode === ColoursImpl.Light) ? 0.82 : 0.72) : (type === TextButton.Filled ? Colours.palette.primary : Colours.palette.secondary)

    inactiveColour: {
        if (translucent) {
            if (!isToggle && type === TextButton.Filled)
                return Qt.alpha(Colours.palette.primary, (Colours.mode === ColoursImpl.Light) ? 0.82 : 0.72);
            if (type === TextButton.Filled)
                return Qt.alpha(Colours.palette.primaryContainer, (Colours.mode === ColoursImpl.Light) ? 0.70 : 0.50);
            if (type === TextButton.Tonal)
                return Qt.alpha(Colours.palette.secondaryContainer, (Colours.mode === ColoursImpl.Light) ? 0.62 : 0.44);
            return "transparent";
        }
        if (!isToggle && type === TextButton.Filled)
            return Colours.palette.primary;
        if (type === TextButton.Filled)
            return Colours.palette.primaryContainer;
        return type === TextButton.Tonal ? Colours.palette.secondaryContainer : "transparent";
    }

    activeOnColour: {
        if (type === TextButton.Text)
            return Colours.palette.primary;
        return type === TextButton.Filled ? Colours.palette.onPrimary : Colours.palette.onSecondary;
    }

    inactiveOnColour: {
        if (!isToggle && type === TextButton.Filled)
            return Colours.palette.onPrimary;
        if (type === TextButton.Text)
            return Colours.palette.primary;
        return type === TextButton.Filled ? Colours.palette.onPrimaryContainer : Colours.palette.onSecondaryContainer;
    }

    disabledColour: translucent ? Qt.alpha(Colours.palette.surfaceContainerHigh, (Colours.mode === ColoursImpl.Light) ? 0.48 : 0.38) : Qt.alpha(Colours.palette.onSurface, 0.14)
    disabledOnColour: Qt.alpha(Colours.palette.onSurface, 0.50)
}
