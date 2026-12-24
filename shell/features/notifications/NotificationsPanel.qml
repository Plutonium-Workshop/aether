import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Notification rail grouped by application. Content stays in memory only.
Item {
    id: root
    anchors.fill: parent
    focus: true

    readonly property var tracked: NotificationService.tracked
    readonly property var groups: {
        var out = [];
        var index = {};
        for (var i = 0; i < root.tracked.length; i++) {
            var n = root.tracked[i];
            if (!n) continue;
            var app = NotificationService.appNameFor(n);
            if (!Object.prototype.hasOwnProperty.call(index, app)) {
                index[app] = out.length;
                out.push({ app: app, items: [] });
            }
            out[index[app]].items.push(n);
        }
        return out;
    }

    readonly property real maxPanelHeight: Math.max(200, root.height - 82)
    readonly property real estimatedListHeight: Math.max(60, root.tracked.length * 96 + root.groups.length * 30)
    readonly property real listHeight: Math.max(60, Math.min(root.maxPanelHeight - 132, root.tracked.length > 0 ? root.estimatedListHeight : 160))

    Component.onCompleted: root.forceActiveFocus()

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            UiState.close();
            event.accepted = true;
        }
    }

    Rectangle {
        id: panel
        anchors.right: parent.right
        anchors.rightMargin: Spacing.overlayMargin
        y: 66
        width: Math.max(300, Math.min(400, root.width - 32))
        height: Math.min(root.maxPanelHeight, 132 + root.listHeight)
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
            id: contentColumn
            x: 20
            y: 20
            width: panel.width - 40
            spacing: 12

            Item {
                width: parent.width
                height: 32

                SectionHeader {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Notifications"
                    level: "heading"
                }

                TextButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Clear all"
                    icon: "trash-2"
                    variant: "ghost"
                    implicitHeight: 32
                    visible: NotificationService.count > 0
                    onClicked: NotificationService.clearAll()
                }
            }

            Row {
                width: parent.width
                spacing: 8

                Toggle {
                    id: dndToggle
                    checked: NotificationService.dnd
                    label: "Do not disturb"
                    onToggled: (value) => NotificationService.setDnd(value)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Do not disturb"
                    textFormat: Text.PlainText
                    color: Theme.textSecondary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.label
                }

                Item { width: 1; height: 1 }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: NotificationService.ownershipConflict
                    text: "Another notification daemon is active"
                    textFormat: Text.PlainText
                    color: Theme.warning
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.caption
                    width: Math.min(implicitWidth, panel.width - 250)
                    elide: Text.ElideRight
                }
            }

            Flickable {
                id: railFlick
                visible: root.tracked.length > 0
                width: parent.width
                height: root.listHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: groupsColumn.height

                Column {
                    id: groupsColumn
                    width: railFlick.width
                    spacing: 16

                    Repeater {
                        model: root.groups

                        Column {
                            id: groupColumn
                            required property var modelData
                            width: groupsColumn.width
                            spacing: 8

                            Row {
                                width: parent.width
                                spacing: 8

                                SectionHeader {
                                    text: groupColumn.modelData.app + " · " + groupColumn.modelData.items.length
                                    level: "meta"
                                }
                            }

                            Repeater {
                                model: groupColumn.modelData.items

                                Rectangle {
                                    id: noteCard
                                    required property var modelData
                                    width: groupColumn.width
                                    height: noteColumn.implicitHeight + 24
                                    radius: Shape.radiusSm
                                    color: Theme.surfaceBase
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    antialiasing: true

                                    Column {
                                        id: noteColumn
                                        x: 12
                                        y: 12
                                        width: noteCard.width - 24 - 32
                                        spacing: 4

                                        Text {
                                            width: parent.width
                                            text: NotificationService.previews && modelData.summary && modelData.summary.length > 0
                                                ? modelData.summary
                                                : NotificationService.appNameFor(modelData)
                                            textFormat: Text.PlainText
                                            color: Theme.textPrimary
                                            font.family: Typography.uiFamily
                                            font.pixelSize: Typography.body
                                            font.weight: Typography.weightMedium
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 3
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            visible: NotificationService.previews && modelData.body && modelData.body.length > 0
                                            text: NotificationService.previews && modelData.body ? modelData.body : ""
                                            textFormat: Text.PlainText
                                            color: Theme.textSecondary
                                            font.family: Typography.uiFamily
                                            font.pixelSize: Typography.caption
                                            lineHeight: Typography.captionLine
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 4
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            visible: !NotificationService.previews
                                            text: NotificationService.appNameFor(modelData) + " · preview hidden"
                                            textFormat: Text.PlainText
                                            color: Theme.textMuted
                                            font.family: Typography.uiFamily
                                            font.pixelSize: Typography.caption
                                        }

                                        Flow {
                                            visible: NotificationService.previews && NotificationService.actionsFor(modelData).length > 0
                                            width: parent.width
                                            spacing: 6
                                            topPadding: 4

                                            Repeater {
                                                model: NotificationService.actionsFor(noteCard.modelData)

                                                Rectangle {
                                                    id: actionChip
                                                    required property var modelData
                                                    readonly property string actionId: modelData.identifier !== undefined ? modelData.identifier : ""
                                                    width: actionText.implicitWidth + 20
                                                    height: 28
                                                    radius: 6
                                                    color: actionMouse.pressed ? Theme.pressedWash : (actionMouse.containsMouse ? Theme.hoverWash : Theme.surfaceHighest)
                                                    border.width: 1
                                                    border.color: Theme.borderSubtle
                                                    antialiasing: true
                                                    Accessible.role: Accessible.Button
                                                    Accessible.name: actionText.text
                                                    Accessible.onPressAction: NotificationService.invokeAction(noteCard.modelData, actionId)

                                                    Text {
                                                        id: actionText
                                                        anchors.centerIn: parent
                                                        text: actionChip.modelData.text || "Action"
                                                        textFormat: Text.PlainText
                                                        color: Theme.textPrimary
                                                        font.family: Typography.uiFamily
                                                        font.pixelSize: Typography.caption
                                                        font.weight: Typography.weightMedium
                                                    }

                                                    MouseArea {
                                                        id: actionMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: NotificationService.invokeAction(noteCard.modelData, actionChip.actionId)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    IconButton {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.rightMargin: 4
                                        anchors.topMargin: 4
                                        buttonSize: 28
                                        iconSize: 14
                                        icon: "x"
                                        label: "Dismiss notification"
                                        tooltip: "Dismiss"
                                        onClicked: NotificationService.dismissNotification(noteCard.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            EmptyState {
                visible: root.tracked.length === 0
                width: parent.width
                height: root.listHeight
                compact: true
                icon: "bell"
                title: "No notifications"
                message: NotificationService.dnd
                    ? "Do not disturb is on. New notifications stay in the rail without toasts."
                    : "You're all caught up."
            }
        }
    }
}
