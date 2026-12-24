import QtQuick
import "../core"

// Text input with placeholder, error border and focus ring.
// Password echo is controlled by the caller through `secure` or `echoMode`.
Item {
    id: root

    property alias text: input.text
    property alias inputItem: input
    property string placeholderText: ""
    property string label: ""
    property bool secure: false
    property bool invalid: false
    property bool showClear: false
    property int echoMode: secure ? TextInput.Password : TextInput.Normal
    property int maxLength: 1024
    property color fieldColor: Theme.surfaceBase
    property int horizontalPadding: Spacing.space3
    property int inputHeight: Spacing.fieldHeight

    signal textEdited(string text)
    signal accepted()

    implicitWidth: 240
    implicitHeight: inputHeight

    Rectangle {
        id: background
        anchors.fill: parent
        radius: Shape.radiusSm
        color: root.fieldColor
        border.width: 1
        border.color: root.invalid
            ? Theme.error
            : (input.activeFocus ? Theme.accentPrimary : Theme.borderStrong)
        antialiasing: true
        Behavior on border.color {
            ColorAnimation { duration: Motion.quick; easing.type: Motion.easeOutCubic }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -2
        radius: Shape.radiusSm + 2
        color: "transparent"
        border.width: 2
        border.color: root.invalid ? Theme.error : Theme.focus
        visible: input.activeFocus
        antialiasing: true
        z: 2
    }

    Text {
        anchors.left: parent.left
        anchors.leftMargin: root.horizontalPadding
        anchors.right: parent.right
        anchors.rightMargin: root.showClear ? root.inputHeight : root.horizontalPadding
        anchors.verticalCenter: parent.verticalCenter
        text: root.placeholderText
        color: Theme.textMuted
        font.family: Typography.uiFamily
        font.pixelSize: Typography.bodyL
        elide: Text.ElideRight
        visible: input.text.length === 0 && !input.preeditText
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: root.horizontalPadding
        anchors.rightMargin: root.showClear ? root.inputHeight : root.horizontalPadding
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.textPrimary
        selectionColor: Theme.accentPrimary
        selectedTextColor: Theme.accentOn
        font.family: Typography.uiFamily
        font.pixelSize: Typography.bodyL
        font.weight: Typography.weightRegular
        echoMode: root.echoMode
        passwordCharacter: "•"
        maximumLength: root.maxLength
        selectByMouse: true
        clip: true
        enabled: root.enabled
        activeFocusOnTab: root.enabled
        cursorVisible: activeFocus && root.enabled
        onTextEdited: root.textEdited(input.text)
        onAccepted: root.accepted()
        Accessible.role: Accessible.EditableText
        Accessible.name: root.label.length > 0 ? root.label : root.placeholderText
        Accessible.description: root.invalid ? "Invalid value" : ""
    }

    IconButton {
        visible: root.showClear && root.text.length > 0 && root.enabled
        anchors.right: parent.right
        anchors.rightMargin: Spacing.space1
        anchors.verticalCenter: parent.verticalCenter
        icon: "x"
        label: "Clear"
        tooltip: "Clear"
        buttonSize: root.inputHeight - 8
        iconSize: Spacing.iconMeta
        onClicked: {
            input.text = "";
            root.textEdited("");
            input.forceActiveFocus();
        }
    }
}
