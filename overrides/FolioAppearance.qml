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
    property bool showApps: false
    readonly property var selection: Theme.themes.find(t => t.id === selectedId) || ({colors: {}, wallpapers: []})
    readonly property var filtered: Theme.themes.filter(t => t.name.toLowerCase().includes(searchText.toLowerCase()))
    readonly property bool backgroundChanged: previewView !== ShellState.view || (previewView === "wallpaper" && previewWallpaper !== Theme.wallpaper)
    readonly property bool pending: selectedId !== Theme.appearance.theme || backgroundChanged
    readonly property bool canApply: pending && !change.running && (previewView !== "wallpaper" || previewWallpaper.length > 0)

    function selectTheme(id: string): void {
        if (id === selectedId) return;
        selectedId = id;
        previewDynamicView = ShellState.dynamicView;
        if (id === Theme.appearance.theme) {
            previewView = ShellState.view;
            previewWallpaper = Theme.wallpaper || selection.wallpapers?.[0]?.uri || "";
        } else {
            previewWallpaper = selection.wallpapers?.[0]?.uri || "";
            previewView = id !== "original" && previewWallpaper ? "wallpaper" : previewDynamicView;
        }
    }
    function stepTheme(direction: int): void {
        search.forceActiveFocus();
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
        previewWallpaper = Theme.wallpaper || selection.wallpapers?.[0]?.uri || "";
        searchText = "";
        errorText = "";
    }
    function toggle(): string {
        if (ShellState.locked) return "bloqueado";
        if (!opened) {
            wallpapers.opened = false;
            reset();
            output = ShellState.focusedScreen;
            ShellState.close(); ShellState.menuItem = null;
        }
        opened = !opened;
        return opened ? "aberto" : "fechado";
    }
    function preview(name: string): string {
        if (ShellState.locked) return "bloqueado";
        if (!Theme.themes.some(t => t.id === name)) return "Theme not found";
        wallpapers.opened = false;
        reset(); selectTheme(name);
        output = ShellState.focusedScreen;
        ShellState.close(); ShellState.menuItem = null;
        opened = true;
        return "Preview: " + name;
    }
    function applySelection(): void {
        if (!canApply) return;
        errorText = ""; processOutput = "";
        const background = previewView === "wallpaper" ? ["--wallpaper", previewWallpaper] : ["--view", previewView];
        const args = ["set", selectedId].concat(background);
        change.command = [Quickshell.env("HOME") + "/.local/bin/folio-theme"].concat(args);
        change.running = true;
    }
    IpcHandler {
        target: "folioAppearance"
        function toggle(): string { return menu.toggle(); }
        function wallpaper(): string { return wallpapers.toggle(); }
        function preview(name: string): string { return menu.preview(name); }
        function ready(): bool { return true; }
        function status(): string {
            return JSON.stringify({theme: Theme.appearance.theme, view: ShellState.view,
                wallpaper: Theme.wallpaper, background: Theme.desktopBg.toString(),
                opened: menu.opened, preview: menu.selectedId, pending: menu.pending});
        }
    }
    FolioWallpaper {
        id: wallpapers
        onOpenedChanged: if (opened) menu.opened = false
    }
    Process {
        id: change
        stderr: StdioCollector { onStreamFinished: menu.processOutput = text.trim() }
        onExited: exitCode => {
            if (exitCode !== 0) menu.errorText = menu.processOutput || "Could not apply the change.";
        }
    }
    Connections {
        target: ShellState
        function onLockedChanged() { if (ShellState.locked) menu.opened = false; }
    }
    FileDialog {
        id: imagePicker
        title: "Choose a wallpaper to preview"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp)"]
        onAccepted: { menu.previewWallpaper = selectedFile.toString(); menu.previewView = "wallpaper"; }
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
        onVisibleChanged: if (visible) search.forceActiveFocus()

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

        Component {
            id: appearancePreview
            Item {
                id: previewContent
                readonly property bool imageOnly: menu.previewView === "wallpaper" && !menu.showApps
                Image {
                    anchors.fill: parent
                    visible: previewContent.imageOnly
                    source: visible ? menu.previewWallpaper : ""
                    sourceSize.width: 1920
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                ThemePreview {
                    anchors.fill: parent
                    visible: !previewContent.imageOnly
                    themeColors: menu.selection.colors || ({})
                    previewScreen: menu.output
                    view: menu.previewView
                    wallpaper: visible ? menu.previewWallpaper : ""
                    showApps: menu.showApps
                }
            }
        }

        MouseArea { anchors.fill: parent; onClicked: menu.opened = false }
        Loader {
            id: sidePreview
            readonly property int availableWidth: window.width - card.width - 36
            active: menu.opened && availableWidth >= 320
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(availableWidth, (window.height - 24) / 0.55)
            height: width * 0.55
            sourceComponent: appearancePreview
        }
        FocusScope {
            id: card
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 12 }
            width: Math.min(420, parent.width - 24)
            Rectangle { anchors.fill: parent; color: Theme.bg; border.color: Theme.faint; radius: 8 }
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: "Appearance"; color: Theme.fg; font.family: Theme.serif; font.pixelSize: 30 }
                    Action { text: "Close"; onClicked: menu.opened = false }
                }
                Controls.TextField {
                    id: search
                    Layout.fillWidth: true
                    implicitHeight: 40
                    placeholderText: "Search themes…"
                    text: menu.searchText
                    onTextEdited: menu.searchText = text
                    onAccepted: menu.applySelection()
                    Keys.onUpPressed: menu.stepTheme(-1)
                    Keys.onDownPressed: menu.stepTheme(1)
                    color: Theme.fg; placeholderTextColor: Theme.dim
                    font.family: Theme.mono; font.pixelSize: 12
                    background: Rectangle { color: Theme.surface; border.color: search.activeFocus ? Theme.accent : Theme.faint; radius: 4 }
                }
                ListView {
                    id: themeList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(card.height * 0.32, menu.filtered.length * 42)
                    visible: menu.filtered.length > 0
                    clip: true; spacing: 4
                    model: menu.filtered
                    keyNavigationEnabled: false
                    currentIndex: menu.filtered.findIndex(t => t.id === menu.selectedId)
                    onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar {}
                    delegate: Controls.AbstractButton {
                        id: themeButton
                        required property var modelData
                        width: themeList.width - 10; height: 38
                        padding: 8
                        focusPolicy: Qt.TabFocus
                        onClicked: menu.selectTheme(modelData.id)
                        background: Rectangle {
                            color: menu.selectedId === themeButton.modelData.id ? Theme.surface : Theme.bg
                            border.color: menu.selectedId === themeButton.modelData.id ? Theme.accent : Theme.faint
                            radius: 4
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: themeButton.modelData.name + (Theme.appearance.theme === themeButton.modelData.id ? " ✓" : "")
                                color: Theme.fg; font.family: Theme.mono; font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                            Row {
                                spacing: 3
                                Repeater {
                                    model: ["bg", "fg", "red", "green", "yellow", "blue", "magenta", "cyan"]
                                    Rectangle { required property string modelData; width: 10; height: 9; radius: 1; color: themeButton.modelData.colors[modelData] || themeButton.modelData.accent }
                                }
                            }
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true; visible: menu.filtered.length === 0
                    text: "No themes found."; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11
                }
                Flickable {
                    id: details
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentHeight: detailColumn.implicitHeight
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar {}
                    Connections {
                        target: menu
                        function onSelectedIdChanged() { details.contentY = 0; }
                    }
                    ColumnLayout {
                        id: detailColumn
                        width: details.width - 12; spacing: 12
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: "Background"
                                color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12
                            }
                            Action { text: menu.showApps ? "Show desktop" : "Show apps"; onClicked: menu.showApps = !menu.showApps }
                        }
                        Loader {
                            active: menu.opened && !sidePreview.active
                            visible: active
                            Layout.fillWidth: true
                            Layout.preferredHeight: width * 0.55
                            sourceComponent: appearancePreview
                        }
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
                            Text { Layout.fillWidth: true; text: "Theme wallpapers"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12 }
                            Action { text: "Choose image…"; onClicked: imagePicker.open() }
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
                                    onClicked: menu.previewWallpaper = modelData.uri
                                    background: Rectangle {
                                        color: Theme.surface
                                        border.width: 2
                                        border.color: menu.previewView === "wallpaper" && menu.previewWallpaper === wallpaperButton.modelData.uri ? Theme.accent : Theme.faint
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
                            text: "This theme has no wallpapers."; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11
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
                    Item { Layout.fillWidth: true }
                    Action { text: "Reset preview"; enabled: menu.pending && !change.running; onClicked: menu.reset() }
                    Action {
                        text: change.running ? "Applying…" : (menu.backgroundChanged ? "Apply theme and background" : "Apply theme")
                        highlighted: true
                        enabled: menu.canApply
                        onClicked: menu.applySelection()
                    }
                }
            }
            focus: menu.opened
            Keys.onEscapePressed: menu.opened = false
            Keys.onUpPressed: menu.stepTheme(-1)
            Keys.onDownPressed: menu.stepTheme(1)
            Keys.onReturnPressed: menu.applySelection()
        }
    }
}
