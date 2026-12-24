import QtQuick
import "../core"

// Decorative 8 px status dot. Parents must supply a text/icon cue as well.
Rectangle {
    id: root

    property real size: 8
    property color dotColor: Theme.textSecondary

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    radius: Shape.radiusFull
    color: dotColor
    antialiasing: true
    Accessible.ignored: true
}
