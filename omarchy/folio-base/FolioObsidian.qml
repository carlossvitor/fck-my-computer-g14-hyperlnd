pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "platform"

Surface {
    id: sidebar
    screen: Quickshell.screens.find(output => output.name.startsWith("eDP")) ?? Quickshell.screens[0] ?? null
    anchors { top: true; right: true }
    implicitWidth: 424
    implicitHeight: {
        const rows = tab === 0 ? notes : taskItems;
        const shown = Math.min(6, rows.filter(row => !row.heading).length);
        const headings = tab === 1 ? rows.filter(row => row.heading).length : 0;
        const form = composing ? (tab === 0 ? 45 : 78) : 0;
        const minimum = composing && tab === 1 ? 310 : 120;
        return Math.min(465, Math.max(minimum, 95 + shown * 54 + headings * 29 + form + (message ? 23 : 0)));
    }
    exclusionMode: ExclusionMode.Ignore
    layer: "above"
    keyboard: opened && editing
    visible: screen !== null && !ShellState.locked
    color: "transparent"

    property bool opened: false
    property bool editing: false
    property bool composing: false
    property int tab: 0
    property var entry: null
    property var vaultData: ({})
    property string message: ""
    property string deleteKey: ""
    readonly property var notes: vaultData.notes ?? []
    readonly property var tasks: vaultData.tasks ?? []
    readonly property var groups: ["Atrasadas", "Hoje", "Próximas", "Sem prazo"]
    property var openGroups: defaultGroups()
    readonly property var taskItems: {
        const rows = [];
        for (const group of groups) {
            const matches = tasks.filter(task => task.group === group);
            if (matches.length === 0)
                continue;
            rows.push({heading: true, group: group, total: matches.length});
            if (openGroups[group])
                rows.push(...matches);
        }
        return rows;
    }
    readonly property color fill: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.06))
    readonly property string helper: Theme.configHome + "/quickshell/folio/folio_obsidian.py"
    readonly property var priorities: [
        {symbol: "", label: "Normal"}, {symbol: "🔺", label: "Máxima"}, {symbol: "⏫", label: "Alta"},
        {symbol: "🔼", label: "Média"}, {symbol: "🔽", label: "Baixa"}, {symbol: "⏬", label: "Mínima"}
    ]

    Component.onCompleted: console.info("FOLIO_NOTAS_TAREFAS_READY")
    onVisibleChanged: if (!visible) close()
    Connections {
        target: ShellState
        function onAskingChanged() { if (ShellState.asking) sidebar.close(); }
        function onKeysChanged() { if (ShellState.keys) sidebar.close(); }
    }

    function defaultGroups(): var {
        return {"Atrasadas": true, "Hoje": true, "Próximas": false, "Sem prazo": true};
    }

    function toggleGroup(group): void {
        const next = Object.assign({}, openGroups);
        next[group] = !next[group];
        openGroups = next;
    }

    function clearDraft(): void {
        editing = false;
        composing = false;
        entry = null;
        deleteKey = "";
        titleInput?.clear();
        dateInput?.clear();
        if (priorityInput)
            priorityInput.currentIndex = 0;
    }

    function close(): void {
        enterDelay.stop();
        leaveDelay.stop();
        clearDraft();
        message = "";
        opened = false;
    }

    function openFile(path): void {
        if (!path)
            return;
        if (Qt.openUrlExternally("obsidian://open?path=" + encodeURIComponent(path)))
            close();
        else
            message = "O sistema não abriu o Obsidian.";
    }

    function begin(row): void {
        if (row?.recurring) {
            openFile(vaultData.taskfile);
            return;
        }
        entry = row;
        composing = true;
        editing = true;
        titleInput.text = row?.title ?? "";
        dateInput.text = row?.due ?? "";
        priorityInput.currentIndex = Math.max(0, priorities.findIndex(item => item.symbol === (row?.priority ?? "")));
        Qt.callLater(row ? dateInput.forceActiveFocus : titleInput.forceActiveFocus);
    }

    function send(operation, payload): void {
        if (writer.running || !vaultData.vault)
            return;
        message = "";
        writer.operation = operation;
        writer.payload = JSON.stringify(Object.assign({vault: vaultData.vault}, payload)) + "\n";
        writer.received = false;
        writer.running = true;
    }

    function submit(): void {
        if (tab === 0) {
            send("new-note", {text: titleInput.text});
        } else {
            const fields = {due: dateInput.text, priority: priorities[priorityInput.currentIndex]?.symbol ?? ""};
            if (entry)
                send("change-task", Object.assign({row: entry.row, token: entry.token}, fields));
            else
                send("add-task", Object.assign({title: titleInput.text}, fields));
        }
    }

    function toggleTask(row): void {
        if (row.recurring)
            openFile(vaultData.taskfile);
        else
            send("complete-task", {row: row.row, token: row.token});
    }

    function trashNote(row): void {
        if (deleteKey === row.key) {
            send("trash-note", {key: row.key});
            deleteKey = "";
        } else {
            deleteKey = row.key;
            message = "Clique no ✓ para mover a nota à lixeira.";
        }
    }

    function removeTask(row): void {
        if (row.recurring) {
            openFile(vaultData.taskfile);
            return;
        }
        if (deleteKey === row.token) {
            send("remove-task", {row: row.row, token: row.token});
            deleteKey = "";
        } else {
            deleteKey = row.token;
            message = "Clique no ✓ para remover a tarefa. Uma cópia será guardada.";
        }
    }

    mask: Region {
        Region { item: trigger }
        Region { item: drawer; intersection: Intersection.Combine }
    }

    Item {
        id: trigger
        width: 138
        height: 5
        x: sidebar.width - width
        HoverHandler {
            onHoveredChanged: {
                if (hovered && !sidebar.opened && !ShellState.asking && !ShellState.keys)
                    enterDelay.restart();
                else if (!hovered)
                    enterDelay.stop();
            }
        }
    }

    Timer {
        id: enterDelay
        interval: 160
        onTriggered: {
            sidebar.openGroups = sidebar.defaultGroups();
            sidebar.opened = true;
            leaveDelay.restart();
        }
    }
    Timer {
        id: leaveDelay
        interval: 360
        onTriggered: if (!over.hovered && !sidebar.editing) sidebar.close()
    }
    Timer {
        running: sidebar.opened
        interval: 4000
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!writer.running) readVault.running = true
    }

    Process {
        id: readVault
        command: ["python3", sidebar.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (writer.running)
                    return;
                try { sidebar.vaultData = JSON.parse(text); }
                catch (_) { sidebar.vaultData = {}; }
            }
        }
    }

    Process {
        id: writer
        property string payload: ""
        property string operation: ""
        property bool received: false
        command: ["python3", sidebar.helper, operation]
        stdinEnabled: true
        onStarted: {
            write(payload);
            payload = "";
        }
        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0 && !received)
                sidebar.message = "O leitor do Obsidian falhou.";
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    writer.received = true;
                    if (result.error) {
                        sidebar.message = result.error;
                        if (!sidebar.composing)
                            Qt.callLater(() => { readVault.running = true; });
                    } else {
                        sidebar.vaultData = result;
                        sidebar.clearDraft();
                        sidebar.message = writer.operation === "copy-note" ? "Nota copiada." : "";
                    }
                } catch (_) {
                    sidebar.message = "Sem resposta do leitor do Obsidian.";
                }
            }
        }
    }

    component PanelButton: Controls.Button {
        id: button
        property bool selected: false
        property int curve: 9
        Layout.preferredHeight: 31
        Layout.minimumWidth: 25
        background: Rectangle {
            radius: button.curve
            color: button.selected ? Theme.fg : button.hovered ? Theme.faint : sidebar.fill
        }
        contentItem: Text {
            text: button.text
            color: button.selected ? Theme.bg : Theme.fg
            font.family: Theme.mono
            font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component PanelField: Controls.TextField {
        color: Theme.fg
        placeholderTextColor: Theme.dim
        font.family: Theme.mono
        font.pixelSize: 12
        background: Rectangle { color: sidebar.fill; radius: 9 }
    }

    Rectangle {
        id: drawer
        width: Math.max(0, sidebar.width - 14)
        height: Math.max(0, sidebar.height - 8)
        x: sidebar.width - width
        y: sidebar.opened ? 0 : -height
        visible: y > -height
        radius: 18
        color: Theme.bg
        border.color: Theme.faint
        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        HoverHandler {
            id: over
            onHoveredChanged: hovered ? leaveDelay.stop() : leaveDelay.restart()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: ["Notas " + sidebar.notes.length, "Tarefas " + sidebar.tasks.length]
                    delegate: PanelButton {
                        id: tabButton
                        required property int index
                        required property string modelData
                        text: modelData
                        Layout.fillWidth: true
                        selected: sidebar.tab === index
                        curve: 16
                        onClicked: {
                            if (sidebar.tab !== index) {
                                sidebar.clearDraft();
                                sidebar.message = "";
                                sidebar.tab = index;
                            }
                        }
                    }
                }
            }

            PanelButton {
                Layout.fillWidth: true
                visible: !sidebar.composing && !!(sidebar.tab === 0 ? sidebar.vaultData.vault : sidebar.vaultData.taskfile)
                text: sidebar.tab === 0 ? "Nova nota…" : "Nova tarefa…"
                onClicked: sidebar.begin(null)
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: sidebar.composing
                spacing: 5

                PanelField {
                    id: titleInput
                    Layout.fillWidth: true
                    placeholderText: sidebar.tab === 0 ? "Escreva uma nota…" : "Título da tarefa"
                    readOnly: !!sidebar.entry
                    selectByMouse: true
                    onAccepted: if (sidebar.tab === 0) sidebar.submit()
                    Keys.onEscapePressed: sidebar.clearDraft()
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: sidebar.tab === 1
                    PanelField {
                        id: dateInput
                        Layout.fillWidth: true
                        placeholderText: "Prazo · AAAA-MM-DD"
                        selectByMouse: true
                        onAccepted: sidebar.submit()
                        Keys.onEscapePressed: sidebar.clearDraft()
                    }
                    Basic.ComboBox {
                        id: priorityInput
                        model: sidebar.priorities
                        textRole: "label"
                        Layout.preferredWidth: 122
                        Layout.preferredHeight: 31
                        background: Rectangle {
                            color: priorityInput.down ? Theme.faint : sidebar.fill
                            radius: 9
                        }
                        indicator: Text {
                            x: priorityInput.width - width - 9
                            y: (priorityInput.height - height) / 2
                            text: priorityInput.popup.visible ? "▴" : "▾"
                            color: Theme.fg
                            font.family: Theme.mono
                        }
                        contentItem: Text {
                            leftPadding: 9
                            rightPadding: 22
                            text: priorityInput.displayText
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            color: Theme.fg
                            font.family: Theme.mono
                            font.pixelSize: 12
                        }
                        delegate: Basic.ItemDelegate {
                            id: priorityOption
                            required property int index
                            required property var modelData
                            width: priorityList.width
                            implicitHeight: 27
                            highlighted: index === priorityInput.highlightedIndex
                            contentItem: Text {
                                text: priorityOption.modelData.label
                                color: Theme.fg
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                                font.family: Theme.mono
                                font.pixelSize: 12
                                font.bold: priorityOption.index === priorityInput.currentIndex
                            }
                            background: Rectangle {
                                radius: 6
                                color: priorityOption.highlighted || priorityOption.index === priorityInput.currentIndex
                                    ? Theme.faint : "transparent"
                            }
                        }
                        popup: Basic.Popup {
                            y: priorityInput.height + 3
                            width: priorityInput.width
                            height: 27 * priorityInput.count + 8
                            padding: 4
                            margins: 8
                            contentItem: ListView {
                                id: priorityList
                                clip: true
                                model: priorityInput.popup.visible ? priorityInput.delegateModel : null
                                currentIndex: priorityInput.highlightedIndex
                            }
                            background: Rectangle {
                                color: Theme.bg
                                border.color: Theme.faint
                                radius: 9
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    PanelButton { text: "Cancelar"; onClicked: sidebar.clearDraft() }
                    PanelButton {
                        text: "Salvar"
                        selected: true
                        enabled: !writer.running && titleInput.text.trim() !== ""
                        onClicked: sidebar.submit()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: sidebar.message || sidebar.vaultData.error
                    || (sidebar.tab === 1 && sidebar.vaultData.vault && !sidebar.vaultData.taskfile ? "TaskForge indisponível neste cofre." : "")
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                color: Theme.dim
                font.family: Theme.mono
                font.pixelSize: 11
            }

            ListView {
                id: entries
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5
                boundsBehavior: Flickable.StopAtBounds
                model: sidebar.tab === 0 ? sidebar.notes : sidebar.taskItems
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                delegate: Item {
                    id: listEntry
                    required property var modelData
                    width: entries.width - 8
                    height: modelData.heading ? 24 : 49

                    Loader {
                        anchors.fill: parent
                        sourceComponent: listEntry.modelData.heading ? groupHeading : entryCard
                    }

                    Component {
                        id: groupHeading
                        PanelButton {
                            id: groupButton
                            text: (sidebar.openGroups[listEntry.modelData.group] ? "▾  " : "▸  ")
                                + listEntry.modelData.group + "  " + listEntry.modelData.total
                            contentItem: Text {
                                leftPadding: 7
                                text: groupButton.text
                                color: Theme.dim
                                font.family: Theme.mono
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: sidebar.toggleGroup(listEntry.modelData.group)
                        }
                    }

                    Component {
                        id: entryCard
                        Rectangle {
                            id: row
                            readonly property var modelData: listEntry.modelData
                            radius: 9
                            color: overRow.hovered ? Theme.faint : sidebar.fill
                            HoverHandler { id: overRow }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4

                                PanelButton {
                                    visible: sidebar.tab === 1
                                    text: row.modelData.recurring ? "↻" : "○"
                                    enabled: !writer.running
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.text: row.modelData.recurring ? "Concluir recorrência no Obsidian" : "Concluir tarefa"
                                    onClicked: sidebar.toggleTask(row.modelData)
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: row.modelData.title
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: Theme.fg
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                        TapHandler {
                                            onTapped: sidebar.openFile(sidebar.tab === 0 ? row.modelData.path : sidebar.vaultData.taskfile)
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        text: sidebar.tab === 0
                                            ? new Date(row.modelData.updated * 1000).toLocaleString(Qt.locale(), "dd/MM/yyyy HH:mm")
                                            : [row.modelData.due ? row.modelData.due.split("-").reverse().join("/") : "",
                                               row.modelData.priority ? sidebar.vaultData.priorities?.[row.modelData.priority] : ""].filter(x => x).join(" · ")
                                        color: Theme.dim
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                    }
                                }

                                PanelButton {
                                    visible: sidebar.tab === 0
                                    text: "⧉"
                                    enabled: !writer.running
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.text: "Copiar a nota"
                                    onClicked: sidebar.send("copy-note", {key: row.modelData.key})
                                }
                                PanelButton {
                                    visible: sidebar.tab === 0
                                    text: row.modelData.pinned ? "★" : "☆"
                                    selected: !!row.modelData.pinned
                                    enabled: !writer.running
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.text: "Fixar ou desafixar"
                                    onClicked: sidebar.send("pin", {key: row.modelData.key})
                                }
                                PanelButton {
                                    visible: sidebar.tab === 0 && !!row.modelData.quick
                                    text: sidebar.deleteKey === row.modelData.key ? "✓" : "⌫"
                                    enabled: !writer.running
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.text: "Mover nota rápida à lixeira"
                                    onClicked: sidebar.trashNote(row.modelData)
                                }
                                PanelButton {
                                    visible: sidebar.tab === 1
                                    text: "⚑"
                                    enabled: !writer.running
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.text: "Editar prioridade e prazo"
                                    onClicked: sidebar.begin(row.modelData)
                                }
                                PanelButton {
                                    visible: sidebar.tab === 1 && !row.modelData.recurring
                                    text: sidebar.deleteKey === row.modelData.token ? "✓" : "⌫"
                                    enabled: !writer.running
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.text: "Remover tarefa"
                                    onClicked: sidebar.removeTask(row.modelData)
                                }

                            }
                        }
                    }
                }
            }
        }
    }
}
