pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "platform"

Scope {
    id: menu

    property bool opened: false
    property var output: null
    property string runningAction: ""

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!focusReturn.running || event.name !== "activespecial") return;
            const [workspace, monitor] = event.data.split(",");
            if (monitor !== menu.output?.name || (workspace !== "special:codex" && workspace !== "special:scratchpad"))
                return;
            focusReturn.stop();
            scratchpadClose.running = true;
        }
    }

    // Hyprland may reactivate the old scratchpad when the overlay releases its keyboard grab.
    Timer {
        id: focusReturn
        interval: 300
    }

    function toggle(): string {
        if (ShellState.locked || actionProcess.running || scratchpadClose.running)
            return "unavailable";
        if (opened) {
            opened = false;
            return "fechado";
        }
        focusReturn.stop();
        output = ShellState.focusedScreen ?? Quickshell.screens[0] ?? null;
        if (!output)
            return "no display";
        ShellState.close();
        ShellState.keys = false;
        ShellState.menuItem = null;
        opened = true;
        return "aberto";
    }

    function cancel(): void {
        if (scratchpadClose.running) return;
        const monitor = output?.name || "";
        if (!/^[A-Za-z0-9_.-]+$/.test(monitor)) {
            opened = false;
            return;
        }
        const lua = 'local monitor = hl.get_monitor(' + JSON.stringify(monitor) + ')\n'
            + 'local workspace = monitor and monitor.active_special_workspace\n'
            + 'local name = workspace and workspace.addressable_name\n'
            + 'if name == "special:scratchpad" or name == "special:codex" then monitor:set_special_workspace(nil) end';
        scratchpadClose.command = ["timeout", "1s", "hyprctl", "eval", lua];
        scratchpadClose.running = true;
    }

    function activate(action: string): void {
        if (scratchpadClose.running) return;
        opened = false;
        if (action === "lock") {
            ShellState.ipc.lock();
            return;
        }
        runningAction = action;
        actionProcess.command = action === "exit" ? ["hyprctl", "dispatch", "hl.dsp.exit()"] : ["systemctl", action];
        actionProcess.running = true;
    }

    Process {
        id: scratchpadClose
        stderr: StdioCollector { id: scratchpadError }
        onExited: code => {
            if (code !== 0)
                console.warn("Folio: could not hide the scratchpad:", scratchpadError.text.trim());
            if (menu.opened) {
                focusReturn.restart();
                menu.opened = false;
            }
        }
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
            console.warn("Folio: failed to run " + menu.runningAction + ": " + detail);
            Quickshell.execDetached(["notify-send", "Folio Power Menu",
                detail || "Could not complete this action."]);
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
            onDismissed: if (!scratchpadClose.running) menu.opened = false
            onCancelled: menu.cancel()
            onActivated: action => menu.activate(action)
        }
    }
}

