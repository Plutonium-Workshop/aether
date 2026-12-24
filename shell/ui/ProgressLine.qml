import QtQuick
import "../core"

// 4 px determinate progress line, used for playback, volume and OSD.
Item {
    id: root

    property real value: 0
    property color fillColor: Theme.accentPrimary
    property string label: ""

    readonly property real clamped: Math.max(0, Math.min(1, isFinite(value) ? value : 0))

    implicitWidth: 120
    implicitHeight: 4
    Accessible.role: Accessible.ProgressBar
    Accessible.name: root.label
    Accessible.description: Math.round(root.clamped * 100) + "%"

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.alpha(Theme.textPrimary, 0.14)
        antialiasing: true
    }

    Rectangle {
        width: parent.width * root.clamped
        height: parent.height
        radius: height / 2
        color: root.fillColor
        antialiasing: true
        opacity: root.enabled ? 1 : 0.45
    }
}
