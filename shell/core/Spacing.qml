pragma Singleton
import QtQuick
import Quickshell

// 4 px spacing grid and standard dimensions from docs/design-system.md.
Singleton {
    id: root

    readonly property real space0: 0
    readonly property real space1: 4
    readonly property real space2: 8
    readonly property real space3: 12
    readonly property real space4: 16
    readonly property real space5: 20
    readonly property real space6: 24
    readonly property real space8: 32
    readonly property real space10: 40
    readonly property real space12: 48
    readonly property real space16: 64
    readonly property real space20: 80
    readonly property real space24: 96

    readonly property real marginCompact: 24
    readonly property real marginRegular: 40
    readonly property real marginWide: 64
    readonly property real overlayMargin: 16
    readonly property real overlayBarGap: 8

    readonly property real barHeight: 44
    readonly property real barTopMargin: 6
    readonly property real barSideMargin: 16
    readonly property real islandHeight: 36
    readonly property real islandPaddingH: 12

    readonly property real iconButton: 36
    readonly property real iconButtonCompact: 32
    readonly property real iconDefault: 20
    readonly property real iconCompact: 18
    readonly property real iconLarge: 24
    readonly property real iconMeta: 16

    readonly property real fieldHeight: 40
    readonly property real searchHeight: 52
    readonly property real rowHeight: 48
    readonly property real toggleWidth: 40
    readonly property real toggleHeight: 24
    readonly property real toggleKnob: 18
    readonly property real sliderTrack: 4
    readonly property real sliderThumb: 14
    readonly property real sliderHit: 36

    readonly property real panelPadding: 20
    readonly property real panelPaddingCompact: 16
    readonly property real sectionGap: 24
    readonly property real headingGap: 16

    readonly property real toastWidth: 360
    readonly property real toastPadding: 16
    readonly property real controlCenterWidth: 392
    readonly property real launcherWidth: 640
    readonly property real launcherMaxHeightRatio: 0.62
    readonly property real calendarWidth: 336
    readonly property real clipboardWidth: 620
    readonly property real mediaWidth: 360
    readonly property real powerWidth: 360
    readonly property real osdWidth: 300
    readonly property real osdHeight: 56
    readonly property real settingsWidth: 960
    readonly property real settingsHeight: 680
}
