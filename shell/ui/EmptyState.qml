import QtQuick
import "../core"

// Quiet centered empty/unavailable state with icon, short title and reason.
Item {
    id: root

    property string icon: "info"
    property string title: ""
    property string message: ""
    property bool compact: false

    implicitWidth: 280
    implicitHeight: 148

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Spacing.space8, 360)
        spacing: Spacing.space2

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: root.compact ? Spacing.iconLarge : 28
            color: Theme.textMuted
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.title
            textFormat: Text.PlainText
            color: Theme.textPrimary
            font.family: Typography.uiFamily
            font.pixelSize: Typography.title
            font.weight: Typography.weightMedium
            wrapMode: Text.WordWrap
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: root.message.length > 0
            text: root.message
            textFormat: Text.PlainText
            color: Theme.textSecondary
            font.family: Typography.uiFamily
            font.pixelSize: Typography.body
            lineHeight: Typography.bodyLine
            wrapMode: Text.WordWrap
        }
    }
}
