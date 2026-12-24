pragma Singleton
import QtQuick
import Quickshell

// Type scale, weights and bundled font loading. Sizes and line heights scale
// together with typography.scale; spacing and layout do not.
Singleton {
    id: root

    readonly property real scale: {
        var v = Number(Config.typography.scale);
        return isFinite(v) ? Math.max(0.85, Math.min(1.25, v)) : 1.0;
    }

    // FontLoader instances register the bundled families with Qt.
    FontLoader { id: interRegular; source: Qt.resolvedUrl("../assets/fonts/inter/Inter-Regular.ttf") }
    FontLoader { id: interMedium; source: Qt.resolvedUrl("../assets/fonts/inter/Inter-Medium.ttf") }
    FontLoader { id: interSemiBold; source: Qt.resolvedUrl("../assets/fonts/inter/Inter-SemiBold.ttf") }
    FontLoader { id: interBold; source: Qt.resolvedUrl("../assets/fonts/inter/Inter-Bold.ttf") }
    FontLoader { id: monoRegular; source: Qt.resolvedUrl("../assets/fonts/jetbrains-mono/JetBrainsMono-Regular.ttf") }
    FontLoader { id: monoMedium; source: Qt.resolvedUrl("../assets/fonts/jetbrains-mono/JetBrainsMono-Medium.ttf") }
    FontLoader { id: displayDoto; source: Qt.resolvedUrl("../assets/fonts/doto/Doto.ttf") }

    readonly property string configuredUi: Config.typography.uiFamily
    readonly property string configuredMono: Config.typography.monoFamily
    readonly property string configuredDisplay: Config.typography.displayFamily

    readonly property string uiFamily: {
        if (configuredUi === "Inter" && interRegular.status === FontLoader.Ready)
            return interRegular.name.length > 0 ? interRegular.name : "Inter";
        return configuredUi.length > 0 ? configuredUi : "sans-serif";
    }
    readonly property string monoFamily: {
        if (configuredMono === "JetBrains Mono" && monoRegular.status === FontLoader.Ready)
            return monoRegular.name.length > 0 ? monoRegular.name : "JetBrains Mono";
        return configuredMono.length > 0 ? configuredMono : "monospace";
    }
    readonly property string displayFamily: {
        if (configuredDisplay === "Doto" && displayDoto.status === FontLoader.Ready)
            return displayDoto.name.length > 0 ? displayDoto.name : "Doto";
        return configuredDisplay.length > 0 ? configuredDisplay : "sans-serif";
    }

    readonly property int weightLight: Font.Light
    readonly property int weightRegular: Font.Normal
    readonly property int weightMedium: Font.Medium
    readonly property int weightSemiBold: Font.DemiBold
    readonly property int weightBold: Font.Bold

    // Sizes (logical px at scale 1.0, multiplied by typography.scale)
    readonly property real displayXl: 148 * scale
    readonly property real displayL: 64 * scale
    readonly property real headingL: 28 * scale
    readonly property real headingM: 20 * scale
    readonly property real title: 16 * scale
    readonly property real body: 14 * scale
    readonly property real bodyL: 15 * scale
    readonly property real label: 13 * scale
    readonly property real caption: 12 * scale
    readonly property real meta: 11 * scale
    readonly property real metaDot: 32 * scale
    readonly property real clockDate: 15 * scale

    // Line-height multipliers
    readonly property real displayXlLine: 0.94
    readonly property real displayLLine: 1.0
    readonly property real headingLLine: 1.2
    readonly property real headingMLine: 1.25
    readonly property real titleLine: 1.35
    readonly property real bodyLine: 1.45
    readonly property real bodyLLine: 1.45
    readonly property real labelLine: 1.35
    readonly property real captionLine: 1.35
    readonly property real metaLine: 1.45
    readonly property real metaDotLine: 1.0

    // Tracking multipliers (em), applied as size * tracking
    readonly property real trackingDisplayXl: -0.035
    readonly property real trackingDisplayL: -0.03
    readonly property real trackingHeadingL: -0.02
    readonly property real trackingHeadingM: -0.01
    readonly property real trackingMeta: 0.06
    readonly property real trackingWordmark: 0.18
}
