import QtQuick
import Quickshell
import qs.Ui

BarWidget {
    id: root
    moduleName: "carlos.folio-views"
    implicitWidth: label.implicitWidth + 16
    implicitHeight: root.barSize

    Text {
        id: label
        anchors.centerIn: parent
        text: "VIEWS"
        color: root.bar ? root.bar.foreground : "#e6e1d5"
        font.family: root.bar ? root.bar.fontFamily : "monospace"
        font.pixelSize: 11
        font.capitalization: Font.AllUppercase
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            const method = event.button === Qt.RightButton ? "previous" : "next";
            Quickshell.execDetached(["omarchy-shell", "carlos.folio-views", method]);
        }
    }
}
