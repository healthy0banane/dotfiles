import QtQuick
import qs.services

// Plain text unless a module asks for more: titles, names and lyrics come from the web,
// and Qt's default (AutoText) would load an <img> hidden in one.
Text {
    textFormat: Text.PlainText
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    renderType: Text.NativeRendering
}
