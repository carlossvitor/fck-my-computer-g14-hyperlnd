pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import "platform"

Scope {
    id: picker
    property bool opened: false
    property var output: null
    property var backgrounds: []
    property int index: 0
    property string previewDynamicView: "orbit"
    property string themeId: ""
    property string errorText: ""
    readonly property var selected: backgrounds[index]

    function toggle(): string {
        if (ShellState.locked) return "bloqueado";
        if (opened) {
            if (selected) {
                apply();
                return "aplicando";
            }
            opened = false;
            return "fechado";
        }
        if (change.running) return "aplicando";
        themeId = Theme.appearance.theme;
        previewDynamicView = ShellState.dynamicView;
        const theme = Theme.themes.find(t => t.id === themeId);
        const available = [{ name: "Dynamic", dynamic: true }].concat(theme?.wallpapers || []);
        if (ShellState.view === "wallpaper" && Theme.wallpaper && !available.some(image => image.uri === Theme.wallpaper))
            available.push({ name: "Current wallpaper", uri: Theme.wallpaper });
        backgrounds = available;
        index = ShellState.view === "wallpaper" ? Math.max(0, available.findIndex(entry => entry.uri === Theme.wallpaper)) : 0;
        output = ShellState.focusedScreen;
        errorText = "";
        ShellState.close();
        ShellState.menuItem = null;
        opened = true;
        return "aberto";
    }

    function step(delta: int): void {
        if (!change.running && backgrounds.length)
            index = (index + delta + backgrounds.length) % backgrounds.length;
    }

    function apply(): void {
        if (!opened || !selected || change.running || ShellState.locked) return;
        errorText = "";
        const args = selected.dynamic ? ["background", previewDynamicView] : ["wallpaper", selected.uri];
        change.command = [Quickshell.env("HOME") + "/.local/bin/folio-theme"].concat(args);
        change.running = true;
    }

    onOpenedChanged: if (!opened) filePicker.close()

    Process {
        id: change
        stderr: StdioCollector { id: errors }
        onExited: code => {
            if (code === 0) picker.opened = false;
            else picker.errorText = errors.text.trim() || "Could not apply the wallpaper.";
        }
    }
    Connections {
        target: ShellState
        function onLockedChanged() { if (ShellState.locked) picker.opened = false; }
    }
    Connections {
        target: Theme
        function onAppearanceChanged() {
            if (picker.opened && picker.themeId !== Theme.appearance.theme)
                picker.opened = false;
        }
    }
    FileDialog {
        id: filePicker
        title: "Choose wallpaper"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp)"]
        onAccepted: {
            if (!picker.opened) return;
            const uri = selectedFile.toString();
            const existing = picker.backgrounds.findIndex(entry => entry.uri === uri);
            if (existing >= 0) {
                picker.index = existing;
            } else {
                picker.index = picker.backgrounds.length;
                picker.backgrounds = picker.backgrounds.concat({ name: "Selected image", uri: uri });
            }
            carousel.forceActiveFocus();
        }
        onRejected: carousel.forceActiveFocus()
    }

    Surface {
        id: window
        screen: picker.output
        layer: "overlay"
        keyboard: true
        visible: picker.opened
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        color: Qt.alpha(Theme.bg, 0.94)
        onVisibleChanged: if (visible) carousel.forceActiveFocus()

        component Action: Controls.Button {
            id: button
            padding: 10
            background: Rectangle {
                color: button.down || button.highlighted ? Theme.surface : Theme.bg
                border.color: button.highlighted || button.hovered || button.activeFocus ? Theme.accent : Theme.faint
                radius: 4
            }
            contentItem: Text {
                text: button.text
                color: button.enabled ? Theme.fg : Theme.dim
                font.family: Theme.mono
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        component WallpaperCard: Controls.AbstractButton {
            id: card
            property var entry
            property bool main: false
            visible: !!entry
            enabled: visible && !change.running
            focusPolicy: Qt.TabFocus
            padding: 3
            Accessible.name: entry?.name || ""
            background: Rectangle {
                color: Theme.surface
                border.width: card.main ? 2 : 1
                border.color: card.main || card.hovered || card.activeFocus ? Theme.accent : Theme.faint
                radius: 4
            }
            contentItem: Item {
                opacity: card.main || card.hovered ? 1 : 0.68
                Image {
                    anchors.fill: parent
                    source: card.entry?.uri || ""
                    sourceSize.width: Math.ceil(Math.max(card.width, card.height * 1.6) * Screen.devicePixelRatio)
                    fillMode: card.main ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                    asynchronous: true
                    clip: true
                }
                Loader {
                    anchors.fill: parent
                    active: picker.opened && !!card.entry?.dynamic
                    sourceComponent: ThemePreview {
                        themeColors: Theme.colors
                        previewScreen: picker.output
                        view: picker.previewDynamicView
                        showChrome: false
                        showApps: false
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (!change.running) picker.opened = false
        }
        FocusScope {
            id: carousel
            width: Math.max(0, Math.min(parent.width - 32, 1500))
            height: artwork.height + caption.height + actions.height + 28
                + (modes.visible ? modes.height + 10 : 0)
            anchors.centerIn: parent
            Keys.onLeftPressed: picker.step(-1)
            Keys.onRightPressed: picker.step(1)
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) picker.apply(); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) picker.apply(); }
            Keys.onEscapePressed: if (!change.running) picker.opened = false

            Item {
                id: artwork
                width: parent.width
                height: picker.selected ? Math.min(center.width * 0.59, window.height * 0.65) : 80
                WallpaperCard {
                    width: Math.max(0, (artwork.width - center.width) / 2 - 16)
                    height: artwork.height * 0.70
                    anchors.right: center.left
                    anchors.rightMargin: 16
                    anchors.verticalCenter: center.verticalCenter
                    entry: picker.backgrounds.length > 2 ? picker.backgrounds[(picker.index - 1 + picker.backgrounds.length) % picker.backgrounds.length]
                        : picker.index === 1 ? picker.backgrounds[0] : null
                    onClicked: picker.step(-1)
                }
                WallpaperCard {
                    id: center
                    width: artwork.width * 0.66
                    height: artwork.height
                    anchors.horizontalCenter: parent.horizontalCenter
                    entry: picker.selected
                    main: true
                    onClicked: picker.apply()
                }
                WallpaperCard {
                    width: Math.max(0, (artwork.width - center.width) / 2 - 16)
                    height: artwork.height * 0.70
                    anchors.left: center.right
                    anchors.leftMargin: 16
                    anchors.verticalCenter: center.verticalCenter
                    entry: picker.backgrounds.length > 2 ? picker.backgrounds[(picker.index + 1) % picker.backgrounds.length]
                        : picker.index === 0 ? picker.backgrounds[1] : null
                    onClicked: picker.step(1)
                }
            }
            Text {
                id: caption
                anchors.top: artwork.bottom
                anchors.topMargin: 12
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: picker.errorText || (picker.selected?.dynamic
                    ? "Dynamic"
                    : (picker.selected?.name || ""))
                color: picker.errorText ? Theme.signal : Theme.fg
                font.family: Theme.mono
                font.pixelSize: 14
                elide: Text.ElideRight
            }
            Row {
                id: modes
                visible: !!picker.selected?.dynamic
                anchors.top: caption.bottom
                anchors.topMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Repeater {
                    model: ShellState.dynamicViews
                    Action {
                        required property string modelData
                        text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                        highlighted: picker.previewDynamicView === modelData
                        enabled: !change.running
                        onClicked: {
                            picker.previewDynamicView = modelData;
                            carousel.forceActiveFocus();
                        }
                    }
                }
            }
            Row {
                id: actions
                anchors.top: modes.visible ? modes.bottom : caption.bottom
                anchors.topMargin: 16
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                Action {
                    text: "Close"
                    enabled: !change.running
                    onClicked: picker.opened = false
                }
                Action {
                    text: "Dynamic"
                    highlighted: !!picker.selected?.dynamic
                    enabled: !change.running
                    onClicked: {
                        picker.index = 0;
                        carousel.forceActiveFocus();
                    }
                }
                Action {
                    text: "Choose image…"
                    enabled: !change.running
                    onClicked: filePicker.open()
                }
                Action {
                    text: change.running ? "Applying…" : "Apply"
                    highlighted: true
                    enabled: !!picker.selected && !change.running
                    onClicked: picker.apply()
                }
            }
        }
    }
}
