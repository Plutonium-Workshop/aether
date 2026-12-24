pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../core"

// PipeWire audio state via native Quickshell modules. Audio properties are
// bound with PwObjectTracker; no wpctl/pactl processes are spawned.
Singleton {
    id: root

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource

    readonly property var sinks: {
        var nodes = Pipewire.nodes ? Pipewire.nodes.values : [];
        var out = [];
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n && n.audio && n.isSink && !n.isStream) out.push(n);
        }
        return out;
    }

    readonly property var sources: {
        var nodes = Pipewire.nodes ? Pipewire.nodes.values : [];
        var out = [];
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n && n.audio && !n.isSink && !n.isStream) out.push(n);
        }
        return out;
    }

    readonly property var trackedNodes: {
        var out = [];
        var seen = {};
        function add(n) {
            if (!n || n.id === undefined || seen["n" + n.id]) return;
            seen["n" + n.id] = true;
            out.push(n);
        }
        add(root.defaultSink);
        add(root.defaultSource);
        for (var i = 0; i < root.sinks.length; i++) add(root.sinks[i]);
        for (var j = 0; j < root.sources.length; j++) add(root.sources[j]);
        return out;
    }

    PwObjectTracker {
        objects: root.trackedNodes
    }

    readonly property bool available: Pipewire.ready && (defaultSink !== null || defaultSource !== null || sinks.length > 0)
    readonly property string unavailableReason: !Pipewire.ready
        ? "Audio is unavailable. Check PipeWire and WirePlumber."
        : "No audio devices were found."

    readonly property var sinkAudio: (defaultSink && defaultSink.audio) ? defaultSink.audio : null
    readonly property var sourceAudio: (defaultSource && defaultSource.audio) ? defaultSource.audio : null

    readonly property real volume: sinkAudio ? Math.max(0, Math.min(1, sinkAudio.volume)) : 0
    readonly property bool muted: sinkAudio ? !!sinkAudio.muted : false
    readonly property string outputName: defaultSink ? nodeLabel(defaultSink) : ""

    readonly property bool micMuted: sourceAudio ? !!sourceAudio.muted : false
    readonly property bool hasInput: defaultSource !== null && sourceAudio !== null
    readonly property string inputName: defaultSource ? nodeLabel(defaultSource) : ""

    property bool _primed: false

    function nodeLabel(node) {
        if (!node) return "";
        if (node.description && node.description.length > 0) return node.description;
        if (node.nickname && node.nickname.length > 0) return node.nickname;
        if (node.name && node.name.length > 0) return node.name;
        return "Audio device";
    }

    function setVolume(value) {
        if (!root.sinkAudio) return;
        root.sinkAudio.volume = Math.max(0, Math.min(1, value));
    }

    function stepVolume(delta) {
        if (!root.sinkAudio) return;
        root.setVolume(root.volume + delta);
    }

    function setMuted(value) {
        if (!root.sinkAudio) return;
        root.sinkAudio.muted = !!value;
    }

    function toggleMuted() {
        if (!root.sinkAudio) return;
        root.sinkAudio.muted = !root.sinkAudio.muted;
    }

    function setMicMuted(value) {
        if (!root.sourceAudio) return;
        root.sourceAudio.muted = !!value;
    }

    function toggleMicMuted() {
        if (!root.sourceAudio) return;
        root.sourceAudio.muted = !root.sourceAudio.muted;
    }

    function setDefaultSink(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
        OsdService.showOutput(nodeLabel(node));
    }

    function setDefaultSource(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
        OsdService.showInput(nodeLabel(node));
    }

    Timer {
        interval: 800
        running: true
        repeat: false
        onTriggered: root._primed = true
    }

    Connections {
        target: root.sinkAudio
        enabled: root._primed
        function onVolumeChanged() {
            OsdService.showVolume(root.volume, root.muted);
        }
        function onMutedChanged() {
            OsdService.showVolume(root.volume, root.muted);
        }
    }

    Connections {
        target: root.sourceAudio
        enabled: root._primed
        function onMutedChanged() {
            OsdService.showMic(root.micMuted);
        }
    }
}
