import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Equalizer: presets, draggable bands, on/off, and the lyrics window.
FloatingWindow {
    id: win
    title: "Coil EQ"
    color: "transparent"
    implicitWidth: 500
    implicitHeight: 470
    onClosed: Music.eqOpen = false

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: MusicPalette.bg
        border.color: MusicPalette.edge

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // header
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Column {
                    Layout.fillWidth: true
                    Txt { text: "Equalizer"; font.pixelSize: 20; font.bold: true; color: Theme.text }
                    Txt {
                        width: parent.width
                        text: Music.title ? "♪ " + Music.title : "Nothing playing"
                        color: Theme.subtext
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
                Pill {
                    text: "♪ Lyrics"
                    active: Music.lyricsOpen
                    onClicked: Music.toggle("lyrics")
                }
                // on / off switch
                Rectangle {
                    width: 52; height: 28; radius: 14
                    color: Eq.enabled ? MusicPalette.accent : Theme.overlay
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    Rectangle {
                        width: 22; height: 22; radius: 11
                        y: 3
                        x: Eq.enabled ? parent.width - width - 3 : 3
                        color: Eq.enabled ? Theme.base : Theme.subtext
                        Behavior on x { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Eq.setEnabled(!Eq.enabled)
                    }
                }
            }

            // bands
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                opacity: Eq.enabled ? 1 : 0.45
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                // 0 dB line
                Rectangle {
                    x: 0; width: parent.width; height: 1
                    y: bands.y + bands.height / 2
                    color: Theme.border
                }
                Row {
                    id: bands
                    anchors.fill: parent
                    anchors.bottomMargin: 22
                    Repeater {
                        model: 10
                        Item {
                            id: band
                            required property int index
                            readonly property real db: Eq.gains[index] ?? 0
                            width: bands.width / 10
                            height: bands.height

                            Rectangle {     // track
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 6; height: parent.height; radius: 3
                                color: Theme.surface
                            }
                            Rectangle {     // fill from 0 dB
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 6; radius: 3
                                height: Math.abs(band.db) / 12 * parent.height / 2
                                y: band.db >= 0 ? parent.height / 2 - height : parent.height / 2
                                color: MusicPalette.accent
                                Behavior on height { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                                Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                            }
                            Rectangle {     // knob
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 18; height: 18; radius: 9
                                y: (1 - (band.db + 12) / 24) * parent.height - height / 2
                                color: Theme.text
                                border.width: 3
                                border.color: MusicPalette.accent
                                Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                            }
                            Txt {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.bottom
                                anchors.topMargin: 6
                                text: Eq.freqs[band.index]
                                font.pixelSize: 11
                                color: Theme.subtext
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.SizeVerCursor
                                function apply(y) { Eq.setBand(band.index, 12 - 24 * y / height); }
                                onPressed: (m) => apply(m.y)
                                onPositionChanged: (m) => { if (pressed) apply(m.y); }
                                onWheel: (w) => Eq.setBand(band.index, band.db + (w.angleDelta.y > 0 ? 1 : -1))
                                onDoubleClicked: Eq.setBand(band.index, 0)
                            }
                        }
                    }
                }
            }

            // presets
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: Eq.presets
                    Pill {
                        required property var modelData
                        text: modelData.name
                        active: Eq.preset === modelData.name
                        onClicked: {
                            Eq.applyPreset(modelData.name);
                            if (!Eq.enabled) Eq.setEnabled(true);
                        }
                    }
                }
                Pill { text: "Custom"; active: Eq.preset === "Custom"; visible: active }
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string text
        property bool active: false
        signal clicked()
        implicitWidth: label.implicitWidth + 26
        implicitHeight: 32
        radius: 16
        color: active ? MusicPalette.accent : hover.hovered ? Theme.overlay : Theme.surface
        border.color: active ? MusicPalette.accent : Theme.border
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Txt {
            id: label
            anchors.centerIn: parent
            text: pill.text
            color: pill.active ? Theme.base : Theme.text
            font.bold: pill.active
        }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: pill.clicked() }
    }
}
