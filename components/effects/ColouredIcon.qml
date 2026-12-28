pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import Caelestia.Multimedia

IconImage {
    id: root

    required property color colour

    // The analyser below loads the icon on the main thread, and doing that while the image thread loads
    // one crashes Qt's icon code
    asynchronous: false

    layer.enabled: true
    layer.effect: Colouriser {
        sourceColor: analyser.dominantColour
        colorizationColor: root.colour

        VisualAnalyser {
            id: analyser

            source: root.source
        }
    }
}
