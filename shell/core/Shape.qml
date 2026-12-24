pragma Singleton
import QtQuick
import Quickshell

// Corner radii. Lock surfaces are square-cornered and full bleed.
Singleton {
    id: root

    readonly property real radiusXs: 4
    readonly property real radiusSm: 8
    readonly property real radiusMd: 12
    readonly property real radiusLg: 16
    readonly property real radiusXl: 20
    readonly property real radiusFull: 999
    readonly property real lockFieldRadius: 10
}
