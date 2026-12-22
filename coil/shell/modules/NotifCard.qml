import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import qs.services
import qs.components

Rectangle {
    id: root
    property var notif
    signal closed()

    readonly property bool critical: notif && notif.urgency === NotificationUrgency.Critical
    implicitHeight: col.implicitHeight + 20
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: critical ? Theme.danger : Theme.border

    // left accent stripe
    Rectangle {
        width: 3; radius: 2
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 8 }
        color: root.critical ? Theme.danger : Theme.accent
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 10
        anchors.leftMargin: 18
        spacing: 10

        Image {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 36; Layout.preferredHeight: 36
            visible: status === Image.Ready
            sourceSize: Qt.size(36, 36)
            source: root.notif ? (root.notif.image || (root.notif.appIcon ? Quickshell.iconPath(root.notif.appIcon, true) : "")) : ""
            fillMode: Image.PreserveAspectFit
        }

        ColumnLayout {
            id: col
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Txt { text: root.notif ? root.notif.appName : ""; color: Theme.muted; font.pixelSize: 10; Layout.fillWidth: true }
                Txt {
                    text: "✕"; color: Theme.muted
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { root.notif.dismiss(); root.closed(); } }
                }
            }
            Txt { Layout.fillWidth: true; text: root.notif ? root.notif.summary : ""; font.bold: true }
            Txt {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.notif ? Safe.notif(root.notif.body) : ""
                color: Theme.subtext
                wrapMode: Text.Wrap
                maximumLineCount: 4
                textFormat: Text.StyledText
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                visible: root.notif && root.notif.actions.length > 0
                Repeater {
                    model: root.notif ? root.notif.actions : []
                    delegate: Rectangle {
                        required property var modelData
                        width: at.implicitWidth + 20; height: 26; radius: 13
                        color: Theme.overlay
                        Txt { id: at; anchors.centerIn: parent; text: parent.modelData.text; color: Theme.accent }
                        MouseArea { anchors.fill: parent; onClicked: { parent.modelData.invoke(); root.closed(); } }
                    }
                }
            }
        }
    }
}
