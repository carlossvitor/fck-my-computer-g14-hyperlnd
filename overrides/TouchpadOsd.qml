pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "platform"

Surface {
    id: osd
    property string message: ""
    readonly property real u: Theme.unit(screen)

    screen: ShellState.focusedScreen ?? Quickshell.screens[0] ?? null
    anchors.bottom: true
    implicitWidth: content.implicitWidth + Math.round(34 * u)
    implicitHeight: card.height + Math.round(67 * u)
    exclusionMode: ExclusionMode.Ignore
    layer: "overlay"
    visible: screen !== null && hideTimer.running
    color: "transparent"
    mask: Region {}

    IpcHandler {
        target: "touchpadOsd"
        function flash(state: string): bool {
            if (!osd.screen)
                throw new Error("No display available for the touchpad indicator.");
            osd.message = state === "on" ? "Touchpad enabled" : "Touchpad disabled";
            hideTimer.restart();
            console.info("Folio touchpad OSD:", state);
            return true;
        }
    }

    Timer {
        id: hideTimer
        interval: 1200
    }

    TextMetrics {
        id: longestLabel
        font: label.font
        text: "Touchpad disabled"
    }

    Rectangle {
        id: card
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: Math.round(62 * osd.u)
        color: Qt.alpha(Theme.bg, 0.97)
        border.color: Theme.accent
        border.width: Math.max(1, Math.round(2 * osd.u))
        radius: Math.round(4 * osd.u)

        Row {
            id: content
            anchors.centerIn: parent
            spacing: Math.round(11 * osd.u)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰟸"
                color: Theme.fg
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(26 * osd.u)
            }
            Text {
                id: label
                width: Math.ceil(longestLabel.advanceWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: osd.message
                textFormat: Text.PlainText
                color: Theme.fg
                font.family: "JetBrainsMono Nerd Font"
                font.bold: true
                font.pixelSize: Math.round(16 * osd.u)
            }
        }
    }
}
