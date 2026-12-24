import QtQuick
import "../core"

// Rounded tonal surface. Children anchor inside the padded content area.
// A 1 px hairline and tonal step separate depth; no heavy shadows.
Rectangle {
    id: root

    property color fillColor: Theme.panelFill
    property color strokeColor: Theme.borderSubtle
    property real radius: Shape.radiusLg
    property int borderWidth: 1

    default property alias content: content.data

    color: fillColor
    radius: root.radius
    border.width: root.borderWidth
    border.color: root.strokeColor
    antialiasing: true

    Item {
        id: content
        anchors.fill: parent
    }
}
