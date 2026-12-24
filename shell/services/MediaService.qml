pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../core"

// Active MPRIS player with capability-gated controls. Position is refreshed once
// per second only while playing and only when the player supports positions.
Singleton {
    id: root

    readonly property var players: Mpris.players ? Mpris.players.values : []
    property string selectedKey: ""

    function keyFor(player) {
        if (!player) return "";
        return String(player.dbusName || player.identity || "");
    }

    function labelFor(player) {
        if (!player) return "";
        return String(player.identity || player.dbusName || "Media player");
    }

    readonly property var activePlayer: {
        var list = root.players;
        if (!list || list.length === 0) return null;
        if (root.selectedKey.length > 0) {
            for (var i = 0; i < list.length; i++) {
                if (root.keyFor(list[i]) === root.selectedKey) return list[i];
            }
        }
        for (var j = 0; j < list.length; j++) {
            if (list[j] && list[j].isPlaying) return list[j];
        }
        return list[0];
    }

    readonly property string activeKey: keyFor(activePlayer)
    readonly property bool available: activePlayer !== null
    readonly property string unavailableReason: "No media player is running."
    readonly property int playerCount: players ? players.length : 0

    readonly property string title: activePlayer && activePlayer.trackTitle ? String(activePlayer.trackTitle) : ""
    readonly property string artist: activePlayer && activePlayer.trackArtist ? String(activePlayer.trackArtist) : ""
    readonly property string album: activePlayer && activePlayer.trackAlbum ? String(activePlayer.trackAlbum) : ""
    readonly property string artUrl: activePlayer && activePlayer.trackArtUrl ? String(activePlayer.trackArtUrl) : ""
    readonly property string playerName: labelFor(activePlayer)

    readonly property bool playing: activePlayer ? !!activePlayer.isPlaying : false
    readonly property bool hasTrack: activePlayer !== null && (title.length > 0 || artist.length > 0 || album.length > 0)

    readonly property bool canToggle: activePlayer ? !!activePlayer.canTogglePlaying : false
    readonly property bool canNext: activePlayer ? !!activePlayer.canGoNext : false
    readonly property bool canPrevious: activePlayer ? !!activePlayer.canGoPrevious : false
    readonly property bool canSeek: activePlayer ? !!activePlayer.canSeek : false
    readonly property bool canRaise: activePlayer ? !!activePlayer.canRaise : false
    readonly property bool canQuit: activePlayer ? !!activePlayer.canQuit : false

    readonly property bool positionSupported: activePlayer ? !!activePlayer.positionSupported : false
    readonly property bool lengthSupported: activePlayer ? !!activePlayer.lengthSupported : false
    readonly property real position: activePlayer && activePlayer.positionSupported ? Number(activePlayer.position) : 0
    readonly property real length: activePlayer && activePlayer.lengthSupported ? Number(activePlayer.length) : 0
    readonly property real positionRatio: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

    function togglePlaying() {
        if (root.activePlayer && root.activePlayer.canTogglePlaying) root.activePlayer.togglePlaying();
    }

    function next() {
        if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next();
    }

    function previous() {
        if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous();
    }

    function seekToRatio(ratio) {
        var p = root.activePlayer;
        if (!p || !p.canSeek || !root.lengthSupported || root.length <= 0) return;
        var target = Math.max(0, Math.min(1, ratio)) * root.length;
        try {
            p.seek(target - Number(p.position));
            if (p.positionSupported) p.positionChanged();
        } catch (e) {
            // Player refused the seek; real position remains authoritative.
        }
    }

    function cyclePlayer() {
        var list = root.players;
        if (!list || list.length < 2) return;
        var current = root.keyFor(root.activePlayer);
        var index = 0;
        for (var i = 0; i < list.length; i++) {
            if (root.keyFor(list[i]) === current) {
                index = i;
                break;
            }
        }
        var nextPlayer = list[(index + 1) % list.length];
        root.selectedKey = root.keyFor(nextPlayer);
    }

    function raisePlayer() {
        if (root.activePlayer && root.activePlayer.canRaise) root.activePlayer.raise();
    }

    function quitPlayer() {
        if (root.activePlayer && root.activePlayer.canQuit) root.activePlayer.quit();
    }

    // Keep the selected key stable only while the player still exists.
    onPlayersChanged: {
        if (root.selectedKey.length === 0) return;
        var found = false;
        for (var i = 0; i < players.length; i++) {
            if (keyFor(players[i]) === root.selectedKey) {
                found = true;
                break;
            }
        }
        if (!found) root.selectedKey = "";
    }

    Timer {
        id: positionTimer
        interval: 1000
        repeat: true
        running: root.playing && root.positionSupported
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionSupported) root.activePlayer.positionChanged();
        }
    }
}
