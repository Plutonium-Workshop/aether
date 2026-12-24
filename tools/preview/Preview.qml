// Aether Windows-only token/layout preview fixture.
// NOT the product shell. No Quickshell, no PAM, no services, no lock behavior.
// Colors mirror themes/default/theme.json and docs/design-system.md for a
// visual sanity check on a Windows Qt 6 'qml' runtime only.

import QtQuick
import QtQuick.Window

Window {
    id: win
    width: 1180
    height: 760
    visible: true
    title: "Aether token preview (fixture only - not the product shell)"
    color: "#08090B"

    FontLoader { id: inter; source: "assets/fonts/inter/Inter-Regular.ttf" }
    FontLoader { id: interMedium; source: "assets/fonts/inter/Inter-Medium.ttf" }
    FontLoader { id: interSemi; source: "assets/fonts/inter/Inter-SemiBold.ttf" }
    FontLoader { id: mono; source: "assets/fonts/jetbrains-mono/JetBrainsMono-Medium.ttf" }
    FontLoader { id: doto; source: "assets/fonts/doto/Doto.ttf" }

    readonly property color canvas: "#08090B"
    readonly property color surfaceLow: "#101318"
    readonly property color surfaceBase: "#15191F"
    readonly property color surfaceHigh: "#1C2129"
    readonly property color surfaceHighest: "#252B35"
    readonly property color textPrimary: "#F2EFE9"
    readonly property color textSecondary: "#C2C6CC"
    readonly property color textMuted: "#8E959F"
    readonly property color accent: "#A8CEFF"
    readonly property color accentOn: "#0B223A"
    readonly property color signalRed: "#FF5C5C"
    readonly property color lockPrimary: "#F5F2EC"
    readonly property color lockSecondary: "#D2D5DA"
    readonly property color error: "#FF7A7A"

    Image {
        anchors.fill: parent
        source: "assets/wallpaper/aether-default.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
    }

    // Reading veil fixture (0.62 plateau to the right)
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#08090B" }
            GradientStop { position: 0.48; color: "#08090B" }
            GradientStop { position: 0.78; color: "#08090B00" }
            GradientStop { position: 1.0; color: "#08090B" }
        }
    }

    Column {
        x: 64
        y: 32
        spacing: 28

        Row {
            spacing: 8
            Rectangle { width: 12; height: 12; radius: 6; color: win.accent; anchors.verticalCenter: parent.verticalCenter }
            Text {
                text: "AETHER  ·  WINDOWS TOKEN PREVIEW FIXTURE"
                color: win.lockSecondary
                font.family: mono.status === FontLoader.Ready ? mono.name : "monospace"
                font.pixelSize: 11
                font.letterSpacing: 2
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Item {
            width: 520; height: 170
            Text {
                id: minutes
                text: "21:47"
                color: win.lockPrimary
                font.family: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
                font.pixelSize: 132
                font.weight: Font.Light
                font.letterSpacing: -4.6
                lineHeight: 0.94
            }
            Text {
                anchors.left: minutes.right
                anchors.leftMargin: 16
                anchors.bottom: minutes.bottom
                anchors.bottomMargin: 10
                text: "04"
                color: win.accent
                font.family: doto.status === FontLoader.Ready ? doto.name : "sans-serif"
                font.pixelSize: 29
                font.weight: Font.DemiBold
            }
        }

        Text {
            text: "Tuesday, 23 December"
            color: win.lockSecondary
            font.family: interMedium.status === FontLoader.Ready ? interMedium.name : "sans-serif"
            font.pixelSize: 15
            font.weight: Font.Medium
        }

        Row {
            spacing: 5
            Rectangle { width: 4; height: 4; radius: 2; color: win.accent }
            Rectangle { width: 4; height: 4; radius: 2; color: "#FFFFFF47" }
            Rectangle { width: 4; height: 4; radius: 2; color: "#FFFFFF47" }
        }

        Rectangle {
            width: 380; height: 44; radius: 10
            color: "#08090B94"
            border.width: 1; border.color: "#FFFFFF2E"
            Text {
                anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
                text: "Enter password"
                color: win.lockSecondary
                font.family: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
                font.pixelSize: 15
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter
                width: 30; height: 30; radius: 8; color: "#FFFFFF14"
                Text { anchors.centerIn: parent; text: "→"; color: win.accent; font.pixelSize: 18 }
            }
        }

        Text {
            text: "Static fixture: no PAM prompt, no input, no lock behavior. Use Arch + Hyprland for the real shell."
            color: win.lockSecondary
            font.family: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
            font.pixelSize: 12
        }
    }

    // Token swatches
    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        width: 430; height: 260
        radius: 16
        color: "#1C2129F5"
        border.width: 1; border.color: "#262C35"

        Column {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            Text {
                text: "TOKENS (FIXTURE VALUES)"
                color: win.textMuted
                font.family: mono.status === FontLoader.Ready ? mono.name : "monospace"
                font.pixelSize: 11
                font.letterSpacing: 1.2
            }

            Row {
                spacing: 8
                Repeater {
                    model: [
                        { c: "#08090B", n: "canvas" }, { c: "#101318", n: "low" },
                        { c: "#15191F", n: "base" }, { c: "#1C2129", n: "high" },
                        { c: "#252B35", n: "highest" }
                    ]
                    Column {
                        spacing: 4
                        Rectangle {
                            width: 70; height: 42; radius: 8
                            color: modelData.c; border.width: 1; border.color: "#262C35"
                        }
                        Text {
                            text: modelData.n; color: win.textSecondary
                            font.family: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
                            font.pixelSize: 11
                        }
                    }
                }
            }

            Row {
                spacing: 8
                Repeater {
                    model: [
                        { c: "#A8CEFF", n: "accent / Frost" },
                        { c: "#FF5C5C", n: "Signal" },
                        { c: "#FF7A7A", n: "error" },
                        { c: "#7FD6A4", n: "success" },
                        { c: "#F2C36B", n: "warning" }
                    ]
                    Column {
                        spacing: 4
                        Rectangle { width: 70; height: 26; radius: 6; color: modelData.c }
                        Text {
                            text: modelData.n; color: win.textSecondary
                            font.family: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
                            font.pixelSize: 10
                        }
                    }
                }
            }

            Text {
                text: "Inter · JetBrains Mono · Doto  |  radii 8 / 12 / 16 / 20  |  spacing 4 px grid"
                color: win.textSecondary
                font.family: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
                font.pixelSize: 12
            }
        }
    }
}
