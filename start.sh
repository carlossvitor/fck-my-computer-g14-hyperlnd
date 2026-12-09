#!/usr/bin/env bash
set -euo pipefail
dbus-update-activation-environment --systemd WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
systemctl --user start desktop-shell-hypr.service glyph-shot-hypr.service g14-hypr-idle.service
wl-paste --watch cliphist store &
nm-applet &
blueman-applet &
pasystray &
/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 &
shiftray --minimized &
wait
