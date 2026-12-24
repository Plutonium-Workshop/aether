import QtQuick
import "../core"

// 40x24 switch inside a 48x36 hit area. State has a non-color cue (knob position).
Item {
    id: root

    property bool checked: false
    property string label: ""
    signal toggled(bool value)

    implicitWidth: 48
    implicitHeight: Spacing.sliderHit
    activeFocusOnTab: enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.description: checked ? "On" : "Off"
    Accessible.onPressAction: if (root.enabled) root.toggled(!root.checked)

    function toggle() {
        if (!root.enabled) return;
        root.toggled(!root.checked);
    }

    Rectangle {
        id: track
        width: Spacing.toggleWidth
        height: Spacing.toggleHeight
        anchors.centerIn: parent
        radius: Shape.radiusFull
        color: root.checked ? Theme.accentPrimary : Theme.surfaceHighest
        border.width: root.checked ? 0 : 1
        border.color: Theme.borderStrong
        opacity: root.enabled ? 1 : 0.45
        antialiasing: true
        Behavior on color {
            ColorAnimation { duration: Motion.quick; easing.type: Motion.easeOutCubic }
        }

        Rectangle {
            id: knob
            width: Spacing.toggleKnob
            height: Spacing.toggleKnob
            radius: Shape.radiusFull
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? parent.width - width - 3 : 3
            color: root.checked ? Theme.accentOn : Theme.textSecondary
            antialiasing: true
            Behavior on x {
                NumberAnimation { duration: Motion.quick; easing.type: Motion.easeOutCubic }
            }
        }
    }

    Rectangle {
        anchors.centerIn: track
        width: track.width + 6
        height: track.height + 6
        radius: Shape.radiusFull
        color: "transparent"
        border.width: 2
        border.color: Theme.focus
        visible: root.activeFocus
        antialiasing: true
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.toggle();
        }
    }

    Keys.onPressed: (event) => {
        if (!root.enabled) return;
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.toggle();
            event.accepted = true;
        }
    }
}
