import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../core"
import "../../ui"
import "../../services"

// Top-right toast host. Shows up to three newest notifications. Auto-hide
// expires the toast only; the close button also dismisses the notification.
PanelWindow {
    id: window

    readonly property var visibleToasts: {
        var list = NotificationService.toasts || [];
        return list.length > 3 ? list.slice(list.length - 3) : list;
    }

    screen: WorkspaceService.focusedScreen
        ? WorkspaceService.focusedScreen
        : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    anchors.top: true
    anchors.right: true
    margins.top: 58
    margins.right: 16
    implicitWidth: Spacing.toastWidth
    implicitHeight: Math.max(1, toastColumn.implicitHeight)
    visible: window.visibleToasts.length > 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aether-toasts"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: toastColumn
        width: Spacing.toastWidth
        spacing: 8

        Repeater {
            model: window.visibleToasts

            Rectangle {
                id: toastCard
                required property var modelData // { key, notification, receivedAt, expiresAt }
                readonly property var notification: modelData.notification
                width: Spacing.toastWidth
                height: toastBody.implicitHeight + 32
                radius: Shape.radiusMd
                color: Theme.toastFill
                border.width: 1
                border.color: Theme.borderSubtle
                antialiasing: true
                clip: false
                opacity: 0

                transform: Translate { id: slide; y: -12 }

                Accessible.role: Accessible.AlertMessage
                Accessible.name: NotificationService.appNameFor(notification) + ": "
                    + (NotificationService.previews
                        ? ((notification.summary || "") + " " + (notification.body || ""))
                        : "New notification")

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onWheel: (wheel) => wheel.accepted = true
                }

                Column {
                    id: toastBody
                    x: Spacing.toastPadding
                    y: Spacing.toastPadding
                    width: toastCard.width - Spacing.toastPadding * 2 - 30
                    spacing: 4

                    Text {
                        width: parent.width
                        text: NotificationService.appNameFor(toastCard.notification)
                        textFormat: Text.PlainText
                        color: Theme.textMuted
                        font.family: Typography.monoFamily
                        font.pixelSize: Typography.meta
                        font.weight: Typography.weightMedium
                        font.letterSpacing: Typography.meta * Typography.trackingMeta
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        visible: NotificationService.previews && notification && notification.summary && notification.summary.length > 0
                        text: NotificationService.previews && toastCard.notification.summary ? toastCard.notification.summary : ""
                        textFormat: Text.PlainText
                        color: Theme.textPrimary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.bodyL
                        font.weight: Typography.weightMedium
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        visible: NotificationService.previews && notification && notification.body && notification.body.length > 0
                        text: NotificationService.previews && toastCard.notification.body ? toastCard.notification.body : ""
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.body
                        lineHeight: Typography.bodyLine
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        visible: !NotificationService.previews
                        text: "New notification"
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.body
                    }

                    Flow {
                        visible: NotificationService.previews && NotificationService.actionsFor(toastCard.notification).length > 0
                        width: parent.width
                        spacing: 6
                        topPadding: 4

                        Repeater {
                            model: NotificationService.actionsFor(toastCard.notification)

                            Rectangle {
                                id: toastAction
                                required property var modelData
                                readonly property string actionId: modelData.identifier !== undefined ? modelData.identifier : ""
                                width: toastActionText.implicitWidth + 20
                                height: 28
                                radius: 6
                                color: toastActionMouse.containsMouse ? Theme.hoverWash : Theme.surfaceHighest
                                border.width: 1
                                border.color: Theme.borderSubtle
                                antialiasing: true
                                Accessible.role: Accessible.Button
                                Accessible.name: toastActionText.text
                                Accessible.onPressAction: NotificationService.invokeAction(toastCard.notification, actionId)

                                Text {
                                    id: toastActionText
                                    anchors.centerIn: parent
                                    text: toastAction.modelData.text || "Action"
                                    textFormat: Text.PlainText
                                    color: Theme.textPrimary
                                    font.family: Typography.uiFamily
                                    font.pixelSize: Typography.caption
                                    font.weight: Typography.weightMedium
                                }

                                MouseArea {
                                    id: toastActionMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.invokeAction(toastCard.notification, toastAction.actionId)
                                }
                            }
                        }
                    }
                }

                IconButton {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 6
                    anchors.topMargin: 6
                    buttonSize: 28
                    iconSize: 14
                    icon: "x"
                    label: "Close notification"
                    tooltip: "Close"
                    onClicked: NotificationService.dismissToast(toastCard.modelData.key)
                }

                Timer {
                    interval: Math.max(500, Number(toastCard.modelData.expiresAt) - Date.now())
                    running: true
                    repeat: false
                    onTriggered: NotificationService.expireToast(toastCard.modelData.key)
                }

                Component.onCompleted: {
                    opacity = 1;
                    if (!Motion.reduced) {
                        slide.y = -12;
                        slideAnim.start();
                    } else {
                        slide.y = 0;
                    }
                }

                NumberAnimation {
                    id: slideAnim
                    target: slide
                    property: "y"
                    to: 0
                    duration: Motion.standard
                    easing.type: Motion.easeOutCubic
                }

                Behavior on opacity {
                    NumberAnimation { duration: Motion.standard; easing.type: Motion.easeOutCubic }
                }
            }
        }
    }
}
