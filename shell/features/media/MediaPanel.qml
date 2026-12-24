import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// MPRIS media panel. Every transport control is gated by the active player's
// MPRIS capability flags; unsupported controls are disabled or hidden.
Item {
    id: root
    anchors.fill: parent
    focus: true

    readonly property bool canSeekBar: MediaService.canSeek && MediaService.lengthSupported && MediaService.length > 0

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
        width: Math.max(280, Math.min(Spacing.mediaWidth, root.width - 32))
        height: mediaColumn.implicitHeight + 40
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
            id: mediaColumn
            x: 20
            y: 20
            width: panel.width - 40
            spacing: 12

            Item {
                width: parent.width
                height: 28

                SectionHeader {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Media"
                    level: "heading"
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: MediaService.available
                    text: MediaService.playerName
                    textFormat: Text.PlainText
                    color: Theme.textMuted
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.caption
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, panel.width - 180)
                }
            }

            EmptyState {
                visible: !MediaService.available
                width: parent.width
                height: 180
                icon: "music"
                title: "No media playing"
                message: MediaService.unavailableReason
            }

            Column {
                visible: MediaService.available
                width: parent.width
                spacing: 12

                Row {
                    width: parent.width
                    spacing: 12

                    Rectangle {
                        width: 64
                        height: 64
                        radius: Shape.radiusSm
                        color: Theme.surfaceHighest
                        border.width: 1
                        border.color: Theme.borderSubtle
                        clip: true
                        antialiasing: true

                        Image {
                            id: artImage
                            anchors.fill: parent
                            source: MediaService.artUrl
                            visible: status === Image.Ready
                            asynchronous: true
                            cache: true
                            fillMode: Image.PreserveAspectCrop
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !artImage.visible
                            text: "A"
                            textFormat: Text.PlainText
                            color: Theme.accentSecondary
                            font.family: Typography.displayFamily
                            font.pixelSize: 30
                            font.weight: Typography.weightSemiBold
                        }
                    }

                    Column {
                        width: parent.width - 76
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Text {
                            width: parent.width
                            text: MediaService.title.length > 0 ? MediaService.title : "Nothing playing"
                            textFormat: Text.PlainText
                            color: MediaService.title.length > 0 ? Theme.textPrimary : Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.title
                            font.weight: Typography.weightSemiBold
                            lineHeight: Typography.titleLine
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            visible: MediaService.artist.length > 0
                            text: MediaService.artist
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.body
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            visible: MediaService.album.length > 0
                            text: MediaService.album
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            elide: Text.ElideRight
                        }
                    }
                }

                Column {
                    visible: MediaService.positionSupported || MediaService.lengthSupported
                    width: parent.width
                    spacing: 2

                    Slider {
                        visible: root.canSeekBar
                        width: parent.width
                        height: 28
                        from: 0
                        to: MediaService.length > 0 ? MediaService.length : 1
                        value: MediaService.position
                        interactive: MediaService.canSeek
                        enabled: MediaService.canSeek
                        label: "Seek"
                        onCommitted: (value) => {
                            MediaService.seekToRatio(value / (MediaService.length > 0 ? MediaService.length : 1));
                        }
                    }

                    ProgressLine {
                        visible: !root.canSeekBar
                        width: parent.width
                        height: 4
                        value: MediaService.positionRatio
                        label: "Playback position"
                    }

                    Item {
                        visible: MediaService.lengthSupported
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: MediaService.positionSupported ? Format.duration(MediaService.position) : "--:--"
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.monoFamily
                            font.pixelSize: Typography.meta
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Format.duration(MediaService.length)
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.monoFamily
                            font.pixelSize: Typography.meta
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 44

                    Row {
                        anchors.centerIn: parent
                        spacing: 2

                        IconButton {
                            buttonSize: 36
                            icon: "skip-back"
                            label: "Previous track"
                            tooltip: "Previous track"
                            enabled: MediaService.canPrevious
                            onClicked: MediaService.previous()
                        }

                        IconButton {
                            buttonSize: 44
                            iconSize: 22
                            icon: MediaService.playing ? "pause" : "play"
                            label: MediaService.playing ? "Pause" : "Play"
                            tooltip: MediaService.playing ? "Pause" : "Play"
                            enabled: MediaService.canToggle
                            selected: MediaService.playing
                            onClicked: MediaService.togglePlaying()
                        }

                        IconButton {
                            buttonSize: 36
                            icon: "skip-forward"
                            label: "Next track"
                            tooltip: "Next track"
                            enabled: MediaService.canNext
                            onClicked: MediaService.next()
                        }

                        IconButton {
                            visible: MediaService.canRaise
                            buttonSize: 36
                            icon: "external-link"
                            label: "Raise player"
                            tooltip: "Raise player"
                            onClicked: MediaService.raisePlayer()
                        }

                        IconButton {
                            visible: MediaService.canQuit
                            buttonSize: 36
                            icon: "x"
                            label: "Quit player"
                            tooltip: "Quit player"
                            destructive: true
                            onClicked: MediaService.quitPlayer()
                        }
                    }
                }

                TextButton {
                    visible: MediaService.playerCount > 1
                    width: parent.width
                    icon: "refresh-cw"
                    text: "Switch player"
                    variant: "ghost"
                    onClicked: MediaService.cyclePlayer()
                }
            }
        }
    }
}
