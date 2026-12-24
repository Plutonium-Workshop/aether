import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../core"
import "../../services"

// One full-screen background layer surface per output. The in-shell wallpaper
// lives here; Hyprland does not draw a separate background.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: window
        required property var modelData

        screen: modelData
        anchors.top: true
        anchors.left: true
        anchors.right: true
        anchors.bottom: true
        color: Theme.bgCanvas
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "aether-background"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            color: Theme.bgCanvas

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.surfaceBase }
                    GradientStop { position: 1.0; color: Theme.surfaceLow }
                }
            }

            Image {
                id: wallpaper
                anchors.fill: parent
                source: WallpaperService.wallpaperUrl
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
                visible: status === Image.Ready
                fillMode: WallpaperService.fit === "fill"
                    ? Image.PreserveAspectCrop
                    : (WallpaperService.fit === "fit" ? Image.PreserveAspectFit : Image.Pad)
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                sourceSize: WallpaperService.fit === "center"
                    ? Qt.size(0, 0)
                    : Qt.size(Math.max(1, Math.round(window.width)),
                              Math.max(1, Math.round(window.height)))
            }
        }
    }
}
