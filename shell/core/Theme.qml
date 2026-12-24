pragma Singleton
import QtQuick
import Quickshell
import "lib/Palette.js" as Palette

// Semantic color tokens. Components must use these roles, not raw hex values.
Singleton {
    id: root

    readonly property var activeAccent: Palette.accentForMode(Config.appearance.accentMode, Config.dynamicAccent)
    readonly property bool dynamicActive: Config.appearance.accentMode === "dynamic" && Config.dynamicAccent !== null
    readonly property real surfaceOpacity: Math.max(0.88, Math.min(1.0, Config.appearance.surfaceOpacity))

    // Surfaces
    readonly property color bgCanvas: "#08090B"
    readonly property color surfaceLow: "#101318"
    readonly property color surfaceBase: "#15191F"
    readonly property color surfaceHigh: "#1C2129"
    readonly property color surfaceHighest: "#252B35"

    // Text on surfaces
    readonly property color textPrimary: "#F2EFE9"
    readonly property color textSecondary: "#C2C6CC"
    readonly property color textMuted: "#8E959F"
    readonly property color textDisabled: "#606771"

    // Accent roles (only these change with wallpaper or preset)
    readonly property color accentPrimary: activeAccent.primary
    readonly property color accentOn: activeAccent.on
    readonly property color accentContainer: activeAccent.container
    readonly property color accentOnContainer: activeAccent.onContainer
    readonly property color accentSecondary: activeAccent.secondary

    // Status roles (fixed)
    readonly property color error: "#FF7A7A"
    readonly property color errorContainer: "#4A1F24"
    readonly property color errorOnContainer: "#FFDADA"
    readonly property color warning: "#F2C36B"
    readonly property color success: "#7FD6A4"

    // Outlines and washes
    readonly property color borderSubtle: "#262C35"
    readonly property color borderStrong: "#6B7686"
    readonly property color focus: activeAccent.focus ? activeAccent.focus : "#B8D8FF"
    readonly property color scrim: Qt.rgba(4 / 255, 5 / 255, 7 / 255, 0.64)
    readonly property color hoverWash: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pressedWash: Qt.rgba(1, 1, 1, 0.14)
    readonly property color selectedWash: Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, 0.12)

    // Lock-screen tokens (authoritative values in docs/lockscreen.md)
    readonly property color lockPrimary: "#F5F2EC"
    readonly property color lockSecondary: "#D2D5DA"
    readonly property color lockError: "#FFB4B4"
    readonly property color lockFieldFill: Qt.rgba(8 / 255, 9 / 255, 11 / 255, 0.58)
    readonly property color lockFieldBorder: Qt.rgba(1, 1, 1, 0.18)
    readonly property color lockDotInactive: Qt.rgba(1, 1, 1, 0.28)
    readonly property color lockFallbackTop: "#15191F"
    readonly property color lockFallbackBottom: "#101318"

    // Translucent panel fills. Text-bearing surfaces never drop below 88% opacity.
    readonly property color panelFill: Qt.rgba(surfaceHigh.r, surfaceHigh.g, surfaceHigh.b, Math.max(0.88, 0.96 * surfaceOpacity))
    readonly property color islandFill: Qt.rgba(surfaceBase.r, surfaceBase.g, surfaceBase.b, Math.max(0.88, 0.88 * surfaceOpacity))
    readonly property color osdFill: Qt.rgba(surfaceHigh.r, surfaceHigh.g, surfaceHigh.b, 0.96)
    readonly property color toastFill: Qt.rgba(surfaceHigh.r, surfaceHigh.g, surfaceHigh.b, 0.96)

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, a)));
    }
}
