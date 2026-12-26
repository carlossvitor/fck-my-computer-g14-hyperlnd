pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import ".."
import "HyprLogic.js" as HyprLogic

// Hyprland backend for the existing Folio DeskState interface.
DeskState {
    id: desktop
    readonly property var workspaces: Hyprland.workspaces.values
    readonly property string focusedOutput: Hyprland.focusedMonitor?.name ?? ""

    function goTo(desk: string): void {
        const target = Hyprland.workspaces.values.find(w => w.name === desk);
        if (target)
            target.activate();
    }
    function focus(window): void {
        if (/^0x[0-9a-f]+$/i.test(String(window.id)))
            Hyprland.dispatch('hl.dsp.focus({ window = "address:' + window.id + '" })');
    }
    function merge(from: string, onto: string): void {
        if (!/^\d+$/.test(onto))
            return;
        for (const window of windows) {
            if (window.workspace === from && /^0x[0-9a-f]+$/i.test(window.id))
                Hyprland.dispatch('hl.dsp.window.move({ window = "address:' + window.id + '", workspace = "' + onto + '", follow = false })');
        }
        refresh();
    }

    property bool pending: false
    function refresh(): void {
        pending = true;
        debounce.restart();
    }
    property Timer debounce: Timer {
        interval: 60
        onTriggered: {
            if (!query.running) {
                desktop.pending = false;
                query.running = true;
            }
        }
    }
    property Process query: Process {
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl -j clients; printf ',\"active\":'; hyprctl -j activewindow; printf ',\"monitors\":'; hyprctl -j monitors; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const state = JSON.parse(text);
                    const clients = state.clients.filter(c => c.mapped !== false);
                    // Focus and visibility must agree with the displayed
                    // workspace, including when activewindow is stale.
                    const active = String(state.active?.address || "");
                    const key = address => String(address || "").replace(/^0x/i, "").toLowerCase();
                    desktop.windows = clients.map(c => ({
                        id: String(c.address || ""),
                        app: String(c.class || ""),
                        title: String(c.title || ""),
                        workspace: String(c.workspace?.name || ""),
                        focused: HyprLogic.visible(c, state.monitors) && key(c.address) === key(active),
                        visible: HyprLogic.visible(c, state.monitors),
                        urgent: !!c.urgent
                    })).filter(w => w.id && w.workspace);
                    const showing = {};
                    for (const monitor of state.monitors)
                        showing[monitor.name] = monitor.activeWorkspace?.name || "";
                    desktop.showing = showing;
                    const focused = clients.find(c => key(c.address) === key(active) && HyprLogic.visible(c, state.monitors));
                    desktop.inFocus = focused ? {
                        id: focused.address,
                        x: focused.at?.[0] || 0,
                        y: focused.at?.[1] || 0,
                        width: focused.size?.[0] || 0,
                        height: focused.size?.[1] || 0,
                        desk: String(focused.workspace?.name || "")
                    } : null;
                    desktop.settle();
                } catch (error) {
                    console.warn("Folio Hyprland window list:", error);
                }
            }
        }
        onExited: {
            if (desktop.pending)
                desktop.debounce.restart();
        }
    }
    property Connections events: Connections {
        target: Hyprland
        function onRawEvent(event) { desktop.refresh(); }
    }
    Component.onCompleted: refresh()
}
