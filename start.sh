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
    # Shiftray opens its window if Qt cannot see a tray when it starts.
    for (( attempt = 0; attempt < 20; attempt++ )); do
        if [[ $(busctl --user --timeout=1s get-property "$watcher" /StatusNotifierWatcher \
            "$watcher" IsStatusNotifierHostRegistered 2>/dev/null) == "b true" ]]; then
            shiftray --minimized
            return
        fi
        sleep 0.25
    done
    echo "Bandeja do Folio indisponível. Inicie o Shiftray pelo menu." >&2
}
start_shiftray &
if ! systemctl --user start glyph-shot-hypr.service g14-hypr-idle.service; then
    echo "Falha ao iniciar a captura Glyph ou os controles de inatividade." >&2
fi
wait
