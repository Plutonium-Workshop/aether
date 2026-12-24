// Parse `cliphist list` output. Pure functions; never logs content.

function oneLine(text, maxLength) {
    var s = String(text || "").replace(/\s+/g, " ").trim();
    var limit = maxLength || 120;
    return s.length > limit ? s.slice(0, limit - 1) + "…" : s;
}

function parseList(output) {
    var lines = String(output || "").split(/\r?\n/);
    var items = [];
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        if (!line) continue;
        var tab = line.indexOf("\t");
        if (tab <= 0) continue;
        var idText = line.slice(0, tab).trim();
        if (!/^\d+$/.test(idText)) continue;
        var preview = line.slice(tab + 1);
        var binary = /^\s*\[\[\s*binary data/i.test(preview);
        var isImage = binary && /(png|jpe?g|webp|gif|bmp|tiff|image)/i.test(preview);
        items.push({
            id: parseInt(idText, 10),
            preview: preview,
            isImage: isImage,
            isBinary: binary,
            label: isImage ? "Image" : oneLine(preview)
        });
    }
    // cliphist lists newest first; keep that order explicitly by descending id.
    items.sort(function (a, b) { return b.id - a.id; });
    return items;
}

function filterItems(items, query) {
    var q = String(query || "").trim().toLowerCase();
    if (!q) return items;
    var out = [];
    for (var i = 0; i < items.length; i++) {
        if (String(items[i].label || items[i].preview || "").toLowerCase().indexOf(q) >= 0) out.push(items[i]);
    }
    return out;
}

function limitItems(items, limit) {
    if (!Array.isArray(items)) return [];
    var n = Math.max(1, Number(limit) || 50);
    return items.slice(0, n);
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        parseList: parseList,
        filterItems: filterItems,
        limitItems: limitItems,
        oneLine: oneLine
    };
}
