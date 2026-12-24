// Pure lock-screen layout math. The QML lock UI and Node tests share these numbers.

function clamp(v, lo, hi) {
    return Math.min(hi, Math.max(lo, v));
}

// Conservative text-width estimate (in em) for proportional Inter text.
function estimateTextWidth(text, emSize, charFactor) {
    var len = typeof text === "string" ? text.length : 0;
    return len * emSize * (charFactor === undefined ? 0.56 : charFactor);
}

function lockMetrics(input) {
    var width = Math.max(1, Number(input.width) || 1);
    var height = Math.max(1, Number(input.height) || 1);
    var typeScale = clamp(Number(input.typeScale) || 1, 0.85, 1.25);
    var clockScale = clamp(Number(input.clockScale) || 1, 0.85, 1.15);
    var compact = width < 600;
    var wide = width >= 1200;
    var margin = compact ? 24 : (wide ? 64 : 40);
    var groupTop = Math.round((compact ? 0.18 : 0.30) * height);
    var baseClock = compact
        ? clamp(Math.min(width * 0.21, height * 0.14), 56, 112)
        : clamp(Math.min(width * 0.095, height * 0.145), 64, 176);
    var clockSize = baseClock * clockScale;

    var dateText = input.dateText || "";
    var authWidth = compact ? Math.min(420, width - 2 * margin) : 380;
    var authPresent = input.authPresent !== false;
    var secondsOn = input.showSeconds !== false;
    var use24 = input.use24Hour !== false;
    var dateWidth = Math.min(estimateTextWidth(dateText, 15 * typeScale, 0.56), Math.max(1, width - 2 * margin));

    // Clock row width includes minutes, optional AM/PM, and dot-matrix seconds.
    function clockRowWidth(size) {
        var chars = use24 ? 5 : 4; // "HH:MM" or "H:MM"
        var w = chars * size * 0.62;
        if (!use24) w += 12 + size * 0.20 * 2.2; // gap + two-letter AM/PM at meta-ish scale
        if (secondsOn) {
            var secSize = Math.round(size * 0.22);
            w += 16 + 2 * secSize * 0.66;
        }
        return w;
    }

    var maxClockWidth = width * 0.58;
    if (clockRowWidth(clockSize) > maxClockWidth) {
        var ratio = maxClockWidth / clockRowWidth(clockSize);
        clockSize = Math.max(24, Math.floor(clockSize * ratio));
    }
    clockSize = Math.floor(clockSize) === clockSize ? clockSize : Math.round(clockSize);
    if (clockRowWidth(clockSize) > maxClockWidth) {
        clockSize = Math.floor(clockSize);
    }

    var guard = 0;
    while (clockRowWidth(clockSize) > maxClockWidth && clockSize > 24 && guard < 300) {
        clockSize -= 1;
        guard += 1;
    }

    var secSize = Math.round(clockSize * 0.22);
    var clockWidth = clockRowWidth(clockSize);
    // Status wraps inside the auth column, so the auth column bounds its width.
    var essentialWidth = Math.max(clockWidth, dateWidth, 150 * typeScale);
    if (authPresent) essentialWidth = Math.max(essentialWidth, authWidth + 8);

    var protectedMin = authPresent ? 388 : 0;
    var plateauRaw = margin + Math.max(essentialWidth, protectedMin) + 24;
    // Compact/portrait layouts and narrow screens always use the uniform 0.62 veil.
    var uniformVeil = compact || plateauRaw >= width * 0.80;
    var plateau = uniformVeil ? width : plateauRaw;

    return {
        width: width,
        height: height,
        compact: compact,
        wide: wide,
        margin: margin,
        groupTop: groupTop,
        clockSize: clockSize,
        secondsSize: secSize,
        dateSize: 15 * typeScale,
        authWidth: authWidth,
        authHeight: 44,
        fieldGap: 28,
        dateGap: 12,
        dotGap: 10,
        statusGap: 8,
        essentialWidth: essentialWidth,
        plateauWidth: plateau,
        uniformVeil: uniformVeil,
        // The plateau is in device-independent logical pixels from the left edge.
        plateauContained: uniformVeil || (plateau >= margin + essentialWidth + 24 - 0.001),
        wordmarkTop: compact ? 24 : 36,
        infoBottom: compact ? 24 : 36
    };
}

// Compute raw base scrim alpha at a vertical fraction (0 top, 1 bottom).
function baseScrimAlpha(fraction) {
    var t = clamp(fraction, 0, 1);
    if (t <= 0.5) {
        // 0.30 at top -> 0.26 near middle
        return 0.30 + (0.26 - 0.30) * (t / 0.5);
    }
    // 0.26 at middle -> 0.56 at bottom
    return 0.26 + (0.56 - 0.26) * ((t - 0.5) / 0.5);
}

// Reading veil alpha at a horizontal position.
function readingVeilAlpha(x, plateauWidth, width) {
    if (x <= plateauWidth) return 0.62;
    if (plateauWidth >= width) return 0.62;
    var t = clamp((x - plateauWidth) / Math.max(1, width - plateauWidth), 0, 1);
    return 0.62 * (1 - t);
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        lockMetrics: lockMetrics,
        baseScrimAlpha: baseScrimAlpha,
        readingVeilAlpha: readingVeilAlpha,
        clamp: clamp
    };
}
