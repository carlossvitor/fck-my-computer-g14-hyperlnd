pragma ComponentBehavior: Bound
import QtQuick
import "platform"

Rectangle {
    id: preview
    property var themeColors: ({})
    property var previewScreen: null
    property string view: "orbit"
    property string wallpaper: ""
    property bool showApps: true
    property bool showChrome: true
    function ink(key: string, fallback: string): color { return themeColors[key] || fallback; }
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
        scale: preview.showChrome ? preview.width / width : Math.min(preview.width / 650, preview.height / height)
        x: preview.showChrome ? 0 : (preview.width - width * scale) / 2
        y: preview.showChrome ? 0 : (preview.height - height * scale) / 2
        transformOrigin: Item.TopLeft
        Image {
            anchors.fill: parent
            source: preview.view === "wallpaper" ? preview.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1200
            asynchronous: true
        }
        Loader {
            id: livePreview
            readonly property string workspace: Desktop.showing[preview.previewScreen?.name] ?? ""
            readonly property var modes: ({
                orbit: orbitPreview, dial: dialPreview, numeral: numeralPreview,
                plate: platePreview, words: wordsPreview
            })
            width: Math.max(1, preview.previewScreen?.width || parent.width)
            height: Math.max(1, preview.previewScreen?.height || parent.height)
            anchors.centerIn: parent
            scale: Math.min(parent.width / width, parent.height / height)
            active: preview.visible && !!modes[preview.view]
            sourceComponent: modes[preview.view] ?? null

            Component {
                id: orbitPreview
                Orbit {
                    screen: preview.previewScreen
                    here: livePreview.workspace
                    interactive: false
                    themeColors: preview.themeColors
                }
            }
            Component {
                id: dialPreview
                Dial {
                    screen: preview.previewScreen
                    here: livePreview.workspace
                    interactive: false
                    themeColors: preview.themeColors
                }
            }
            Component {
                id: numeralPreview
                Numeral {
                    screen: preview.previewScreen
                    here: livePreview.workspace
                    interactive: false
                    themeColors: preview.themeColors
                }
            }
            Component {
                id: platePreview
                Plate {
                    screen: preview.previewScreen
                    here: livePreview.workspace
                    interactive: false
                    themeColors: preview.themeColors
                }
            }
            Component {
                id: wordsPreview
                Words {
                    screen: preview.previewScreen
                    here: livePreview.workspace
                    interactive: false
                    themeColors: preview.themeColors
                }
            }
        }
        Rectangle {
            visible: preview.showChrome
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
                Text { text: "~/Projects"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 11 }
                Text { text: "✓ Ready to build."; color: preview.ink("green", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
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
                Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "> Describe your idea…"; color: preview.ink("selection_foreground", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 10 }
                Rectangle { x: parent.width - 18; y: 10; width: 6; height: 14; color: preview.ink("cursor", preview.accent.toString()) }
            }
        }
        SampleWindow {
            visible: preview.showApps
            x: 404; y: 88; width: 360; height: 140
            title: "LazyVim · project.lua"
            Column {
                x: 14; y: 43; spacing: 8
                Text { text: "1   -- A place for your ideas"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 11 }
                Text { text: "2   local theme = 'folio'"; color: preview.ink("green", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
                Text { text: "3   return create(theme)"; color: preview.ink("blue", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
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
                Text { text: "▸ Projects"; color: preview.ink("blue", preview.fg.toString()); font.family: Theme.mono; font.pixelSize: 11 }
                Rectangle {
                    width: 235; height: 25; color: preview.ink("selection", preview.surface.toString())
                    Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "▸ Wallpapers"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 11 }
                }
                Text { text: "  ideas.md"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 11 }
            }
        }
        Rectangle {
            visible: preview.showChrome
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
            Text { id: footerDate; x: 16; anchors.verticalCenter: parent.verticalCenter; text: "MACEIÓ   FRI 25 DEC"; color: preview.dim; font.family: Theme.mono; font.pixelSize: 10 }
            Text { id: footerTime; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: "10:24"; color: preview.fg; font.family: Theme.mono; font.pixelSize: 10 }
        }
    }
}
