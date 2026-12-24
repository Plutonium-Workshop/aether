import QtQuick
import QtQuick.Effects
import "../core"

// Single-color glyph tinted by the color property.
// Missing icons render nothing rather than a broken image.
Item {
    id: root

    property string name: ""
    property string family: "lucide" // "lucide" or "aether"
    property real size: Spacing.iconDefault
    property color color: Theme.textSecondary

    implicitWidth: size
    implicitHeight: size
    Accessible.ignored: true

    Image {
        id: image
        anchors.fill: parent
        source: root.name.length > 0
            ? Qt.resolvedUrl("../assets/icons/" + root.family + "/" + root.name + ".svg")
            : ""
        sourceSize: Qt.size(Math.max(1, Math.ceil(root.size * 2)), Math.max(1, Math.ceil(root.size * 2)))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: false
        visible: status === Image.Ready
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.color
        }
    }
}
