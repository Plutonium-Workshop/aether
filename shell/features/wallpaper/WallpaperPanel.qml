import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Local wallpaper gallery. Sources: bundled assets, ~/Pictures, ~/Wallpapers,
// and ~/.config/aether/wallpapers (max depth 2). No remote fetching.
Item {
    id: root
    anchors.fill: parent
    focus: true

    readonly property string accentStatus: {
        if (Config.appearance.accentMode !== "dynamic") {
            return "Accent preset: " + (Config.appearance.accentMode === "signal" ? "Signal" : "Frost") + ". Choose Dynamic accent to derive color from the wallpaper.";
        }
        switch (WallpaperService.cacheStatus) {
        case "analyzing": return "Analyzing wallpaper colors…";
        case "cached": return "Dynamic accent restored from the palette cache.";
        case "dynamic": return "Dynamic accent updated from the wallpaper.";
        case "fallback": return "This wallpaper has no usable accent color; using the Frost fallback.";
        case "error": return "Could not analyze the wallpaper: " + WallpaperService.error;
        default: return "Dynamic accent is on.";
        }
    }

    Component.onCompleted: {
        WallpaperService.refreshGallery();
        root.forceActiveFocus();
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            UiState.close();
            event.accepted = true;
        }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 66
        width: Math.max(320, Math.min(780, root.width - 48))
        height: Math.min(root.height - 90, 600)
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
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Wallpaper"
                level: "heading"
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: 32
                iconSize: 17
                icon: "refresh-cw"
                label: "Rescan wallpapers"
                tooltip: "Rescan wallpapers"
                enabled: !WallpaperService.scanningGallery
                onClicked: WallpaperService.refreshGallery()
            }
        }

        Text {
            id: accentText
            x: 20
            y: 60
            width: panel.width - 40
            text: root.accentStatus
            textFormat: Text.PlainText
            color: WallpaperService.cacheStatus === "error" && Config.appearance.accentMode === "dynamic" ? Theme.error : Theme.textSecondary
            font.family: Typography.uiFamily
            font.pixelSize: Typography.caption
            lineHeight: Typography.captionLine
            wrapMode: Text.WordWrap
        }

        Item {
            id: fitRow
            x: 20
            y: accentText.y + accentText.implicitHeight + 12
            width: panel.width - 40
            height: 36

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Fit"
                textFormat: Text.PlainText
                color: Theme.textSecondary
                font.family: Typography.uiFamily
                font.pixelSize: Typography.label
            }

            SegmentedControl {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(300, parent.width - 60)
                options: [
                    { value: "fill", label: "Fill" },
                    { value: "fit", label: "Fit" },
                    { value: "center", label: "Center" }
                ]
                currentValue: Config.appearance.wallpaperFit
                label: "Wallpaper fit"
                onSelected: (value) => WallpaperService.setFit(value)
            }
        }

        GridView {
            id: galleryGrid
            x: 20
            y: fitRow.y + fitRow.height + 14
            width: panel.width - 40
            height: panel.height - y - 46
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / 3
            cellHeight: 162
            model: WallpaperService.gallery

            delegate: Item {
                id: entry
                required property var modelData
                readonly property bool current: WallpaperService.isCurrent(modelData)
                width: galleryGrid.cellWidth
                height: galleryGrid.cellHeight
                Accessible.role: Accessible.Button
                Accessible.name: "Wallpaper " + modelData.name + (current ? ", current" : "")
                Accessible.selected: current
                Accessible.onPressAction: WallpaperService.applyWallpaper(modelData.configValue, Config.appearance.wallpaperFit)

                Item {
                    x: 6
                    y: 6
                    width: entry.width - 12
                    height: 126

                    Rectangle {
                        anchors.fill: parent
                        radius: Shape.radiusSm
                        color: Theme.surfaceHighest
                        border.width: entry.current ? 2 : 1
                        border.color: entry.current ? Theme.accentPrimary : Theme.borderSubtle
                        clip: true
                        antialiasing: true

                        Image {
                            id: thumbImage
                            anchors.fill: parent
                            anchors.margins: entry.current ? 2 : 1
                            source: entry.modelData.url
                            sourceSize: Qt.size(360, 240)
                            asynchronous: true
                            cache: true
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: !thumbImage.visible
                            name: "image"
                            size: 24
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        visible: entry.current
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 8
                        anchors.topMargin: 8
                        width: currentBadge.implicitWidth + 14
                        height: 22
                        radius: 11
                        color: Theme.accentContainer
                        antialiasing: true

                        Text {
                            id: currentBadge
                            anchors.centerIn: parent
                            text: "Current"
                            textFormat: Text.PlainText
                            color: Theme.accentOnContainer
                            font.family: Typography.monoFamily
                            font.pixelSize: 10
                            font.weight: Typography.weightMedium
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.forceActiveFocus();
                            WallpaperService.applyWallpaper(entry.modelData.configValue, Config.appearance.wallpaperFit);
                        }
                    }
                }

                Text {
                    x: 8
                    y: 136
                    width: entry.width - 16
                    text: entry.modelData.name
                    textFormat: Text.PlainText
                    color: entry.current ? Theme.accentPrimary : Theme.textSecondary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.caption
                    font.weight: entry.current ? Typography.weightSemiBold : Typography.weightRegular
                    elide: Text.ElideRight
                }
            }
        }

        EmptyState {
            visible: WallpaperService.gallery.length === 0
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 30
            width: panel.width - 80
            height: 180
            icon: "image"
            title: WallpaperService.scanningGallery ? "Scanning wallpapers" : "No wallpapers found"
            message: WallpaperService.scanningGallery
                ? "Looking for local image files."
                : "Add PNG, JPEG or WebP files to ~/Pictures, ~/Wallpapers or ~/.config/aether/wallpapers."
        }

        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            text: "Selecting a wallpaper applies it immediately. Bundled wallpapers are read-only."
            textFormat: Text.PlainText
            color: Theme.textMuted
            font.family: Typography.uiFamily
            font.pixelSize: Typography.caption
            elide: Text.ElideRight
        }
    }
}
