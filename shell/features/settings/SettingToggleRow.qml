import QtQuick
import "../../core"
import "../../ui"

// Settings row: title/description on the left, Toggle on the right.
Item {
    id: root

    property string title: ""
    property string description: ""
    property bool checked: false
    property string toggleLabel: ""
    signal toggled(bool value)

    implicitWidth: 320
    implicitHeight: Math.max(48, labelColumn.implicitHeight + 16)

    Column {
        id: labelColumn
        x: 0
        y: 8
        width: root.width - 60
        spacing: 3

        Text {
            width: parent.width
            text: root.title
            textFormat: Text.PlainText
            color: root.enabled ? Theme.textPrimary : Theme.textDisabled
            font.family: Typography.uiFamily
            font.pixelSize: Typography.body
            font.weight: Typography.weightMedium
            wrapMode: Text.WordWrap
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
    }

    Toggle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: root.checked
        enabled: root.enabled
        label: root.toggleLabel.length > 0 ? root.toggleLabel : root.title
        onToggled: (value) => root.toggled(value)
    }
}
