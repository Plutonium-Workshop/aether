import QtQuick
import "../core"

// Compact radio group. Arrow keys move and select the next/previous option.
Item {
    id: root

    property var options: [] // [{ value: "fill", label: "Fill" }]
    property string currentValue: ""
    property string label: ""
    signal selected(string value)

    readonly property int optionCount: options ? options.length : 0
    readonly property string currentLabel: {
        for (var i = 0; i < optionCount; i++) {
            if (options[i].value === currentValue) return options[i].label || options[i].value;
        }
        return "";
    }

    implicitWidth: Math.max(160, optionCount * 88)
    implicitHeight: 36
    activeFocusOnTab: enabled && optionCount > 0
    Accessible.role: Accessible.Button
    Accessible.name: label.length > 0 ? (label + ": " + currentLabel) : currentLabel
    Accessible.description: "Use arrow keys to change"
    Accessible.onPressAction: if (root.enabled) root.selectOffset(1)

    function selectOffset(delta) {
        if (!root.enabled || root.optionCount === 0) return;
        var index = 0;
        for (var i = 0; i < root.optionCount; i++) {
            if (root.options[i].value === root.currentValue) {
                index = i;
                break;
            }
        }
        var next = (index + delta + root.optionCount) % root.optionCount;
        root.selected(root.options[next].value);
    }

    Rectangle {
        id: background
        anchors.fill: parent
        radius: Shape.radiusSm
        color: Theme.surfaceLow
        border.width: 1
        border.color: Theme.borderSubtle
        antialiasing: true
    }

    Row {
        id: row
        anchors.fill: parent

        Repeater {
            model: root.options

            Item {
                id: segment
                readonly property bool current: modelData.value === root.currentValue
                width: row.width / Math.max(1, root.optionCount)
                height: row.height

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Shape.radiusSm - 2
                    color: segment.current ? Theme.accentContainer : (pointer.containsMouse ? Theme.hoverWash : "transparent")
                    antialiasing: true
                    Behavior on color {
                        ColorAnimation { duration: Motion.quick; easing.type: Motion.easeOutCubic }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    width: parent.width - Spacing.space2
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData.label || modelData.value
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: !root.enabled
                        ? Theme.textDisabled
                        : (segment.current ? Theme.accentOnContainer : Theme.textSecondary)
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.label
                    font.weight: segment.current ? Typography.weightSemiBold : Typography.weightMedium
                }

                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.enabled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.forceActiveFocus();
                        root.selected(modelData.value);
                    }
                }
            }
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

    Keys.onPressed: (event) => {
        if (!root.enabled || root.optionCount === 0) return;
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
            root.selectOffset(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
            root.selectOffset(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            if (root.options.length > 0) root.selected(root.options[0].value);
            event.accepted = true;
        } else if (event.key === Qt.Key_End) {
            if (root.options.length > 0) root.selected(root.options[root.options.length - 1].value);
            event.accepted = true;
        }
    }
}
