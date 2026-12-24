import QtQuick
import "../../core"
import "../../ui"
import "../../services"
import "../../core/lib/Clipboard.js" as ClipboardLib

// Clipboard history through cliphist. Selecting an entry restores it to the
// clipboard and closes the panel; v1 does not inject paste keystrokes.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property string query: ""
    property bool confirmClear: false

    readonly property var filtered: ClipboardLib.filterItems(ClipboardService.items, root.query)
    readonly property bool canBrowse: ClipboardService.available && ClipboardService.enabled

    Component.onCompleted: {
        ClipboardService.clearError();
        ClipboardService.refresh();
        searchField.inputItem.forceActiveFocus();
    }

    Connections {
        target: ClipboardService
        function onRestored(id) {
            UiState.close();
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            UiState.close();
            event.accepted = true;
        }
    }

    Timer {
        id: confirmTimer
        interval: 4000
        repeat: false
        onTriggered: root.confirmClear = false
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 66
        width: Math.max(320, Math.min(Spacing.clipboardWidth, root.width - 48))
        height: Math.min(root.height - 90, 580)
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

        Item {
            id: header
            x: 20
            y: 20
            width: panel.width - 40
            height: 36

            SectionHeader {
                id: headerTitle
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Clipboard"
                level: "heading"
            }

            Text {
                anchors.left: headerTitle.right
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: headerButtons.left
                anchors.rightMargin: 8
                text: ClipboardService.statusText + " · " + root.filtered.length + " of " + ClipboardService.limit
                textFormat: Text.PlainText
                color: Theme.textMuted
                font.family: Typography.monoFamily
                font.pixelSize: Typography.meta
                elide: Text.ElideRight
            }

            Row {
                id: headerButtons
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                TextButton {
                    text: ClipboardService.paused ? "Resume" : "Pause"
                    icon: ClipboardService.paused ? "play" : "pause"
                    variant: "ghost"
                    implicitHeight: 32
                    enabled: ClipboardService.available && ClipboardService.enabled
                    onClicked: ClipboardService.togglePaused()
                }

                TextButton {
                    text: root.confirmClear ? "Confirm clear" : "Clear all"
                    icon: "trash-2"
                    variant: root.confirmClear ? "danger" : "ghost"
                    implicitHeight: 32
                    enabled: ClipboardService.available && ClipboardService.enabled && ClipboardService.items.length > 0
                    onClicked: {
                        if (root.confirmClear) {
                            root.confirmClear = false;
                            confirmTimer.stop();
                            ClipboardService.clearAll();
                        } else {
                            root.confirmClear = true;
                            confirmTimer.restart();
                        }
                    }
                }
            }

        }

        Text {
            visible: root.confirmClear
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.top: header.bottom
            anchors.topMargin: 2
            text: "This deletes every entry from cliphist history."
            textFormat: Text.PlainText
            color: Theme.error
            font.family: Typography.uiFamily
            font.pixelSize: Typography.caption
        }

        TextField {
            id: searchField
            x: 20
            y: 68
            width: panel.width - 40
            inputHeight: 40
            fieldColor: Theme.surfaceBase
            placeholderText: "Search clipboard history"
            label: "Search clipboard history"
            showClear: true
            onTextEdited: (text) => root.query = text
        }

        Item {
            id: controls
            x: 20
            y: 116
            width: panel.width - 40
            height: 36

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Toggle {
                    checked: ClipboardService.enabled
                    label: "Capture clipboard history"
                    enabled: ClipboardService.available
                    onToggled: (value) => ClipboardService.setEnabled(value)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Capture clipboard history"
                    textFormat: Text.PlainText
                    color: ClipboardService.available ? Theme.textSecondary : Theme.textDisabled
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.label
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Selecting copies to clipboard and closes"
                textFormat: Text.PlainText
                color: Theme.textMuted
                font.family: Typography.uiFamily
                font.pixelSize: Typography.caption
            }
        }

        // Unavailable / disabled / checking states
        Item {
            visible: !ClipboardService.checked
            x: 20
            y: 160
            width: panel.width - 40
            height: 160

            EmptyState {
                anchors.centerIn: parent
                icon: "clipboard"
                title: "Checking clipboard support"
                message: "Looking for cliphist and wl-clipboard."
            }
        }

        Item {
            visible: ClipboardService.checked && !ClipboardService.available
            x: 20
            y: 160
            width: panel.width - 40
            height: 160

            EmptyState {
                anchors.centerIn: parent
                icon: "clipboard"
                title: "Clipboard history unavailable"
                message: ClipboardService.unavailableReason
            }
        }

        Item {
            visible: ClipboardService.checked && ClipboardService.available && !ClipboardService.enabled
            x: 20
            y: 160
            width: panel.width - 40
            height: 160

            EmptyState {
                anchors.centerIn: parent
                icon: "clipboard"
                title: "Clipboard history is off"
                message: "Turn on Capture clipboard history to record copied text and images."
            }
        }

        // Entry list
        Flickable {
            id: listFlick
            visible: root.canBrowse
            x: 20
            y: 156
            width: panel.width - 40
            height: panel.height - 156 - 44
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: entryColumn.height

            Column {
                id: entryColumn
                width: listFlick.width
                spacing: 6

                Repeater {
                    model: root.filtered

                    Rectangle {
                        id: entryRow
                        required property var modelData
                        width: entryColumn.width
                        height: 52
                        radius: Shape.radiusSm
                        color: rowMouse.containsMouse ? Theme.hoverWash : Theme.surfaceBase
                        border.width: 1
                        border.color: Theme.borderSubtle
                        antialiasing: true
                        Accessible.role: Accessible.ListItem
                        Accessible.name: (modelData.isImage ? "Image entry" : "Text entry") + ": " + modelData.label
                        Accessible.onPressAction: {
                            if (ClipboardService.restore(modelData)) root.forceActiveFocus();
                        }

                        Rectangle {
                            id: typeBadge
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28
                            radius: 6
                            color: Theme.surfaceHighest
                            antialiasing: true

                            Icon {
                                anchors.centerIn: parent
                                name: entryRow.modelData.isImage ? "image" : "type"
                                size: 15
                                color: Theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: typeBadge.right
                            anchors.leftMargin: 10
                            anchors.right: deleteButton.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: entryRow.modelData.isImage ? "Image" : entryRow.modelData.label
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.body
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: entryRow.modelData.isImage ? "Image entry" : "Text entry"
                                textFormat: Text.PlainText
                                color: Theme.textMuted
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.meta
                            }
                        }

                        IconButton {
                            id: deleteButton
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            buttonSize: 32
                            iconSize: 16
                            icon: "trash-2"
                            label: "Delete entry"
                            tooltip: "Delete entry"
                            onClicked: ClipboardService.deleteItem(entryRow.modelData)
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            anchors.rightMargin: 44
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (ClipboardService.restore(entryRow.modelData)) root.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

        EmptyState {
            visible: root.canBrowse && root.filtered.length === 0
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 40
            width: panel.width - 80
            height: 160
            icon: root.query.length > 0 ? "search" : "clipboard"
            title: root.query.length > 0 ? "No matching entries" : "Clipboard history is empty"
            message: root.query.length > 0
                ? "Try a different search."
                : "Copied text and images will appear here."
        }

        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            visible: text.length > 0
            text: ClipboardService.lastError
            textFormat: Text.PlainText
            color: Theme.error
            font.family: Typography.uiFamily
            font.pixelSize: Typography.caption
            elide: Text.ElideRight
        }
    }
}
