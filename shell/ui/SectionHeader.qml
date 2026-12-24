import QtQuick
import "../core"

// Section label or heading. "meta" is the short uppercase JetBrains Mono label.
Item {
    id: root

    property string text: ""
    property string level: "meta" // meta | title | heading
    readonly property bool isMeta: level === "meta"

    implicitHeight: label.implicitHeight
    implicitWidth: label.implicitWidth
    Accessible.role: Accessible.StaticText
    Accessible.name: root.text

    Text {
        id: label
        width: root.width > 0 ? root.width : implicitWidth
        text: root.isMeta ? root.text.toUpperCase() : root.text
        textFormat: Text.PlainText
        color: root.isMeta ? Theme.textMuted : Theme.textPrimary
        font.family: root.isMeta ? Typography.monoFamily : Typography.uiFamily
        font.pixelSize: root.level === "heading" ? Typography.headingM : (root.isMeta ? Typography.meta : Typography.title)
        font.weight: root.level === "heading" ? Typography.weightMedium : (root.isMeta ? Typography.weightMedium : Typography.weightMedium)
        font.letterSpacing: root.isMeta ? Typography.meta * Typography.trackingMeta : 0
        wrapMode: Text.WordWrap
        elide: root.isMeta ? Text.ElideRight : Text.ElideNone
        maximumLineCount: root.isMeta ? 1 : 2
    }
}
