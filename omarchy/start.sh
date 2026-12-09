#!/usr/bin/env bash
set -euo pipefail

dbus-update-activation-environment --systemd WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
systemctl --user start glyph-shot-omarchy.service
bash "$HOME/.config/omarchy/folio/theme-bar.sh"

# Shiftray is optional, and may already be started by the user.
if command -v shiftray >/dev/null && ! pgrep -x shiftray >/dev/null; then
    watcher=org.kde.StatusNotifierWatcher
    for (( attempt=0; attempt<20; attempt++ )); do
        if [[ $(busctl --user --timeout=1s get-property "$watcher" /StatusNotifierWatcher \
            "$watcher" IsStatusNotifierHostRegistered 2>/dev/null) == "b true" ]]; then
            shiftray --minimized &
            break
        fi
        sleep 0.25
    done
fi
