import QtQuick
import QtQuick.Controls
import "../core"

// 36 px icon button with hover, pressed, selected, focus and disabled states.
Item {
    id: root

    property string icon: ""
    property string label: ""
    property string tooltip: label
    property real buttonSize: Spacing.iconButton
    property real iconSize: Spacing.iconDefault
    property bool selected: false
    property bool destructive: false
    property bool showHover: true
    signal clicked()

    implicitWidth: buttonSize
    implicitHeight: buttonSize
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: label.length > 0 ? label : tooltip
    Accessible.description: selected ? "Selected" : ""
    Accessible.onPressAction: if (root.enabled) root.clicked()

    readonly property color resolvedColor: !enabled
        ? Theme.textDisabled
        : (destructive ? Theme.error
            : (selected ? Theme.accentPrimary
                : ((mouseArea.containsMouse || activeFocus) ? Theme.textPrimary : Theme.textSecondary)))

    Rectangle {
        id: background
        anchors.fill: parent
        radius: Shape.radiusSm
        color: !root.enabled || !root.showHover
            ? "transparent"
            : (root.selected
                ? (mouseArea.pressed ? Theme.pressedWash : (mouseArea.containsMouse ? Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.18) : Theme.selectedWash))
                : (mouseArea.pressed ? Theme.pressedWash : (mouseArea.containsMouse ? Theme.hoverWash : "transparent")))
        border.width: root.selected ? 1 : 0
        border.color: Theme.alpha(Theme.accentPrimary, 0.55)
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

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.resolvedColor
    }

    MouseArea {
        id: mouseArea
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

    ToolTip.visible: root.enabled && root.tooltip.length > 0 && mouseArea.containsMouse
    ToolTip.text: root.tooltip
    ToolTip.delay: 500
}
