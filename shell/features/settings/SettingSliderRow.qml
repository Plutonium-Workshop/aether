import QtQuick
import "../../core"
import "../../ui"

// Settings row: label + value text, optional description, full-width Slider.
Item {
    id: root

    property string title: ""
    property string description: ""
    property string valueText: ""
    property real from: 0
    property real to: 1
    property real value: 0
    property bool interactive: true
    signal moved(real value)
    signal committed(real value)

    implicitWidth: 320
    implicitHeight: contentColumn.implicitHeight

    Column {
        id: contentColumn
        width: root.width
        spacing: 4

        Item {
            width: parent.width
            height: 20

            Text {
                anchors.left: parent.left
                anchors.right: valueLabel.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: root.title
                textFormat: Text.PlainText
                color: root.enabled ? Theme.textPrimary : Theme.textDisabled
                font.family: Typography.uiFamily
                font.pixelSize: Typography.body
                font.weight: Typography.weightMedium
                elide: Text.ElideRight
            }

            Text {
                id: valueLabel
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.valueText
                textFormat: Text.PlainText
                color: root.enabled ? Theme.textSecondary : Theme.textDisabled
                font.family: Typography.monoFamily
                font.pixelSize: Typography.meta
            }
        }

        Text {
            width: parent.width
            visible: root.description.length > 0
            text: root.description
            textFormat: Text.PlainText
            color: root.enabled ? Theme.textSecondary : Theme.textDisabled
            font.family: Typography.uiFamily
            font.pixelSize: Typography.caption
            lineHeight: Typography.captionLine
            wrapMode: Text.WordWrap
        }

        Slider {
            width: parent.width
            from: root.from
            to: root.to
            value: root.value
            interactive: root.interactive
            enabled: root.enabled
            label: root.title
            onMoved: (value) => root.moved(value)
            onCommitted: (value) => root.committed(value)
        }
    }
}
