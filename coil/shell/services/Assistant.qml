pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The voice assistant's memory, for the chat window (SUPER+X) and the briefing:
// command history, reminders and routines, all files the coil-voice daemon
// writes in ~/.local/state/coil.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-voice"
    readonly property string dir: Fx.stateDir
    property var history: []
    property var reminders: []
    property var routines: []
    // quick notes ("note: buy headphones"): a Markdown checklist, ~/Notes/Quick notes.md
    readonly property string notesPath: Quickshell.env("HOME") + "/Notes/Quick notes.md"
    property var notes: []              // [{ line, text, done }]
    function setNote(n, done) {
        const lines = notesFile.text().split("\n");
        lines[n.line] = lines[n.line].replace(/^- \[[ x]\] /, done ? "- [x] " : "- [ ] ");
        notesFile.setText(lines.join("\n"));
    }
    function deleteNote(n) {
        const lines = notesFile.text().split("\n");
        lines.splice(n.line, 1);
        notesFile.setText(lines.join("\n"));
    }
    function addNote(t) { if (t.trim()) Quickshell.execDetached([tool, "run", "note: " + t.trim()]); }
    FileView {
        id: notesFile
        path: root.notesPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const out = [];
            text().split("\n").forEach((l, i) => {
                const m = l.match(/^- \[([ x])\] (.*?)(?:\s*<!--.*-->)?$/);
                if (m) out.push({ line: i, text: m[2], done: m[1] === "x" });
            });
            root.notes = out;
        }
        onLoadFailed: root.notes = []
    }
    property var layouts: ({})          // name → { workspace, windows: [{class, …}] }
    readonly property string layoutTool: Quickshell.shellDir + "/../bin/coil-layout"
    function applyLayout(name) { Panels.close(); Quickshell.execDetached([layoutTool, "apply", name]); }
    function saveLayout(name) { if (name.trim()) Quickshell.execDetached([layoutTool, "save", name.trim()]); }
    function deleteLayout(name) { Quickshell.execDetached([layoutTool, "delete", name]); }

    function send(text) {
        if (text.trim()) Quickshell.execDetached([tool, "run", text.trim()]);
    }
    function undo(entry) { Quickshell.execDetached([tool, "undo-entry", String(entry.time)]); }
    function deleteReminder(id) { Quickshell.execDetached([tool, "reminder-delete", id]); }
    function saveRoutines(list) {
        routinesFile.setText(JSON.stringify(list.filter(r => r.name.trim() && r.steps.length), null, 1));
        routines = list;
    }
    function when(t) {
        const d = new Date(t * 1000), now = new Date();
        const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        const day = d.toDateString() === now.toDateString() ? "" : d.toDateString() === tomorrow.toDateString() ? "tomorrow " : Qt.formatDate(d, "ddd d MMM ");
        return day + Qt.formatTime(d, "HH:mm");
    }

    FileView {
        id: historyFile
        path: root.dir + "/voice-history.jsonl"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const out = [];
            for (const line of text().split("\n")) {
                if (!line.trim()) continue;
                try { out.push(JSON.parse(line)); } catch (e) {}
            }
            root.history = out.slice(-150);
        }
    }
    FileView {
        path: root.dir + "/reminders.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.reminders = JSON.parse(text()); } catch (e) { root.reminders = []; } }
        onLoadFailed: root.reminders = []
    }
    FileView {
        id: routinesFile
        path: root.dir + "/routines.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.routines = JSON.parse(text()); } catch (e) {} }
    }

    FileView {
        path: root.dir + "/layouts.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.layouts = JSON.parse(text()); } catch (e) {} }
    }

    IpcHandler {
        target: "assistant"
        function say(text: string): void { root.send(text); }
    }
}
