pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: preview
    property var palette: ({})
    property string view: "orbit"
    property string wallpaper: ""
    property bool showApps: true
    function ink(key: string, fallback: string): color { return palette[key] || fallback; }
    readonly property color bg: ink("bg", "#0d0d0e")
    readonly property color fg: ink("fg", "#e6e1d5")
    readonly property color accent: ink("accent", fg.toString())
    readonly property color dim: ink("dim", fg.toString())
    readonly property color surface: ink("surface", bg.toString())
    readonly property color edge: ink("surface_alt", dim.toString())
    implicitHeight: width * 0.55
    clip: true
    color: ink("desktop_bg", bg.toString())
    border.color: edge

    Item {
        width: 800; height: 440
        scale: preview.width / 800
        transformOrigin: Item.TopLeft
        Image {
            anchors.fill: parent
            source: preview.view === "wallpaper" ? preview.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1200
            asynchronous: true
        }
        Canvas {
            id: drawing
            anchors.fill: parent
            visible: preview.view !== "wallpaper"
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const color = preview.ink("art_ink", preview.accent.toString()).toString();
                ctx.strokeStyle = color; ctx.fillStyle = color; ctx.lineWidth = 1;
                if (preview.view === "orbit") {
                    for (let i = 0; i < 75; i++) ctx.fillRect((i * 137 + 29) % 800, (i * 73 + 51) % 400 + 20, 1, 1);
                    for (let i = 0; i < 4; i++) {
                        ctx.beginPath(); ctx.ellipse(400 - 65 - i * 54, 220 - 26 - i * 21, 130 + i * 108, 52 + i * 42); ctx.stroke();
                        ctx.beginPath(); ctx.arc(400 + Math.cos(i * 2.4) * (65 + i * 54), 220 + Math.sin(i * 2.4) * (26 + i * 21), 6 + i * 3, 0, Math.PI * 2); ctx.fill();
                    }
                } else if (preview.view === "dial") {
                    for (let i = 0; i < 60; i++) {
                        const angle = i * Math.PI / 30;
                        const r = i % 5 === 0 ? 128 : 135;
                        ctx.beginPath(); ctx.moveTo(400 + Math.sin(angle) * r, 220 - Math.cos(angle) * r);
                        ctx.lineTo(400 + Math.sin(angle) * 142, 220 - Math.cos(angle) * 142); ctx.stroke();
                    }
                    ctx.lineWidth = 3;
                    ctx.beginPath(); ctx.moveTo(400, 220); ctx.lineTo(340, 180); ctx.moveTo(400, 220); ctx.lineTo(450, 140); ctx.stroke();
                } else if (preview.view === "plate") {
                    for (let i = 0; i < 15; i++) {
                        ctx.beginPath(); ctx.ellipse(260 + i * 6, 80 + i * 6, 280 - i * 12, 280 - i * 12); ctx.stroke();
                    }
                }
            }
            Connections {
                target: preview
                function onPaletteChanged() { drawing.requestPaint(); }
                function onViewChanged() { drawing.requestPaint(); }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: preview.view === "numeral" || preview.view === "words"
            text: preview.view === "numeral" ? "10:24" : "A moment to make something."
            font.family: Theme.serif
            font.pixelSize: preview.view === "numeral" ? 150 : 35
            color: preview.ink("art_ink", preview.accent.toString())
        }
        Rectangle {
            width: parent.width; height: 30
            color: preview.bg
            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "1 FOLIO   2 CODE"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 11 }
            Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: "WI-FI   BAT 82%"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 11 }
        }

        component SampleWindow: Rectangle {
            id: sample
            property string title: ""
            color: preview.bg
            border.color: preview.ink("border_active", preview.accent.toString())
            Rectangle { x: 1; y: 1; width: parent.width - 2; height: 26; color: preview.surface }
            Text { x: 12; y: 7; text: sample.title; color: preview.dim; font.family: Theme.mono; font.pixelSize: 10 }
        }
        SampleWindow {
            visible: preview.showApps
            x: 36; y: 88; width: 350; height: 246
            title: "Kitty · Codex"
            Column {
                x: 16; y: 43; spacing: 14
                Text { text: ">_ OpenAI Codex"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 16; font.bold: true }
                Text { text: "~/projetos"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 11 }
                Text { text: "✓ Tudo pronto para criar."; color: preview.ink("green", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
                Row {
                    spacing: 5
                    Repeater {
                        model: ["red", "green", "yellow", "blue", "magenta", "cyan"]
                        Rectangle { required property string modelData; width: 22; height: 12; color: preview.ink(modelData, preview.fg.toString()) }
                    }
                }
            }
            Rectangle {
                x: 12; y: 190; width: parent.width - 24; height: 34
                color: preview.ink("selection_background", preview.ink("selection", preview.surface.toString()).toString())
                Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "> Descreva sua ideia…"; color: preview.ink("selection_foreground", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 10 }
                Rectangle { x: parent.width - 18; y: 10; width: 6; height: 14; color: preview.ink("cursor", preview.accent.toString()) }
            }
        }
        SampleWindow {
            visible: preview.showApps
            x: 404; y: 88; width: 360; height: 140
            title: "LazyVim · projeto.lua"
            Column {
                x: 14; y: 43; spacing: 8
                Text { text: "1   -- Um lugar para suas ideias"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 11 }
                Text { text: "2   local tema = 'folio'"; color: preview.ink("green", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
                Text { text: "3   return criar(tema)"; color: preview.ink("blue", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
            }
        }
        SampleWindow {
            visible: preview.showApps
            x: 404; y: 244; width: 360; height: 135
            title: "Folio Files · Home"
            Rectangle { x: 1; y: 27; width: 86; height: parent.height - 28; color: preview.surface }
            Column {
                x: 12; y: 44; spacing: 13
                Repeater { model: ["Home", "Desktop", "Pictures"]; Text { required property string modelData; text: modelData; color: preview.dim; font.family: Theme.mono; font.pixelSize: 10 } }
            }
            Column {
                x: 104; y: 43; spacing: 7
                Text { text: "▸ Projetos"; color: preview.ink("blue", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
                Rectangle {
                    width: 235; height: 25; color: preview.ink("selection", preview.surface.toString())
                    Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "▸ Wallpapers"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 11 }
                }
                Text { text: "  ideias.md"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 11 }
            }
        }
        Rectangle {
            y: 410; width: parent.width; height: 30; color: preview.view === "wallpaper" ? "transparent" : preview.bg
            Repeater {
                model: preview.view === "wallpaper" ? [footerDate, footerTime] : []
                Rectangle {
                    required property var modelData
                    x: modelData.x - 6
                    y: modelData.y - 4
                    width: modelData.width + 12
                    height: modelData.height + 8
                    radius: 3
                    color: Qt.alpha(preview.bg, 0.88)
                }
            }
            Text { id: footerDate; x: 16; anchors.verticalCenter: parent.verticalCenter; text: "LOCAL   FRI 25 DEC"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 10 }
            Text { id: footerTime; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: "10:24"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 10 }
        }
    }
}
