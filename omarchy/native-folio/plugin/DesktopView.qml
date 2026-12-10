pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

// A click-through desktop layer. Only the view names at the bottom take input.
PanelWindow {
    id: desktop
    required property var targetScreen
    property string mode: "words"
    signal selected(string name)
    readonly property var views: ["words", "orbit", "dial", "numeral", "plate"]
    readonly property real unit: Math.min(1, height / 900)

    screen: targetScreen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "carlos-folio-views"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region { item: selector }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
        onDateChanged: art.requestPaint()
    }
    Timer {
        interval: 80
        repeat: true
        running: desktop.mode === "orbit" && desktop.visible
        onTriggered: art.requestPaint()
    }
    onModeChanged: art.requestPaint()

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -32 * desktop.unit
        width: Math.min(desktop.width * 0.74, 1100 * desktop.unit)
        spacing: 28 * desktop.unit

        Text {
            width: parent.width
            visible: desktop.mode === "words"
            horizontalAlignment: Text.AlignHCenter
            color: "#e6e1d5"
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.family: "Newsreader"
            font.pixelSize: Math.round(46 * desktop.unit)
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
        }
        Text {
            width: parent.width
            visible: desktop.mode === "words"
            horizontalAlignment: Text.AlignHCenter
            color: "#8b877d"
            textFormat: Text.PlainText
            font.family: "monospace"
            font.pixelSize: Math.round(16 * desktop.unit)
            text: Qt.formatDateTime(clock.date, "HH:mm")
        }
        Text {
            width: parent.width
            visible: desktop.mode === "numeral"
            horizontalAlignment: Text.AlignHCenter
            color: "#e6e1d5"
            textFormat: Text.PlainText
            font.family: "Newsreader"
            font.pixelSize: Math.round(160 * desktop.unit)
            text: Qt.formatDateTime(clock.date, "HH:mm")
        }
        Canvas {
            id: art
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(desktop.width * 0.66, 640 * desktop.unit)
            height: width
            visible: desktop.mode === "orbit" || desktop.mode === "dial" || desktop.mode === "plate"
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const cx = width / 2, cy = height / 2;
                const radius = Math.min(width, height) * 0.38;
                const ink = "#e6e1d5", dim = "#8b877d", faint = "#343330";
                const hour = clock.date.getHours() % 12;
                const minute = clock.date.getMinutes();
                const second = clock.date.getSeconds();

                function circle(x, y, r, color) {
                    ctx.beginPath();
                    ctx.arc(x, y, r, 0, 2 * Math.PI);
                    ctx.fillStyle = color;
                    ctx.fill();
                }
                function ring(r, color, lineWidth) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, 2 * Math.PI);
                    ctx.lineWidth = lineWidth;
                    ctx.strokeStyle = color;
                    ctx.stroke();
                }
                function hand(angle, length, lineWidth, color) {
                    ctx.beginPath();
                    ctx.moveTo(cx, cy);
                    ctx.lineTo(cx + Math.sin(angle) * length, cy - Math.cos(angle) * length);
                    ctx.lineWidth = lineWidth;
                    ctx.strokeStyle = color;
                    ctx.stroke();
                }

                if (desktop.mode === "orbit") {
                    const seconds = Date.now() / 1000;
                    ring(radius * 0.42, faint, 1);
                    ring(radius * 0.69, faint, 1);
                    ring(radius, dim, 1);
                    circle(cx, cy, 11 * desktop.unit, ink);
                    const periods = [31, 67, 113];
                    const rings = [0.42, 0.69, 1];
                    for (let i = 0; i < rings.length; i++) {
                        const angle = seconds * 2 * Math.PI / periods[i] - Math.PI / 2;
                        circle(cx + Math.cos(angle) * radius * rings[i],
                               cy + Math.sin(angle) * radius * rings[i],
                               (i + 3) * desktop.unit, ink);
                    }
                } else if (desktop.mode === "dial") {
                    ring(radius, dim, 1);
                    for (let i = 0; i < 60; i++) {
                        const angle = i * Math.PI / 30;
                        const inner = radius * (i % 5 === 0 ? 0.88 : 0.95);
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.sin(angle) * inner, cy - Math.cos(angle) * inner);
                        ctx.lineTo(cx + Math.sin(angle) * radius, cy - Math.cos(angle) * radius);
                        ctx.lineWidth = i % 5 === 0 ? 2 : 1;
                        ctx.strokeStyle = i % 5 === 0 ? ink : faint;
                        ctx.stroke();
                    }
                    hand((hour + minute / 60) * Math.PI / 6, radius * 0.48, 6, ink);
                    hand((minute + second / 60) * Math.PI / 30, radius * 0.73, 3, ink);
                    hand(second * Math.PI / 30, radius * 0.8, 1, "#ff4a2b");
                    circle(cx, cy, 5, ink);
                } else if (desktop.mode === "plate") {
                    ring(radius, faint, 2);
                    ring(radius * 0.73, faint, 1);
                    ring(radius * 0.45, faint, 1);
                    const progress = (minute * 60 + second) / 3600;
                    ctx.beginPath();
                    ctx.arc(cx, cy, radius, -Math.PI / 2, -Math.PI / 2 + progress * 2 * Math.PI);
                    ctx.lineWidth = 4;
                    ctx.strokeStyle = ink;
                    ctx.stroke();
                    circle(cx, cy, 7, ink);
                }
            }
        }
        Text {
            width: parent.width
            visible: desktop.mode === "orbit" || desktop.mode === "dial" || desktop.mode === "plate"
            horizontalAlignment: Text.AlignHCenter
            color: "#e6e1d5"
            textFormat: Text.PlainText
            font.family: "monospace"
            font.pixelSize: Math.round(18 * desktop.unit)
            text: Qt.formatDateTime(clock.date, "HH:mm:ss")
        }
    }

    Row {
        id: selector
        anchors.horizontalCenter: parent.horizontalCenter
        y: desktop.height - 104 * desktop.unit
        spacing: 26 * desktop.unit
        Repeater {
            model: desktop.views
            Text {
                required property string modelData
                text: modelData.toUpperCase()
                color: modelData === desktop.mode ? "#e6e1d5" : "#8b877d"
                textFormat: Text.PlainText
                font.family: "monospace"
                font.pixelSize: Math.round(12 * desktop.unit)
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -7
                    cursorShape: Qt.PointingHandCursor
                    onClicked: desktop.selected(parent.modelData)
                }
            }
        }
    }
}
