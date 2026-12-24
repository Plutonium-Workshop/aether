import QtQuick
import "../core"

// 36 px hit area with a 4 px track and 14 px thumb. Emits moved(value) while
// dragging and committed(value) on release; the parent owns the real backend.
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property string label: ""
    property bool interactive: true
    readonly property alias dragging: internal.dragging

    signal moved(real value)
    signal committed(real value)

    implicitWidth: 200
    implicitHeight: Spacing.sliderHit
    activeFocusOnTab: enabled && interactive
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.description: Math.round(clamp01(normalized) * 100) + "%"

    QtObject {
        id: internal
        property bool dragging: false
        property real dragValue: 0
    }

    function clamp01(v) {
        return Math.max(0, Math.min(1, v));
    }

    function normalizedValue(v) {
        var span = root.to - root.from;
        if (!isFinite(span) || span === 0) return 0;
        return clamp01((v - root.from) / span);
    }

    readonly property real shownValue: internal.dragging ? internal.dragValue : root.value
    readonly property real shownRatio: normalizedValue(shownValue)

    function ratioToValue(ratio) {
        var v = root.from + clamp01(ratio) * (root.to - root.from);
        // Round to 0.1% of the range to avoid floating-point noise.
        var span = root.to - root.from;
        var step = span / 1000;
        return root.from + Math.round((v - root.from) / step) * step;
    }

    function valueAtX(x) {
        var thumbRadius = Spacing.sliderThumb / 2;
        var usable = Math.max(1, width - Spacing.sliderThumb);
        return ratioToValue((x - thumbRadius) / usable);
    }

    function nudge(delta) {
        if (!root.enabled || !root.interactive) return;
        var next = clamp01(shownRatio + delta) * (root.to - root.from) + root.from;
        next = Math.max(root.from, Math.min(root.to, next));
        root.moved(next);
        root.committed(next);
    }

    function xForRatio(ratio) {
        var thumbRadius = Spacing.sliderThumb / 2;
        return thumbRadius + (root.width - Spacing.sliderThumb) * clamp01(ratio);
    }

    Rectangle {
        id: track
        x: Spacing.sliderThumb / 2
        width: Math.max(1, root.width - Spacing.sliderThumb)
        height: Spacing.sliderTrack
        anchors.verticalCenter: parent.verticalCenter
        radius: Spacing.sliderTrack / 2
        color: Theme.borderStrong
        opacity: root.enabled ? 1 : 0.45
        antialiasing: true
    }

    Rectangle {
        id: fill
        x: track.x
        width: Math.max(0, track.width * root.shownRatio)
        height: Spacing.sliderTrack
        anchors.verticalCenter: parent.verticalCenter
        radius: Spacing.sliderTrack / 2
        color: root.enabled ? Theme.accentPrimary : Theme.textDisabled
        antialiasing: true
    }

    Rectangle {
        id: thumb
        width: Spacing.sliderThumb
        height: Spacing.sliderThumb
        radius: Shape.radiusFull
        anchors.verticalCenter: parent.verticalCenter
        x: root.xForRatio(root.shownRatio) - width / 2
        color: root.enabled ? Theme.textPrimary : Theme.textDisabled
        border.width: 2
        border.color: root.enabled ? Theme.accentPrimary : Theme.borderStrong
        antialiasing: true
        scale: mouseArea.pressed ? 1.12 : 1.0
        Behavior on scale {
            NumberAnimation { duration: Motion.press; easing.type: Motion.easeOutCubic }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -2
        radius: Shape.radiusSm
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
        enabled: root.enabled && root.interactive
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => {
            root.forceActiveFocus();
            internal.dragValue = root.valueAtX(mouse.x);
            internal.dragging = true;
            root.moved(internal.dragValue);
        }
        onPositionChanged: (mouse) => {
            if (!pressed) return;
            internal.dragValue = root.valueAtX(mouse.x);
            root.moved(internal.dragValue);
        }
        onReleased: (mouse) => {
            if (!internal.dragging) return;
            internal.dragValue = root.valueAtX(mouse.x);
            internal.dragging = false;
            root.committed(internal.dragValue);
        }
        onCanceled: {
            internal.dragging = false;
        }
        onWheel: (wheel) => {
            if (wheel.angleDelta.y === 0) return;
            root.nudge(wheel.angleDelta.y > 0 ? 0.05 : -0.05);
            wheel.accepted = true;
        }
    }

    Keys.onPressed: (event) => {
        if (!root.enabled || !root.interactive) return;
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Down) {
            root.nudge(-(event.modifiers & Qt.ShiftModifier ? 0.01 : 0.05));
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Up) {
            root.nudge(event.modifiers & Qt.ShiftModifier ? 0.01 : 0.05);
            event.accepted = true;
        } else if (event.key === Qt.Key_PageDown) {
            root.nudge(-0.1);
            event.accepted = true;
        } else if (event.key === Qt.Key_PageUp) {
            root.nudge(0.1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            root.moved(root.from);
            root.committed(root.from);
            event.accepted = true;
        } else if (event.key === Qt.Key_End) {
            root.moved(root.to);
            root.committed(root.to);
            event.accepted = true;
        }
    }
}
