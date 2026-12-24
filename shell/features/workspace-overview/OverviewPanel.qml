import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Workspace overview: real Hyprland workspaces as numbered tiles. Live window
// previews are deliberately deferred; no fake window thumbnails are drawn.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property int selectedIndex: 0
    readonly property var spaces: WorkspaceService.workspaces
    readonly property int columns: 3

    function initSelection() {
        var idx = 0;
        for (var i = 0; i < root.spaces.length; i++) {
            if (root.spaces[i].focused || root.spaces[i].active) {
                idx = i;
                break;
            }
        }
        root.selectedIndex = Math.max(0, Math.min(Math.max(0, root.spaces.length - 1), idx));
    }

    function activateSelected() {
        if (root.selectedIndex < 0 || root.selectedIndex >= root.spaces.length) return;
        var ws = root.spaces[root.selectedIndex];
        if (WorkspaceService.activate(ws.id)) UiState.close();
    }

    function moveSelection(dx, dy) {
        var count = root.spaces.length;
        if (count === 0) return;
        var next = root.selectedIndex;
        if (dx !== 0) {
            next = (next + dx + count) % count;
        } else if (dy !== 0) {
            next = next + dy * root.columns;
            if (next < 0) next = root.selectedIndex;
            if (next >= count) next = root.selectedIndex;
        }
        if (next >= 0 && next < count) root.selectedIndex = next;
    }

    onSpacesChanged: {
        if (root.selectedIndex >= root.spaces.length) {
            root.selectedIndex = Math.max(0, root.spaces.length - 1);
        }
    }

    Component.onCompleted: {
        root.initSelection();
        root.forceActiveFocus();
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Left) { root.moveSelection(-1, 0); event.accepted = true; }
        else if (event.key === Qt.Key_Right) { root.moveSelection(1, 0); event.accepted = true; }
        else if (event.key === Qt.Key_Up) { root.moveSelection(0, -1); event.accepted = true; }
        else if (event.key === Qt.Key_Down) { root.moveSelection(0, 1); event.accepted = true; }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.activateSelected(); event.accepted = true; }
        else if (event.key === Qt.Key_Escape) { UiState.close(); event.accepted = true; }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 84
        width: Math.max(300, Math.min(880, root.width - 64))
        height: overviewColumn.implicitHeight + 48
        radius: Shape.radiusXl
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
            id: overviewColumn
            x: 24
            y: 24
            width: panel.width - 48
            spacing: 16

            Item {
                width: parent.width
                height: 32

                SectionHeader {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Workspaces"
                    level: "heading"
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Arrow keys to move · Enter to switch · Esc to close"
                    textFormat: Text.PlainText
                    color: Theme.textMuted
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.caption
                }
            }

            EmptyState {
                visible: root.spaces.length === 0
                width: parent.width
                height: 180
                icon: "layout-grid"
                title: "No workspaces"
                message: "Hyprland workspace data is not available right now."
            }

            Grid {
                id: tileGrid
                visible: root.spaces.length > 0
                width: parent.width
                columns: root.columns
                spacing: 12

                Repeater {
                    model: root.spaces

                    Item {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool current: !!modelData.focused || !!modelData.active
                        readonly property bool selected: root.selectedIndex === index
                        width: (tileGrid.width - tileGrid.spacing * (root.columns - 1)) / root.columns
                        height: 112
                        Accessible.role: Accessible.Button
                        Accessible.name: "Workspace " + modelData.id + (current ? ", current workspace" : "")
                            + ", " + (modelData.windowCount > 0 ? modelData.windowCount + (modelData.windowCount === 1 ? " window" : " windows") : "empty")
                        Accessible.selected: selected
                        Accessible.onPressAction: {
                            root.selectedIndex = index;
                            root.activateSelected();
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Shape.radiusMd
                            color: tileMouse.containsMouse ? Theme.surfaceHigh : Theme.surfaceBase
                            border.width: tile.current || tile.selected ? 2 : 1
                            border.color: tile.current ? Theme.accentPrimary
                                : (tile.selected ? Theme.focus : Theme.borderSubtle)
                            antialiasing: true

                            Behavior on color {
                                ColorAnimation { duration: Motion.hover; easing.type: Motion.easeOutCubic }
                            }
                        }

                        Text {
                            x: 16
                            y: 10
                            text: String(tile.modelData.id)
                            textFormat: Text.PlainText
                            color: tile.current ? Theme.accentPrimary : (tile.selected ? Theme.textPrimary : Theme.textSecondary)
                            font.family: Typography.displayFamily
                            font.pixelSize: 42
                            font.weight: Typography.weightSemiBold
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 16
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 14
                            text: tile.modelData.windowCount > 0
                                ? tile.modelData.windowCount + (tile.modelData.windowCount === 1 ? " window" : " windows")
                                : "Empty"
                            textFormat: Text.PlainText
                            color: tile.modelData.windowCount > 0 ? Theme.textSecondary : Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                        }

                        Rectangle {
                            visible: tile.current
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 12
                            anchors.topMargin: 12
                            width: currentLabel.implicitWidth + 16
                            height: 24
                            radius: 12
                            color: Theme.accentContainer
                            antialiasing: true

                            Text {
                                id: currentLabel
                                anchors.centerIn: parent
                                text: "Current"
                                textFormat: Text.PlainText
                                color: Theme.accentOnContainer
                                font.family: Typography.monoFamily
                                font.pixelSize: Typography.meta
                                font.weight: Typography.weightMedium
                            }
                        }

                        Text {
                            visible: !tile.current && tile.modelData.monitorName.length > 0
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 14
                            anchors.topMargin: 14
                            text: tile.modelData.monitorName
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.monoFamily
                            font.pixelSize: Typography.meta
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.forceActiveFocus();
                                root.selectedIndex = index;
                                root.activateSelected();
                            }
                        }
                    }
                }
            }
        }
    }
}
