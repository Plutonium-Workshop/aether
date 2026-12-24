pragma Singleton
import QtQuick
import Quickshell
import "lib/Format.js" as FormatLib

// Formatting helpers shared by lock screen, bar, and panels.
Singleton {
    id: root

    function pad2(n) { return FormatLib.pad2(n); }
    function clockParts(hours, minutes, use24) { return FormatLib.clockParts(hours, minutes, use24); }
    function percent(value) { return FormatLib.formatPercent(value); }
    function duration(seconds) { return FormatLib.formatDuration(seconds); }
    function minutes(seconds) { return FormatLib.formatMinutes(seconds); }
    function batteryPercent(value) { return FormatLib.batteryPercent(value); }
    function batteryIcon(percentage, charging) { return FormatLib.batteryIcon(percentage, charging); }
    function lockBatteryLine(percentage, state) { return FormatLib.lockBatteryLine(percentage, state); }
    function batteryStateLabel(state) { return FormatLib.batteryStateLabel(state); }

    function clock(date, use24Hour) {
        var d = date instanceof Date ? date : new Date();
        return FormatLib.clockParts(d.getHours(), d.getMinutes(), use24Hour);
    }

    function seconds(date) {
        var d = date instanceof Date ? date : new Date();
        return FormatLib.pad2(d.getSeconds());
    }

    function dateText(date, pattern) {
        var d = date instanceof Date ? date : new Date();
        var p = (pattern && String(pattern).length > 0) ? String(pattern) : "dddd, d MMMM";
        try {
            var out = Qt.formatDate(d, p);
            return out && out.length > 0 ? out : Qt.formatDate(d, "dddd, d MMMM");
        } catch (e) {
            return Qt.formatDate(d, "dddd, d MMMM");
        }
    }

    function shortDate(date, pattern) {
        var d = date instanceof Date ? date : new Date();
        return dateText(d, pattern || "ddd d MMM");
    }

    function timeStamp(date) {
        var d = date instanceof Date ? date : new Date();
        return Qt.formatTime(d, "HH:mm");
    }

    function monthTitle(year, monthIndex) {
        var d = new Date(year, monthIndex, 1);
        return Qt.formatDate(d, "MMMM yyyy");
    }

    function weekdayShort(dayIndex) {
        // 0 = Monday in the calendar grid.
        var base = new Date(2024, 0, 1 + dayIndex); // 1 Jan 2024 was a Monday
        return Qt.formatDate(base, "ddd");
    }

    function dayNumber(date) {
        return date instanceof Date ? date.getDate() : 1;
    }

    function isSameDay(a, b) {
        return a && b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }

    function truncate(text, maxLength) {
        var s = String(text || "");
        if (s.length <= maxLength) return s;
        return s.slice(0, Math.max(0, maxLength - 1)) + "…";
    }
}
