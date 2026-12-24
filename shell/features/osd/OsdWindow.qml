import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../core"
import "../../ui"
import "../../services"

// Bottom-center single-slot OSD. Non-focusable; never takes keyboard focus.
PanelWindow {
    id: window

    screen: WorkspaceService.focusedScreen
        ? WorkspaceService.focusedScreen
        : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    anchors.bottom: true
    anchors.left: true
    margins.bottom: 48
    margins.left: Math.max(8, Math.round(((screen ? screen.width : 0) - width) / 2))
    implicitWidth: Spacing.osdWidth
    implicitHeight: Spacing.osdHeight
    visible: OsdService.osdVisible
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aether-osd"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        radius: Shape.radiusLg
        color: Theme.osdFill
        border.width: 1
        border.color: Theme.borderSubtle
        antialiasing: true
        Accessible.role: Accessible.AlertMessage
        Accessible.name: OsdService.label + " " + OsdService.valueText

        Row {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: OsdService.icon
                size: Spacing.iconLarge
                color: Theme.accentPrimary
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 36 - 12
                spacing: 4

                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: OsdService.label
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.label
                        font.weight: Typography.weightMedium
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, parent.width - valueLabel.implicitWidth - 8)
                    }

                    Text {
                        id: valueLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: OsdService.valueText
                        textFormat: Text.PlainText
                        color: Theme.textPrimary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.label
                        font.weight: Typography.weightSemiBold
                    }
                }

                ProgressLine {
                    visible: OsdService.ratio >= 0
                    width: parent.width
                    value: OsdService.ratio >= 0 ? OsdService.ratio : 0
                    label: OsdService.label + " " + OsdService.valueText
                }
            }
        }
    }
}
