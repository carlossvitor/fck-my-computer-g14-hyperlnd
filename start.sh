#!/usr/bin/env bash
set -euo pipefail
dbus-update-activation-environment --systemd WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
systemctl --user start desktop-shell-hypr.service
wl-paste --watch cliphist store &
nm-applet &
blueman-applet &
pasystray &
/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 &
start_shiftray() {
    local watcher=org.kde.StatusNotifierWatcher
    local attempt
    local executable
    executable=$(command -v shiftray || true)
    if [[ -z "$executable" ]]; then
        executable="$HOME/Downloads/asus-tso-helper-x86_64.AppImage"
        [[ -x "$executable" ]] || return 0
    fi
    # Shiftray opens its window if Qt cannot see a tray when it starts.
    for (( attempt = 0; attempt < 20; attempt++ )); do
        if [[ $(busctl --user --timeout=1s get-property "$watcher" /StatusNotifierWatcher \
            "$watcher" IsStatusNotifierHostRegistered 2>/dev/null) == "b true" ]]; then
            systemctl --user is-active --quiet shiftray-watch.service || systemd-run --user --collect --unit=shiftray-watch --property=Restart=always --property=RestartSec=5s "$executable" --minimized
            return
        fi
        sleep 0.25
    done
    echo "Folio tray unavailable. Launch Shiftray from the menu." >&2
}
start_shiftray &
if ! systemctl --user start glyph-shot-hypr.service g14-hypr-idle.service g14-display-watch.service; then
    echo "Could not start Glyph or the display and idle controls." >&2
fi
wait
