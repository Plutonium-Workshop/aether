// Pure formatting helpers.

function pad2(n) {
    var v = Math.floor(Math.abs(Number(n) || 0));
    return v < 10 ? "0" + v : String(v);
}

function clockParts(hours, minutes, use24) {
    var h = Number(hours) || 0;
    var m = Number(minutes) || 0;
    if (use24) {
        return { time: pad2(h % 24) + ":" + pad2(m % 60), period: "" };
    }
    var h12 = h % 12;
    if (h12 === 0) h12 = 12;
    return { time: String(h12) + ":" + pad2(m % 60), period: h >= 12 ? "PM" : "AM" };
}

function formatPercent(value) {
    if (typeof value !== "number" || !isFinite(value)) return "";
    return Math.round(Math.min(1, Math.max(0, value)) * 100) + "%";
}

function formatDuration(seconds) {
    if (typeof seconds !== "number" || !isFinite(seconds) || seconds < 0) return "0:00";
    var total = Math.floor(seconds);
    var h = Math.floor(total / 3600);
    var m = Math.floor((total % 3600) / 60);
    var s = total % 60;
    if (h > 0) return String(h) + ":" + pad2(m) + ":" + pad2(s);
    return String(m) + ":" + pad2(s);
}

function formatMinutes(seconds) {
    if (typeof seconds !== "number" || !isFinite(seconds) || seconds <= 0) return "";
    var mins = Math.max(1, Math.round(seconds / 60));
    if (mins < 60) return mins + " min";
    var h = Math.floor(mins / 60);
    var rem = mins % 60;
    return rem === 0 ? h + " h" : h + " h " + rem + " min";
}

function batteryPercent(percentage) {
    if (typeof percentage !== "number" || !isFinite(percentage)) return null;
    return Math.round(Math.min(100, Math.max(0, percentage)));
}

function batteryStateLabel(state) {
    // UPowerDeviceState.toString() returns labels with spaces ("Fully Charged",
    // "Pending Charge"); normalize so both forms map to one label.
    var key = String(state || "").replace(/\s+/g, "").toLowerCase();
    switch (key) {
        case "charging":
        case "pendingcharge":
            return "Charging";
        case "fullycharged":
            return "Fully charged";
        case "discharging":
        case "pendingdischarge":
            return "On battery";
        case "empty":
            return "Empty";
        default:
            return "";
    }
}

function lockBatteryLine(percentage, state) {
    var pct = batteryPercent(percentage);
    if (pct === null) return "";
    var label = batteryStateLabel(state);
    if (label === "Charging" || label === "Fully charged") {
        return label + " · " + pct + "%";
    }
    return pct + "% battery";
}

function batteryIcon(percentage, charging) {
    if (charging) return "battery-charging";
    var pct = batteryPercent(percentage);
    if (pct === null) return "battery";
    if (pct >= 95) return "battery-full";
    if (pct >= 45) return "battery-medium";
    return "battery-low";
}

function uptimeLabel(seconds) {
    if (typeof seconds !== "number" || !isFinite(seconds)) return "";
    return formatMinutes(seconds);
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        pad2: pad2,
        clockParts: clockParts,
        formatPercent: formatPercent,
        formatDuration: formatDuration,
        formatMinutes: formatMinutes,
        batteryPercent: batteryPercent,
        batteryStateLabel: batteryStateLabel,
        lockBatteryLine: lockBatteryLine,
        batteryIcon: batteryIcon
    };
}
