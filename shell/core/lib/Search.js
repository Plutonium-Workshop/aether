// Fuzzy search scoring for the launcher. Pure functions.

function normalize(value) {
    return String(value || "").toLowerCase().trim();
}

// Subsequence score with rewards for consecutive matches and word starts.
// Returns -1 when the query is not a subsequence of the target.
function scoreText(query, target) {
    var q = normalize(query);
    var t = normalize(target);
    if (q.length === 0) return 0;
    if (t.length === 0) return -1;
    if (t === q) return 1000;
    if (t.indexOf(q) === 0) return 800 - (t.length - q.length);
    var direct = t.indexOf(q);
    if (direct >= 0) return 600 - direct;

    var qi = 0;
    var score = 0;
    var lastMatch = -2;
    var firstMatch = -1;
    for (var ti = 0; ti < t.length && qi < q.length; ti++) {
        if (t[ti] !== q[qi]) continue;
        if (firstMatch < 0) firstMatch = ti;
        score += 10;
        if (ti === lastMatch + 1) score += 14;
        if (ti === 0 || t[ti - 1] === " " || t[ti - 1] === "-" || t[ti - 1] === "_" || t[ti - 1] === ".") score += 18;
        else if (ti > 0 && t[ti - 1] === t[ti - 1].toLowerCase() && t[ti - 1] === t[ti - 1].toUpperCase()) score += 4;
        lastMatch = ti;
        qi += 1;
    }
    if (qi < q.length) return -1;
    score -= Math.min(20, firstMatch);
    score -= Math.min(20, Math.floor((lastMatch - firstMatch + 1 - q.length) * 0.5));
    return Math.max(1, score);
}

function appScore(query, app) {
    if (!app) return -1;
    var best = scoreText(query, app.name);
    if (app.genericName) best = Math.max(best, scoreText(query, app.genericName) - 40);
    if (app.keywords && app.keywords.length) {
        for (var i = 0; i < app.keywords.length; i++) {
            best = Math.max(best, scoreText(query, app.keywords[i]) - 60);
        }
    }
    if (app.comment) best = Math.max(best, scoreText(query, app.comment) - 120);
    if (app.id) best = Math.max(best, scoreText(query, app.id) - 160);
    return best;
}

// entries: [{id, name, genericName, comment, keywords}]
// Returns new array of entries with matchScore, sorted for display.
function searchApps(entries, query, favorites, recents) {
    var list = Array.isArray(entries) ? entries.slice() : [];
    var fav = Array.isArray(favorites) ? favorites : [];
    var rec = Array.isArray(recents) ? recents : [];
    var q = normalize(query);
    var results = [];
    for (var i = 0; i < list.length; i++) {
        var app = list[i];
        if (!app || app.noDisplay) continue;
        var s = q.length === 0 ? 0 : appScore(q, app);
        if (q.length > 0 && s < 0) continue;
        var copy = {};
        for (var k in app) copy[k] = app[k];
        copy.matchScore = s;
        copy._fav = fav.indexOf(app.id);
        copy._rec = rec.indexOf(app.id);
        results.push(copy);
    }
    results.sort(function (a, b) {
        if (q.length > 0 && a.matchScore !== b.matchScore) return b.matchScore - a.matchScore;
        if (q.length === 0) {
            if (a._fav >= 0 || b._fav >= 0) {
                if (a._fav >= 0 && b._fav < 0) return -1;
                if (a._fav < 0 && b._fav >= 0) return 1;
                if (a._fav !== b._fav) return a._fav - b._fav;
            }
            if (a._rec >= 0 || b._rec >= 0) {
                if (a._rec >= 0 && b._rec < 0) return -1;
                if (a._rec < 0 && b._rec >= 0) return 1;
                if (a._rec !== b._rec) return a._rec - b._rec;
            }
        } else {
            // Favorites and recents break equal-score ties only.
            var af = a._fav >= 0 ? 1 : 0;
            var bf = b._fav >= 0 ? 1 : 0;
            if (af !== bf) return bf - af;
        }
        return String(a.name || "").localeCompare(String(b.name || ""));
    });
    return results;
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        scoreText: scoreText,
        appScore: appScore,
        searchApps: searchApps
    };
}
