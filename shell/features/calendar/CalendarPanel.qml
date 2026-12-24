import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Local month calendar. No accounts, no events.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    property date today: new Date()
    property date focusedDate: new Date()

    readonly property var cells: {
        var first = new Date(root.viewYear, root.viewMonth, 1);
        var offset = (first.getDay() + 6) % 7; // Monday = 0
        var out = [];
        for (var i = 0; i < 42; i++) {
            var d = new Date(root.viewYear, root.viewMonth, 1 - offset + i);
            out.push({
                date: d,
                day: d.getDate(),
                inMonth: d.getMonth() === root.viewMonth && d.getFullYear() === root.viewYear
            });
        }
        return out;
    }

    function changeMonth(delta) {
        var d = new Date(root.viewYear, root.viewMonth + delta, 1);
        root.viewYear = d.getFullYear();
        root.viewMonth = d.getMonth();
        root.focusedDate = d;
    }

    function goToday() {
        var now = new Date();
        root.today = now;
        root.viewYear = now.getFullYear();
        root.viewMonth = now.getMonth();
        root.focusedDate = now;
    }

    function selectDate(d) {
        var copy = new Date(d.getFullYear(), d.getMonth(), d.getDate());
        root.focusedDate = copy;
        root.viewYear = copy.getFullYear();
        root.viewMonth = copy.getMonth();
    }

    function moveFocus(days) {
        var d = new Date(root.focusedDate.getFullYear(), root.focusedDate.getMonth(), root.focusedDate.getDate() + days);
        root.selectDate(d);
    }

    Component.onCompleted: root.forceActiveFocus()

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Left) { root.moveFocus(-1); event.accepted = true; }
        else if (event.key === Qt.Key_Right) { root.moveFocus(1); event.accepted = true; }
        else if (event.key === Qt.Key_Up) { root.moveFocus(-7); event.accepted = true; }
        else if (event.key === Qt.Key_Down) { root.moveFocus(7); event.accepted = true; }
        else if (event.key === Qt.Key_PageUp) { root.changeMonth(-1); event.accepted = true; }
        else if (event.key === Qt.Key_PageDown) { root.changeMonth(1); event.accepted = true; }
        else if (event.key === Qt.Key_Home) { root.goToday(); event.accepted = true; }
        else if (event.key === Qt.Key_Escape) { UiState.close(); event.accepted = true; }
    }

    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            var now = new Date();
            if (now.getDate() !== root.today.getDate()) root.focusedDate = now;
            root.today = now;
        }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 66
        width: Math.max(280, Math.min(Spacing.calendarWidth, root.width - 32))
        height: calendarColumn.implicitHeight + 40
        radius: Shape.radiusLg
        color: Theme.panelFill
        border.width: 1
        border.color: Theme.borderSubtle
        antialiasing: true

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        Column {
            id: calendarColumn
            x: 20
            y: 20
            width: panel.width - 40
            spacing: 12

            Item {
                width: parent.width
                height: 36

                Text {
                    anchors.left: parent.left
                    anchors.right: headerControls.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Format.monthTitle(root.viewYear, root.viewMonth)
                    textFormat: Text.PlainText
                    color: Theme.textPrimary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.title
                    font.weight: Typography.weightSemiBold
                    elide: Text.ElideRight
                }

                Row {
                    id: headerControls
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    TextButton {
                        text: "Today"
                        variant: "ghost"
                        implicitHeight: 32
                        onClicked: root.goToday()
                    }

                    IconButton {
                        buttonSize: 32
                        iconSize: 18
                        icon: "chevron-left"
                        label: "Previous month"
                        tooltip: "Previous month"
                        onClicked: root.changeMonth(-1)
                    }

                    IconButton {
                        buttonSize: 32
                        iconSize: 18
                        icon: "chevron-right"
                        label: "Next month"
                        tooltip: "Next month"
                        onClicked: root.changeMonth(1)
                    }
                }
            }

            Row {
                width: parent.width

                Repeater {
                    model: 7
                    Text {
                        width: calendarColumn.width / 7
                        horizontalAlignment: Text.AlignHCenter
                        text: Format.weekdayShort(index)
                        textFormat: Text.PlainText
                        color: Theme.textMuted
                        font.family: Typography.monoFamily
                        font.pixelSize: Typography.meta
                        font.weight: Typography.weightMedium
                        elide: Text.ElideRight
                    }
                }
            }

            Grid {
                id: dayGrid
                width: parent.width
                columns: 7
                spacing: 0

                Repeater {
                    model: root.cells

                    Item {
                        id: dayCell
                        required property var modelData
                        readonly property bool isToday: Format.isSameDay(modelData.date, root.today)
                        readonly property bool isFocused: Format.isSameDay(modelData.date, root.focusedDate)
                        width: dayGrid.width / 7
                        height: 40
                        Accessible.role: Accessible.Button
                        Accessible.name: Format.dateText(modelData.date, "dddd, d MMMM yyyy") + (isToday ? ", today" : "")
                        Accessible.selected: isFocused
                        Accessible.onPressAction: root.selectDate(modelData.date)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: Shape.radiusSm
                            color: dayCell.isFocused ? Theme.selectedWash
                                : (cellMouse.containsMouse ? Theme.hoverWash : "transparent")
                            border.width: dayCell.isToday || dayCell.isFocused ? 1 : 0
                            border.color: dayCell.isFocused ? Theme.focus : Theme.accentPrimary
                            antialiasing: true
                        }

                        Text {
                            anchors.centerIn: parent
                            text: String(dayCell.modelData.day)
                            textFormat: Text.PlainText
                            color: !dayCell.modelData.inMonth
                                ? Theme.textDisabled
                                : (dayCell.isToday ? Theme.accentPrimary
                                    : (dayCell.isFocused ? Theme.textPrimary : Theme.textSecondary))
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.label
                            font.weight: dayCell.isToday || dayCell.isFocused ? Typography.weightSemiBold : Typography.weightRegular
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.forceActiveFocus();
                                root.selectDate(dayCell.modelData.date);
                            }
                        }
                    }
                }
            }
        }
    }
}
