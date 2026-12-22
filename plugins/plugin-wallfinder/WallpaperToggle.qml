pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.components.controls
import qs.services

// Opens the launcher's wallpaper picker. Styled like the shell's non-toggle quick toggles
// (`settings`, `vpn` when it cannot toggle): same container colour, only the icon colour is
// overridden because a non-toggle button would otherwise use the filled on-primary colour.
IconButton {
    id: root

    fillWidth: true
    shapeMorph: true

    icon: "wallpaper"
    isToggle: false
    isRound: true

    inactiveColour: Colours.layer(Colours.palette.surfaceContainerHighest, 2)
    inactiveOnColour: Colours.palette.onSurfaceVariant

    onClicked: {
        ShellState.launcherInitialSearch = `${GlobalConfig.launcher.actionPrefix}wallpaper `;
        const state = ShellState.forActive();
        if (state) {
            state.utilities = false;
            state.launcher = true;
        }
    }
}
