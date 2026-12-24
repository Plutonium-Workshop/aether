pragma Singleton
import QtQuick
import Quickshell

// Motion tokens. Reduced motion or disabled animations zero all transform
// durations and remove looping indicators; state feedback stays immediate.
Singleton {
    id: root

    readonly property bool reduced: Config.appearance.reducedMotion || !Config.animations.enabled

    readonly property int hover: reduced ? 0 : 90
    readonly property int press: reduced ? 0 : 60
    readonly property int quick: reduced ? 0 : 120
    readonly property int standard: reduced ? 0 : 180
    readonly property int emphasized: reduced ? 0 : 240
    readonly property int exit: reduced ? 0 : 140
    readonly property int lockEnter: reduced ? 0 : 180
    readonly property int control: reduced ? 0 : 100
    readonly property int shake: reduced ? 0 : 160

    readonly property int easeOutCubic: Easing.OutCubic
    readonly property int easeInCubic: Easing.InCubic
    readonly property int easeOutQuint: Easing.OutQuint

    // Opacity-only fallback duration allowed under reduced motion.
    readonly property int reducedFade: reduced ? 60 : 0
}
