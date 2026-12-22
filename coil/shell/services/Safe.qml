pragma Singleton
import QtQuick
import Quickshell

// Text and links that come from outside (web APIs, notifications, Claude).
// Qt's rich text loads <img> and ![](…) pictures by itself, so a song title or a
// notification could make the shell contact any server: only plain formatting gets through.
Singleton {
    id: root

    // notification bodies: keep <b> <i> <u> <br> <a>, show every other "<" as text
    function notif(t) {
        return String(t || "").replace(/<(?!\/?(?:b|i|u|br|a)(?:\s[^<>]*)?\/?>)/gi, "&lt;");
    }
    // Markdown without pictures or HTML (a zero-width space breaks them up, code still reads right)
    function markdown(t) {
        return String(t || "").replace(/!(?=\[)/g, "!\u200b").replace(/<(?=[a-z\/!?])/gi, "<\u200b");
    }
    // only websites: never file://, app links or an option for xdg-open
    function openUrl(u) {
        if (/^https?:\/\/[^\s]+$/i.test(String(u || ""))) Quickshell.execDetached(["xdg-open", String(u)]);
        else console.warn("coil: not opening", u);
    }
}
