pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool ready: sink !== null && sink.ready && sink.audio !== null
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property bool micMuted: (source && source.ready && source.audio) ? source.audio.muted : false

    signal changed()

    function setVolume(v) {
        if (!ready) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1.0, v));
    }
    function step(d) { setVolume(volume + d); }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted; }
    function toggleMic() { if (source && source.audio) source.audio.muted = !source.audio.muted; }

    function glyph() {
        if (muted || volume === 0) return "🔇";
        if (volume < 0.34) return "🔈";
        if (volume < 0.67) return "🔉";
        return "🔊";
    }

    onVolumeChanged: changed()
    onMutedChanged: changed()

    PwObjectTracker { objects: [root.sink, root.source] }

    IpcHandler {
        target: "audio"
        function up(): void { root.step(0.05); }
        function down(): void { root.step(-0.05); }
        function mute(): void { root.toggleMute(); }
        function mic(): void { root.toggleMic(); }
    }
}
