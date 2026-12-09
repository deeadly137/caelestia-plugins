import QtQuick

// Mutable simulation state for a single Shimeji pet in global logical desktop coordinates.
QtObject {
    id: root

    property int petId: 0
    // Empty string when roaming across all monitors; screen name when pinned per monitor.
    property string homeScreen: ""

    // Global logical desktop coordinates of the sprite's top-left corner.
    property real x: 0
    property real y: 0
    property real vx: 0
    property real vy: 0

    property bool onGround: false
    property bool placed: false
    property bool dragging: false
    property int dragPose: 0
    property bool climbing: false
    property bool ceilingWalk: false
    property int climbDir: 1
    property real walkTarget: -1
    property bool walkTargetActive: false

    property string currentAnim: "idle"
    property int frameIndex: 0
    property bool facingRight: true

    // Incremented on pats/greetings to trigger the viewport squish animation.
    property int patCounter: 0

    // Interaction / social state (timestamps in ms since epoch).
    property int targetTreatId: -1
    property int eatingTreatId: -1
    property int chaseTargetId: -1
    property double socialCooldownUntil: 0
    property double landUntil: 0
    property double nextDecisionAt: 0
    property double animElapsedMs: 0
    property double treatParticleAt: 0
    property double napParticleAt: 0

    readonly property bool isAvailable: placed && !dragging && onGround && !climbing && !ceilingWalk && eatingTreatId < 0

    function setAnim(anim: string): void {
        if (currentAnim !== anim) {
            currentAnim = anim;
            frameIndex = 0;
            animElapsedMs = 0;
        }
    }

    function clearActivity(): void {
        climbing = false;
        ceilingWalk = false;
        walkTargetActive = false;
        walkTarget = -1;
        targetTreatId = -1;
        eatingTreatId = -1;
        chaseTargetId = -1;
    }
}
