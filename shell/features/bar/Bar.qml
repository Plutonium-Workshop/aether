import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../core"
import "../../ui"
import "../../services"

// Top bar: three floating islands per output. Left workspaces, center clock,
// right status cluster. No taskbar, Start menu, or window list.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: window
        required property var modelData

        readonly property string monitorName: modelData ? String(modelData.name || "") : ""
        readonly property var monitorWorkspaces: WorkspaceService.workspacesForMonitor(window.monitorName)
        readonly property bool showWorkspaces: Config.desktop.barModules.indexOf("workspaces") >= 0
        readonly property bool showClock: Config.desktop.barModules.indexOf("clock") >= 0
        readonly property bool showStatus: Config.desktop.barModules.indexOf("status") >= 0
        readonly property bool hasNotifications: NotificationService.count > 0 || NotificationService.dnd

        screen: modelData
        anchors.top: true
        anchors.left: true
        anchors.right: true
        margins.top: Spacing.barTopMargin
        margins.left: Spacing.barSideMargin
        margins.right: Spacing.barSideMargin
        implicitHeight: Spacing.barHeight
        exclusiveZone: Spacing.barHeight + Spacing.barTopMargin
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "aether-bar"
        exclusionMode: ExclusionMode.Normal
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Item {
            anchors.fill: parent

            // Left island: workspaces
            Rectangle {
                id: leftIsland
                visible: window.showWorkspaces
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: Spacing.islandHeight
                width: Math.max(Spacing.islandHeight, workspaceRow.implicitWidth + 16)
                radius: height / 2
                color: Theme.islandFill
                border.width: 1
                border.color: Theme.borderSubtle
                antialiasing: true
                Accessible.role: Accessible.List
                Accessible.name: "Workspaces"

                Row {
                    id: workspaceRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: window.monitorWorkspaces

                        Item {
                            id: wsItem
                            required property var modelData
                            readonly property bool current: !!modelData.focused || !!modelData.active
                            readonly property int wsId: modelData.id
                            width: current ? 32 : 24
                            height: 28
                            Accessible.role: Accessible.Button
                            Accessible.name: "Workspace " + wsId + (current ? ", current" : "") + (modelData.urgent ? ", urgent" : "")
                            Accessible.onPressAction: WorkspaceService.activate(wsId)

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: Shape.radiusSm
                                color: wsMouse.containsMouse ? Theme.hoverWash : (wsItem.current ? Theme.selectedWash : "transparent")
                                antialiasing: true
                            }

                            Text {
                                visible: wsItem.current
                                anchors.centerIn: parent
                                text: String(wsItem.wsId)
                                textFormat: Text.PlainText
                                color: wsItem.modelData.urgent ? Theme.error : Theme.accentPrimary
                                font.family: Typography.displayFamily
                                font.pixelSize: 20
                                font.weight: Typography.weightSemiBold
                            }

                            Rectangle {
                                visible: !wsItem.current
                                anchors.centerIn: parent
                                width: wsItem.modelData.occupied ? 7 : 6
                                height: width
                                radius: width / 2
                                color: wsItem.modelData.urgent ? Theme.error
                                    : (wsItem.modelData.occupied ? Theme.textSecondary : Theme.textMuted)
                                antialiasing: true
                            }

                            Rectangle {
                                visible: wsItem.current
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1
                                width: 4
                                height: 2
                                radius: 1
                                color: Theme.accentPrimary
                            }

                            MouseArea {
                                id: wsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WorkspaceService.activate(wsItem.wsId)
                            }
                        }
                    }
                }
            }

            // Center island: clock
            Rectangle {
                id: centerIsland
                visible: window.showClock
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                height: Spacing.islandHeight
                width: clockContent.implicitWidth + 28
                radius: height / 2
                color: Theme.islandFill
                border.width: 1
                border.color: UiState.active === "calendar" ? Theme.alpha(Theme.accentPrimary, 0.55) : Theme.borderSubtle
                antialiasing: true
                Accessible.role: Accessible.Button
                Accessible.name: "Clock and calendar, " + Format.dateText(barClock.date, "dddd, d MMMM") + " " + Format.clockParts(barClock.hours, barClock.minutes, Config.lock.use24Hour).time
                Accessible.onPressAction: UiState.toggle("calendar")

                SystemClock {
                    id: barClock
                    precision: Config.desktop.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: clockMouse.containsMouse ? Theme.hoverWash : "transparent"
                    antialiasing: true
                }

                Row {
                    id: clockContent
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Format.clockParts(barClock.hours, barClock.minutes, Config.lock.use24Hour).time
                        textFormat: Text.PlainText
                        color: Theme.textPrimary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.bodyL
                        font.weight: Typography.weightMedium
                        font.features: ({ "tnum": 1 })
                    }

                    Text {
                        visible: Config.desktop.showSeconds
                        anchors.verticalCenter: parent.verticalCenter
                        text: Format.pad2(barClock.seconds)
                        textFormat: Text.PlainText
                        color: Theme.accentPrimary
                        font.family: Typography.displayFamily
                        font.pixelSize: 16
                        font.weight: Typography.weightSemiBold
                    }
                }

                MouseArea {
                    id: clockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UiState.toggle("calendar")
                }
            }

            // Right island: status cluster
            Rectangle {
                id: rightIsland
                visible: window.showStatus
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: Spacing.islandHeight
                width: statusRow.implicitWidth + 8
                radius: height / 2
                color: Theme.islandFill
                border.width: 1
                border.color: Theme.borderSubtle
                antialiasing: true

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 0

                    IconButton {
                        visible: MediaService.available
                        buttonSize: 32
                        iconSize: 17
                        icon: "music"
                        label: "Media"
                        tooltip: "Media: " + (MediaService.hasTrack && MediaService.title.length > 0 ? MediaService.title : "Now playing")
                        selected: UiState.active === "media"
                        onClicked: UiState.toggle("media")
                    }

                    IconButton {
                        buttonSize: 32
                        iconSize: 17
                        icon: NetworkService.iconName
                        label: "Network"
                        tooltip: "Network: " + NetworkService.statusText
                        selected: UiState.active === "controlCenter"
                        onClicked: UiState.toggle("controlCenter")
                    }

                    IconButton {
                        visible: BluetoothService.available
                        buttonSize: 32
                        iconSize: 17
                        icon: BluetoothService.iconName
                        label: "Bluetooth"
                        tooltip: "Bluetooth: " + BluetoothService.statusText
                        selected: UiState.active === "controlCenter"
                        onClicked: UiState.toggle("controlCenter")
                    }

                    IconButton {
                        buttonSize: 32
                        iconSize: 17
                        icon: (AudioService.muted || AudioService.volume <= 0) ? "volume-x" : (AudioService.volume < 0.5 ? "volume-1" : "volume-2")
                        label: "Volume"
                        tooltip: AudioService.muted ? "Volume: muted" : "Volume: " + Math.round(AudioService.volume * 100) + "%"
                        selected: UiState.active === "controlCenter"
                        onClicked: UiState.toggle("controlCenter")
                    }

                    IconButton {
                        visible: PowerService.hasBattery
                        buttonSize: 32
                        iconSize: 17
                        icon: PowerService.iconName
                        label: "Battery"
                        tooltip: "Battery: " + PowerService.batteryLabel
                        selected: UiState.active === "power"
                        onClicked: UiState.toggle("power")
                    }

                    IconButton {
                        visible: window.hasNotifications
                        buttonSize: 32
                        iconSize: 17
                        icon: NotificationService.dnd ? "bell-off" : "bell"
                        label: NotificationService.dnd ? "Do not disturb" : "Notifications"
                        tooltip: NotificationService.dnd
                            ? "Do not disturb is on"
                            : ("Notifications: " + NotificationService.count)
                        selected: UiState.active === "notifications"
                        onClicked: UiState.toggle("notifications")
                    }

                    IconButton {
                        buttonSize: 32
                        iconSize: 17
                        icon: "settings"
                        label: "Settings"
                        tooltip: "Settings"
                        selected: UiState.active === "settings"
                        onClicked: {
                            if (UiState.active === "settings") UiState.close();
                            else UiState.openFrom("settings", UiState.active);
                        }
                    }
                }
            }
        }
    }
}
