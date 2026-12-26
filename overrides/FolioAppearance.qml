pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import "platform"

Scope {
    id: menu
    property bool opened: false
    property var output: null
    property string errorText: ""
    property string processOutput: ""
    property string selectedId: "original"
    property string previewView: "orbit"
    property string previewDynamicView: "orbit"
    property string previewWallpaper: ""
    property string searchText: ""
    property bool showApps: true
    readonly property var selection: Theme.themes.find(t => t.id === selectedId) || ({colors: {}, wallpapers: []})
    readonly property var filtered: Theme.themes.filter(t => t.name.toLowerCase().includes(searchText.toLowerCase()))
    readonly property bool backgroundChanged: previewView !== ShellState.view || (previewView === "wallpaper" && displayedWallpaper !== Theme.wallpaper)
    readonly property bool pending: selectedId !== Theme.appearance.theme || backgroundChanged
    readonly property string displayedWallpaper: !wallpaperPicked && selectedId !== Theme.appearance.theme
        ? (selection.wallpapers?.[0]?.uri || previewWallpaper) : previewWallpaper
    property bool wallpaperPicked: false

    function selectTheme(id: string): void {
        if (id === selectedId) return;
        selectedId = id;
        previewView = ShellState.view;
        previewDynamicView = ShellState.dynamicView;
        previewWallpaper = Theme.wallpaper;
        wallpaperPicked = false;
    }
    function stepTheme(direction: int): void {
        const themes = filtered;
        if (!themes.length) return;
        const current = themes.findIndex(t => t.id === selectedId);
        const next = current < 0 ? (direction > 0 ? 0 : themes.length - 1)
            : Math.max(0, Math.min(themes.length - 1, current + direction));
        selectTheme(themes[next].id);
    }
    function reset(): void {
        selectedId = Theme.appearance.theme || "original";
        previewView = ShellState.view;
        previewDynamicView = ShellState.dynamicView;
        previewWallpaper = Theme.wallpaper;
        wallpaperPicked = false;
        searchText = "";
        errorText = "";
    }
    function toggle(): string {
        if (ShellState.locked) return "bloqueado";
        if (!opened) {
            reset();
            output = ShellState.focusedScreen;
            ShellState.close(); ShellState.menuItem = null;
        }
        opened = !opened;
        return opened ? "aberto" : "fechado";
    }
    function preview(name: string): string {
        if (ShellState.locked) return "bloqueado";
        if (!Theme.themes.some(t => t.id === name)) return "tema inexistente";
        reset(); selectedId = name;
        output = ShellState.focusedScreen;
        ShellState.close(); ShellState.menuItem = null;
        opened = true;
        return "prévia: " + name;
    }
    function applySelection(): void {
        if (change.running) return;
        errorText = ""; processOutput = "";
        let args = ["set", selectedId];
        if (backgroundChanged) {
            if (previewView === "wallpaper") args = args.concat(["--wallpaper", displayedWallpaper]);
            else args = args.concat(["--view", previewView]);
        }
        change.command = [Quickshell.env("HOME") + "/.local/bin/folio-theme"].concat(args);
        change.running = true;
    }
    IpcHandler {
        target: "folioAppearance"
        function toggle(): string { return menu.toggle(); }
        function preview(name: string): string { return menu.preview(name); }
        function ready(): bool { return true; }
        function status(): string {
            return JSON.stringify({theme: Theme.appearance.theme, view: ShellState.view,
                wallpaper: Theme.wallpaper, background: Theme.desktopBg.toString(),
                opened: menu.opened, preview: menu.selectedId, pending: menu.pending});
        }
    }
    Process {
        id: change
        stderr: StdioCollector { onStreamFinished: menu.processOutput = text.trim() }
        onExited: exitCode => {
            if (exitCode !== 0) menu.errorText = menu.processOutput || "Não foi possível aplicar a alteração.";
        }
    }
    Connections {
        target: ShellState
        function onLockedChanged() { if (ShellState.locked) menu.opened = false; }
    }
    FileDialog {
        id: imagePicker
        title: "Escolher wallpaper para a prévia"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Imagens (*.png *.jpg *.jpeg *.webp *.bmp)"]
        onAccepted: { menu.wallpaperPicked = true; menu.previewWallpaper = selectedFile.toString(); menu.previewView = "wallpaper"; }
    }
    Surface {
        id: window
        screen: menu.output
        layer: "overlay"
        keyboard: true
        visible: menu.opened
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        component Action: Controls.Button {
            id: button
            enabled: !change.running
            implicitHeight: 38
            padding: 10
            background: Rectangle {
                color: button.down || button.highlighted ? Theme.surface : Theme.bg
                border.color: button.highlighted || button.activeFocus ? Theme.accent : Theme.faint
                radius: 4
            }
            contentItem: Text {
                text: button.text
                color: button.enabled ? (button.highlighted ? Theme.accent : Theme.fg) : Theme.dim
                font.family: Theme.mono; font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }

        MouseArea { anchors.fill: parent; onClicked: menu.opened = false }
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(1110, window.width - 48)
            height: Math.min(880, window.height - 64)
            color: Theme.bg; border.color: Theme.faint; radius: 8
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 24
                spacing: 18
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 4
                        Text { text: "Aparência"; color: Theme.fg; font.family: Theme.serif; font.pixelSize: 30 }
                        Text { text: "Explore as cores. Aplique quando encontrar seu tema."; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Action { text: "Fechar"; onClicked: menu.opened = false }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 24
                    ColumnLayout {
                        Layout.minimumWidth: 242; Layout.maximumWidth: 242
                        Layout.preferredWidth: 242; Layout.fillHeight: true
                        spacing: 12
                        Controls.TextField {
                            id: search
                            Layout.fillWidth: true
                            implicitHeight: 40
                            placeholderText: "Buscar tema…"
                            text: menu.searchText
                            onTextEdited: menu.searchText = text
                            Keys.onUpPressed: menu.stepTheme(-1)
                            Keys.onDownPressed: menu.stepTheme(1)
                            color: Theme.fg; placeholderTextColor: Theme.dim
                            font.family: Theme.mono; font.pixelSize: 12
                            background: Rectangle { color: Theme.surface; border.color: search.activeFocus ? Theme.accent : Theme.faint; radius: 4 }
                        }
                        Text { text: menu.filtered.length + " temas"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11 }
                        ListView {
                            id: themeList
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 6
                            model: menu.filtered
                            keyNavigationEnabled: false
                            currentIndex: menu.filtered.findIndex(t => t.id === menu.selectedId)
                            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                            boundsBehavior: Flickable.StopAtBounds
                            Controls.ScrollBar.vertical: Controls.ScrollBar {}
                            delegate: Controls.AbstractButton {
                                id: themeButton
                                required property var modelData
                                width: themeList.width - 10; height: 66
                                padding: 12
                                onClicked: menu.selectTheme(modelData.id)
                                background: Rectangle {
                                    color: menu.selectedId === themeButton.modelData.id ? Theme.surface : Theme.bg
                                    border.color: menu.selectedId === themeButton.modelData.id ? Theme.accent : Theme.faint
                                    radius: 4
                                }
                                contentItem: Column {
                                    spacing: 8
                                    Text {
                                        width: themeButton.width - 24
                                        text: themeButton.modelData.name + (Theme.appearance.theme === themeButton.modelData.id ? " ✓" : "")
                                        color: Theme.fg; font.family: Theme.mono; font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                    Row {
                                        spacing: 3
                                        Repeater {
                                            model: ["bg", "fg", "red", "green", "yellow", "blue", "magenta", "cyan"]
                                            Rectangle { required property string modelData; width: 21; height: 9; radius: 1; color: themeButton.modelData.colors[modelData] || themeButton.modelData.accent }
                                        }
                                    }
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true; visible: menu.filtered.length === 0
                            text: "Nenhum tema encontrado."; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11
                        }
                    }
                    Flickable {
                        id: details
                        Layout.fillWidth: true; Layout.fillHeight: true
                        Layout.minimumWidth: 260
                        contentHeight: detailColumn.implicitHeight
                        clip: true; boundsBehavior: Flickable.StopAtBounds
                        Controls.ScrollBar.vertical: Controls.ScrollBar {}
                        ColumnLayout {
                            id: detailColumn
                            width: details.width - 12; spacing: 12
                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; text: menu.selection.name || ""; color: Theme.fg; font.family: Theme.serif; font.pixelSize: 27 }
                                Text { text: menu.selection.mode === "light" ? "CLARO" : "ESCURO"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 10 }
                            }
                            ThemePreview {
                                Layout.fillWidth: true
                                Layout.preferredHeight: width * 0.55
                                palette: menu.selection.colors || ({})
                                view: menu.previewView
                                wallpaper: menu.displayedWallpaper
                                showApps: menu.showApps
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; text: "Prévia simulada · Folio, Kitty e LazyVim"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 10 }
                                Action { text: menu.showApps ? "Ver desktop" : "Ver aplicativos"; onClicked: menu.showApps = !menu.showApps }
                            }
                            Text { text: "Plano de fundo"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12 }
                            GridLayout {
                                Layout.fillWidth: true; columns: 2; columnSpacing: 8
                                Action {
                                    Layout.fillWidth: true
                                    text: "Dynamic"
                                    highlighted: menu.previewView !== "wallpaper"
                                    onClicked: menu.previewView = menu.previewDynamicView
                                }
                                Action {
                                    Layout.fillWidth: true
                                    text: "Wallpaper"
                                    highlighted: menu.previewView === "wallpaper"
                                    onClicked: menu.previewView = "wallpaper"
                                }
                            }
                            GridLayout {
                                Layout.fillWidth: true; columns: 5; columnSpacing: 6
                                visible: menu.previewView !== "wallpaper"
                                Repeater {
                                    model: ShellState.dynamicViews
                                    Action {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                        highlighted: menu.previewView === modelData
                                        onClicked: {
                                            menu.previewDynamicView = modelData;
                                            menu.previewView = modelData;
                                        }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                visible: menu.previewView === "wallpaper"
                                Text { Layout.fillWidth: true; text: "Wallpapers do tema"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12 }
                                Action { text: "Escolher imagem…"; onClicked: imagePicker.open() }
                            }
                            GridLayout {
                                Layout.fillWidth: true; columns: 4
                                visible: menu.previewView === "wallpaper"
                                columnSpacing: 8; rowSpacing: 8
                                Repeater {
                                    model: menu.previewView === "wallpaper" ? (menu.selection.wallpapers || []) : []
                                    Controls.AbstractButton {
                                        id: wallpaperButton
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: width * 0.65 + 24
                                        onClicked: { menu.wallpaperPicked = true; menu.previewWallpaper = modelData.uri; menu.previewView = "wallpaper"; }
                                        background: Rectangle {
                                            color: Theme.surface
                                            border.width: 2
                                            border.color: menu.previewView === "wallpaper" && menu.displayedWallpaper === wallpaperButton.modelData.uri ? Theme.accent : Theme.faint
                                            radius: 3
                                        }
                                        contentItem: Item {
                                            Image {
                                                x: 3; y: 3; width: parent.width - 6; height: parent.height - 28
                                                source: wallpaperButton.modelData.uri; sourceSize.width: 300
                                                fillMode: Image.PreserveAspectCrop; asynchronous: true; clip: true
                                            }
                                            Text {
                                                x: 6; y: parent.height - 21; width: parent.width - 12
                                                text: wallpaperButton.modelData.name
                                                color: Theme.fg; font.family: Theme.mono; font.pixelSize: 9; elide: Text.ElideMiddle
                                            }
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: menu.previewView === "wallpaper" && !(menu.selection.wallpapers || []).length
                                text: "Este tema não inclui imagens."; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11
                            }
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true; visible: menu.errorText.length > 0
                    text: menu.errorText; color: Theme.signal; wrapMode: Text.Wrap
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: menu.pending ? "Prévia — suas alterações ainda não foram aplicadas." : "Tema ativo. Selecione outro para comparar."
                        color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11; wrapMode: Text.Wrap
                    }
                    Action { text: "Restaurar prévia"; enabled: menu.pending && !change.running; onClicked: menu.reset() }
                    Action {
                        text: change.running ? "Aplicando…" : (menu.backgroundChanged ? "Aplicar tema e fundo" : "Aplicar tema")
                        highlighted: true
                        enabled: menu.pending && !change.running && (menu.previewView !== "wallpaper" || menu.displayedWallpaper.length > 0)
                        onClicked: menu.applySelection()
                    }
                }
            }
            focus: menu.opened
            onVisibleChanged: if (visible) search.forceActiveFocus()
            Keys.onEscapePressed: menu.opened = false
            Keys.onUpPressed: menu.stepTheme(-1)
            Keys.onDownPressed: menu.stepTheme(1)
            Keys.onReturnPressed: if (menu.pending && (menu.previewView !== "wallpaper" || menu.displayedWallpaper.length)) menu.applySelection()
        }
    }
}
