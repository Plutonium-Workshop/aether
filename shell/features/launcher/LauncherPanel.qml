import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Application launcher: live search over installed desktop entries.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property string query: ""
    property int selectedIndex: 0

    readonly property var results: LauncherService.search(root.query, 60)
    readonly property real maxPanelHeight: Math.max(220, root.height - 82)
    readonly property real listMaxHeight: Math.max(56, root.maxPanelHeight - 60 - 32)
    readonly property real listHeight: root.results.length === 0
        ? 160
        : Math.min(root.listMaxHeight, root.results.length * 56)
    readonly property real panelHeight: Math.min(root.maxPanelHeight, 60 + root.listHeight + 32)

    function launchSelected() {
        if (root.selectedIndex < 0 || root.selectedIndex >= root.results.length) return;
        var app = root.results[root.selectedIndex];
        if (LauncherService.launch(app)) UiState.close();
    }

    function moveSelection(delta) {
        if (root.results.length === 0) return;
        root.selectedIndex = (root.selectedIndex + delta + root.results.length) % root.results.length;
        resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    onResultsChanged: {
        if (root.selectedIndex >= root.results.length) {
            root.selectedIndex = root.results.length > 0 ? root.results.length - 1 : 0;
        }
    }

    Component.onCompleted: searchField.inputItem.forceActiveFocus()

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Down) {
            root.moveSelection(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            root.moveSelection(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            UiState.close();
            event.accepted = true;
        }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 66
        width: Math.max(280, Math.min(Spacing.launcherWidth, root.width - 48))
        height: root.panelHeight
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

        Icon {
            x: 24
            y: 8 + Math.round((44 - 18) / 2)
            name: "search"
            size: 18
            color: Theme.textMuted
            z: 2
        }

        TextField {
            id: searchField
            x: 8
            y: 8
            width: panel.width - 16
            inputHeight: 44
            horizontalPadding: 42
            fieldColor: Theme.surfaceBase
            placeholderText: "Search applications"
            label: "Search applications"
            showClear: true
            onTextEdited: (text) => {
                root.query = text;
                root.selectedIndex = 0;
            }
            onAccepted: root.launchSelected()
        }

        ListView {
            id: resultsList
            x: 8
            y: 60
            width: panel.width - 16
            height: root.listHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.results
            spacing: 0

            delegate: Rectangle {
                id: resultRow
                required property var modelData
                required property int index
                readonly property bool current: root.selectedIndex === index
                readonly property bool favorite: LauncherService.isFavorite(modelData.id)
                width: ListView.view.width
                height: 56
                radius: Shape.radiusSm
                color: resultMouse.containsMouse && !current ? Theme.hoverWash : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData.name
                Accessible.description: (modelData.genericName || modelData.comment || "Application") + (favorite ? ", favorite" : "")
                Accessible.selected: current
                Accessible.onPressAction: {
                    root.selectedIndex = index;
                    root.launchSelected();
                }

                Rectangle {
                    anchors.fill: parent
                    visible: resultRow.current
                    radius: Shape.radiusSm
                    color: Theme.selectedWash
                    border.width: 1
                    border.color: Theme.alpha(Theme.accentPrimary, 0.45)
                    antialiasing: true
                }

                Rectangle {
                    id: letterTile
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: Shape.radiusSm
                    color: Theme.surfaceHighest
                    border.width: 1
                    border.color: resultRow.current ? Theme.alpha(Theme.accentPrimary, 0.45) : Theme.borderSubtle
                    antialiasing: true

                    Text {
                        anchors.centerIn: parent
                        text: {
                            var n = String(resultRow.modelData.name || "?");
                            return n.length > 0 ? n.charAt(0).toUpperCase() : "?";
                        }
                        textFormat: Text.PlainText
                        color: resultRow.current ? Theme.accentPrimary : Theme.textPrimary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.title
                        font.weight: Typography.weightSemiBold
                    }
                }

                Column {
                    anchors.left: letterTile.right
                    anchors.leftMargin: Spacing.space3
                    anchors.right: favoriteButton.left
                    anchors.rightMargin: Spacing.space2
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        text: resultRow.modelData.name
                        textFormat: Text.PlainText
                        color: Theme.textPrimary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.bodyL
                        font.weight: resultRow.current ? Typography.weightSemiBold : Typography.weightMedium
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: resultRow.modelData.genericName && resultRow.modelData.genericName.length > 0
                            ? resultRow.modelData.genericName
                            : (resultRow.modelData.comment && resultRow.modelData.comment.length > 0
                                ? resultRow.modelData.comment
                                : (resultRow.favorite ? "Favorite" : "Application"))
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        elide: Text.ElideRight
                    }
                }

                IconButton {
                    id: favoriteButton
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: 32
                    iconSize: 16
                    icon: "star"
                    selected: resultRow.favorite
                    label: resultRow.favorite ? ("Remove " + resultRow.modelData.name + " from favorites") : ("Add " + resultRow.modelData.name + " to favorites")
                    tooltip: resultRow.favorite ? "Remove from favorites" : "Add to favorites"
                    onClicked: LauncherService.toggleFavorite(resultRow.modelData.id)
                }

                MouseArea {
                    id: resultMouse
                    anchors.fill: parent
                    anchors.rightMargin: 40
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    onClicked: {
                        searchField.inputItem.forceActiveFocus();
                        root.selectedIndex = index;
                        root.launchSelected();
                    }
                }
            }
        }

        Item {
            visible: root.results.length === 0
            x: 8
            y: 60
            width: panel.width - 16
            height: Math.min(root.listHeight, 160)

            EmptyState {
                anchors.centerIn: parent
                compact: true
                icon: "search"
                title: root.query.length > 0 ? "No applications found" : "No applications available"
                message: root.query.length > 0
                    ? "Try a different name or keyword."
                    : "No desktop entries were found."
            }
        }

        Item {
            x: 12
            y: panel.height - 32
            width: panel.width - 24
            height: 24

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Enter to launch · Esc to close"
                textFormat: Text.PlainText
                color: Theme.textMuted
                font.family: Typography.uiFamily
                font.pixelSize: Typography.caption
            }

            Text {
                anchors.right: parent.right
                anchors.left: parent.left
                anchors.leftMargin: 170
                anchors.verticalCenter: parent.verticalCenter
                visible: LauncherService.lastError.length > 0
                horizontalAlignment: Text.AlignRight
                text: LauncherService.lastError
                textFormat: Text.PlainText
                color: Theme.error
                font.family: Typography.uiFamily
                font.pixelSize: Typography.caption
                elide: Text.ElideRight
            }
        }
    }
}
