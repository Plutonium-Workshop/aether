import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../core"
import "../../services"

// Single overlay layer surface on the focused output. Holds one panel at a
// time through a Loader; closes on scrim click or Escape. Keyboard focus is
// Exclusive only while a panel is open.
PanelWindow {
    id: overlay

    readonly property var targetScreen: WorkspaceService.focusedScreen
        ? WorkspaceService.focusedScreen
        : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    screen: overlay.targetScreen
    visible: UiState.anyOpen
    anchors.top: true
    anchors.left: true
    anchors.right: true
    anchors.bottom: true
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aether-overlay"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: UiState.anyOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Closing the overlay when the focused output changes prevents a panel
    // from stranding keyboard focus on a different monitor.
    Connections {
        target: WorkspaceService
        function onFocusedMonitorNameChanged() {
            if (UiState.anyOpen) UiState.close();
        }
    }

    Item {
        id: surfaceRoot
        anchors.fill: parent
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (UiState.active === "settings") UiState.backFromSettings();
                else UiState.close();
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: UiState.anyOpen ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: Motion.quick; easing.type: Motion.easeOutCubic }
            }
        }

        MouseArea {
            id: scrimArea
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: UiState.close()
        }

        Loader {
            id: panelLoader
            anchors.fill: parent
            active: UiState.anyOpen
            source: panelPath(UiState.active)
            onLoaded: if (item) item.forceActiveFocus()
        }

        function panelPath(name) {
            switch (name) {
            case "launcher": return "../launcher/LauncherPanel.qml";
            case "controlCenter": return "../control-center/ControlCenterPanel.qml";
            case "calendar": return "../calendar/CalendarPanel.qml";
            case "notifications": return "../notifications/NotificationsPanel.qml";
            case "media": return "../media/MediaPanel.qml";
            case "clipboard": return "../clipboard/ClipboardPanel.qml";
            case "power": return "../power/PowerPanel.qml";
            case "overview": return "../workspace-overview/OverviewPanel.qml";
            case "wallpaper": return "../wallpaper/WallpaperPanel.qml";
            case "settings": return "../settings/SettingsPanel.qml";
            default: return "";
            }
        }
    }
}
