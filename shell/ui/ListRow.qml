import QtQuick
import "../core"

// 48 px row with optional leading icon, title/subtitle and trailing content.
// State changes use a wash, a 2 px marker and weight, never color alone.
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property string meta: ""
    property bool selected: false
    property bool destructive: false
    property bool interactive: true
    property string accessibleName: title
    property string accessibleDescription: subtitle
    default property alias trailing: trailingSlot.data

    signal clicked()

    implicitWidth: 280
    implicitHeight: Spacing.rowHeight
    activeFocusOnTab: interactive && enabled
    Accessible.role: Accessible.ListItem
    Accessible.name: accessibleName
    Accessible.description: accessibleDescription
    Accessible.selected: selected
    Accessible.onPressAction: if (root.interactive && root.enabled) root.clicked()

    Rectangle {
        anchors.fill: parent
        radius: Shape.radiusSm
        color: mouseArea.pressed ? Theme.pressedWash
            : (mouseArea.containsMouse ? Theme.hoverWash
                : (root.selected ? Theme.selectedWash : "transparent"))
        antialiasing: true
        Behavior on color {
            ColorAnimation { duration: Motion.hover; easing.type: Motion.easeOutCubic }
        }
    }

    Rectangle {
        visible: root.selected
        width: 2
        height: Math.max(8, root.height - Spacing.space3)
        radius: 1
        anchors.left: parent.left
        anchors.leftMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.accentPrimary
        antialiasing: true
    }

    Icon {
        id: leadingIcon
        visible: root.icon.length > 0
        anchors.left: parent.left
        anchors.leftMargin: Spacing.space3
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: Spacing.iconDefault
        color: !root.enabled
            ? Theme.textDisabled
            : (root.destructive ? Theme.error
                : (root.selected ? Theme.accentPrimary
                    : (mouseArea.containsMouse ? Theme.textPrimary : Theme.textSecondary)))
    }

    Column {
        anchors.left: leadingIcon.visible ? leadingIcon.right : parent.left
        anchors.leftMargin: leadingIcon.visible ? Spacing.space3 : Spacing.space3
        anchors.right: trailingSlot.children.length > 0 ? trailingSlot.left : parent.right
        anchors.rightMargin: Spacing.space3
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            text: root.title
            color: !root.enabled
                ? Theme.textDisabled
                : (root.destructive ? Theme.error : Theme.textPrimary)
            font.family: Typography.uiFamily
            font.pixelSize: Typography.body
            font.weight: root.selected ? Typography.weightSemiBold : Typography.weightMedium
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Text {
            width: parent.width
            visible: root.subtitle.length > 0
            text: root.subtitle
            color: root.enabled ? Theme.textSecondary : Theme.textDisabled
            font.family: Typography.uiFamily
            font.pixelSize: Typography.caption
            font.weight: Typography.weightRegular
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    Item {
        id: trailingSlot
        anchors.right: parent.right
        anchors.rightMargin: Spacing.space3
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
        z: 2
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -2
        radius: Shape.radiusSm + 2
        color: "transparent"
        border.width: 2
        border.color: Theme.focus
        visible: root.activeFocus
        antialiasing: true
        z: 2
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.interactive && root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.clicked();
        }
    }

    Keys.onPressed: (event) => {
        if (!root.interactive || !root.enabled) return;
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.clicked();
            event.accepted = true;
        }
    }
}
