pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "platform"

Scope {
    id: menu

    property bool opened: false
    property var output: null
    property string runningAction: ""

    function toggle(): string {
        if (ShellState.locked || actionProcess.running)
            return "indisponível";
        if (opened) {
            opened = false;
            return "fechado";
        }
        output = ShellState.focusedScreen ?? Quickshell.screens[0] ?? null;
        if (!output)
            return "sem tela";
        ShellState.close();
        ShellState.keys = false;
        ShellState.menuItem = null;
        opened = true;
        return "aberto";
    }

    function activate(action: string): void {
        opened = false;
        if (action === "lock") {
            ShellState.ipc.lock();
            return;
        }
        runningAction = action;
        actionProcess.command = action === "exit" ? ["hyprctl", "dispatch", "hl.dsp.exit()"] : ["systemctl", action];
        actionProcess.running = true;
    }

    Connections {
        target: ShellState
        function onLockedChanged() { if (ShellState.locked) menu.opened = false; }
        function onAskingChanged() { if (ShellState.asking) menu.opened = false; }
        function onKeysChanged() { if (ShellState.keys) menu.opened = false; }
        function onFaceChanged() { menu.opened = false; }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (menu.opened && !Quickshell.screens.includes(menu.output))
                menu.opened = false;
        }
    }

    IpcHandler {
        target: "folioPower"
        function toggle(): string { return menu.toggle(); }
        function ready(): bool { return true; }
    }

    Process {
        id: actionProcess
        stderr: StdioCollector { id: errorOutput }
        onExited: (code, status) => {
            if (code === 0 && status === 0)
                return;
            const detail = errorOutput.text.trim();
            console.warn("Folio: falha em " + menu.runningAction + ": " + detail);
            Quickshell.execDetached(["notify-send", "Menu de energia do Folio",
                detail || "Não foi possível executar esta ação."]);
        }
    }

    Surface {
        id: surface
        screen: menu.output
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        layer: "overlay"
        keyboard: menu.opened
        onVisibleChanged: if (visible && menu.opened) drawer.forceActiveFocus()
        visible: menu.output !== null && (menu.opened || drawer.revealed)

        FolioPowerDrawer {
            id: drawer
            anchors.fill: parent
            opened: menu.opened
            paper: Theme.bg
            foreground: Theme.fg
            onDismissed: menu.opened = false
            onActivated: action => menu.activate(action)
        }
    }
}

