.pragma library

// Hyprland can keep activewindow and hidden=false pointing at a special
// workspace after it is closed. Check the workspace displayed on its monitor.
function visible(client, monitors) {
    if (client.mapped === false || client.hidden)
        return false;
    var monitor = monitors.find(function(m) { return m.id === client.monitor; });
    if (!monitor)
        return false;
    var desk = String(client.workspace?.name || "");
    if (desk.startsWith("special:"))
        return desk === String(monitor.specialWorkspace?.name || "");
    return !!client.pinned || desk === String(monitor.activeWorkspace?.name || "");
}
