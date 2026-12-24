import QtQuick
import "../core"

// Text button with focus ring. Variants: primary, secondary, ghost, danger.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property string variant: "secondary" // primary | secondary | ghost | danger
    property bool selected: false
    signal clicked()

    implicitWidth: Math.max(64, content.implicitWidth + 28)
    implicitHeight: 36
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.description: root.selected ? "Selected" : ""
    Accessible.onPressAction: if (root.enabled) root.clicked()

    readonly property color foreground: !root.enabled
        ? Theme.textDisabled
        : (root.variant === "primary" ? Theme.accentOn
            : (root.variant === "danger" ? Theme.errorOnContainer
                : (root.variant === "ghost" ? Theme.textSecondary
                    : (root.selected ? Theme.accentOnContainer : Theme.textPrimary))))

    Rectangle {
        id: background
        anchors.fill: parent
        radius: Shape.radiusSm
        color: {
            if (!root.enabled) return Theme.surfaceLow;
            if (root.selected) return pointer.pressed ? Theme.pressedWash : Theme.selectedWash;
            if (root.variant === "primary") return pointer.pressed ? Qt.darker(Theme.accentPrimary, 1.12) : Theme.accentPrimary;
            if (root.variant === "danger") return pointer.pressed ? Qt.darker(Theme.errorContainer, 1.15) : Theme.errorContainer;
            if (root.variant === "ghost") return pointer.pressed ? Theme.pressedWash : (pointer.containsMouse ? Theme.hoverWash : "transparent");
            return pointer.pressed ? Theme.pressedWash : (pointer.containsMouse ? Theme.hoverWash : Theme.surfaceHighest);
        }
        border.width: root.selected ? 1 : ((root.variant === "ghost" || root.variant === "primary") ? 0 : 1)
        border.color: root.selected ? Theme.alpha(Theme.accentPrimary, 0.55) : Theme.borderSubtle
        antialiasing: true
        Behavior on color {
            ColorAnimation { duration: Motion.hover; easing.type: Motion.easeOutCubic }
        }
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

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 6

        Icon {
            visible: root.icon.length > 0
            name: root.icon
            size: 16
            color: root.foreground
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            textFormat: Text.PlainText
            color: root.foreground
            font.family: Typography.uiFamily
            font.pixelSize: Typography.label
            font.weight: root.variant === "primary" || root.selected ? Typography.weightSemiBold : Typography.weightMedium
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.clicked();
        }
    }

    Keys.onPressed: (event) => {
        if (!root.enabled) return;
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.clicked();
            event.accepted = true;
        }
    }
}
