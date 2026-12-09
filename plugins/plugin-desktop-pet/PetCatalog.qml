pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// Static constants, standard 46-frame Shimeji animation tables, treat metadata, and pure frame math.
Singleton {
    id: root

    readonly property real baseSize: 128
    readonly property real gravity: 2
    readonly property real ceilingLift: 47
    readonly property real climbArtOffset: 55
    readonly property real walkSpeed: 2.5
    readonly property real excitedWalkSpeed: 3.2
    readonly property real ceilingWalkSpeed: 1.5
    readonly property real climbSpeed: 2.5

    // Standard 46-image Shimeji frame mapping:
    // 1-3 walk · 4 fall · 5-10 drag poses · 11 idle · 12-14 climb · 15-17 ice cream ·
    // 18/21 saddened flat · 19 sit happy · 20 neutral flat · 22 stand happy ·
    // 23-25 ceiling walk · 26-29 pizza · 30-33 chicken · 37 jump · 38-41 donut
    readonly property var anims: ({
            walk: ["shime1.png", "shime2.png", "shime3.png"],
            fall: ["shime4.png"],
            drag: ["shime5.png", "shime6.png", "shime7.png", "shime8.png", "shime9.png", "shime10.png"],
            idle: ["shime11.png"],
            climb: ["shime12.png", "shime13.png", "shime14.png"],
            snack: ["shime15.png", "shime16.png", "shime17.png"],
            sad: ["shime18.png", "shime21.png"],
            sit: ["shime19.png"],
            flat: ["shime20.png"],
            happy: ["shime22.png"],
            ceiling: ["shime23.png", "shime24.png", "shime25.png"],
            pizza: ["shime26.png", "shime27.png", "shime28.png", "shime29.png"],
            munch: ["shime30.png", "shime31.png", "shime32.png", "shime33.png"],
            jump: ["shime37.png"],
            land: ["shime20.png"],
            donut: ["shime38.png", "shime39.png", "shime40.png", "shime41.png"]
        })

    readonly property var treatCatalog: ({
            icecream: {
                asset: "assets/treats/icecream.svg",
                anim: "snack",
                label: "Ice cream"
            },
            donut: {
                asset: "assets/treats/donut.svg",
                anim: "donut",
                label: "Donut"
            },
            chicken: {
                asset: "assets/treats/chicken.svg",
                anim: "munch",
                label: "Chicken"
            },
            pizza: {
                asset: "assets/treats/pizza.svg",
                anim: "pizza",
                label: "Pizza"
            }
        })

    readonly property var treatKinds: ["icecream", "donut", "chicken", "pizza"]

    function animFrame(anim: string, index: int): string {
        const list = anims[anim];
        return list ? list[index % list.length] : "";
    }

    function animInterval(anim: string): int {
        if (anim === "walk" || anim === "ceiling")
            return 140;
        if (anim === "climb")
            return 160;
        if (anim === "fall" || anim === "jump")
            return 100;
        if (anim === "snack" || anim === "munch" || anim === "donut")
            return 260;
        if (anim === "pizza")
            return 320;
        return 240;
    }

    function dragPoseFor(vx: real, vy: real): int {
        const speed = Math.abs(vx) + Math.abs(vy);
        if (speed < 4)
            return 0;
        const angle = Math.atan2(-vy, Math.abs(vx)) * 180 / Math.PI;
        if (angle > 50)
            return 4;
        if (angle > 22)
            return 2;
        if (angle >= 0)
            return 0;
        if (angle > -22)
            return 1;
        if (angle > -50)
            return 3;
        return 5;
    }

    function resolveTreatKind(kind: string): string {
        if (treatCatalog[kind])
            return kind;
        return treatKinds[Math.floor(Math.random() * treatKinds.length)];
    }

    function treatUrl(kind: string): url {
        const meta = treatCatalog[resolveTreatKind(kind)];
        return Qt.resolvedUrl(meta.asset);
    }

    function pickIdleAnim(): string {
        const roll = Math.random();
        if (roll < 0.25)
            return "idle";
        if (roll < 0.45)
            return "happy";
        if (roll < 0.65)
            return "sit";
        if (roll < 0.80)
            return "flat";
        return "sad";
    }

    function pickSnackAnim(): string {
        const roll = Math.random();
        if (roll < 0.4)
            return "snack";
        if (roll < 0.7)
            return "munch";
        return "donut";
    }
}
