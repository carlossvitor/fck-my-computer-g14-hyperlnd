#!/usr/bin/env bash
set -euo pipefail
case "${1:---run}" in
    --off)
        session_id=${XDG_SESSION_ID:-$(loginctl show-session auto -p Id --value 2>/dev/null || true)}
        if [[ "$session_id" =~ ^[[:alnum:]]+$ ]]; then
            sudo -n /usr/bin/systemctl start "folio-idle-poweroff@$session_id.timer" || true
        fi
        hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })'
        ;;
    --on)
        hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })'
        session_id=${XDG_SESSION_ID:-$(loginctl show-session auto -p Id --value 2>/dev/null || true)}
        if [[ "$session_id" =~ ^[[:alnum:]]+$ ]]; then
            sudo -n /usr/bin/systemctl stop "folio-idle-poweroff@$session_id.timer" || true
        fi
        ;;
    --lock)
        state=$(qs ipc -c folio-hypr call suspendLock isSecure 2>/dev/null || true)
        if [[ "$state" != true ]]; then
            qs ipc -c folio-hypr call shell lock >/dev/null 2>&1 || exec swaylock -f
        fi
        ;;
    --resume)
        for i in {1..10}; do
            hyprctl eval 'hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1.5 })' >/dev/null 2>&1 && break
            sleep 0.25
        done
        # Keep the Wayland session lock alive while the user is unlocking.
        while true; do
            state=$(qs ipc -c folio-hypr call suspendLock isSecure 2>/dev/null || true)
            [[ "$state" == false ]] && break
            sleep 0.25
        done
        systemctl --user restart desktop-shell-hypr.service
        ;;
    --run)
        exec swayidle -w -C /dev/null \
            timeout 300 'bash "$HOME/.config/hypr/g14/idle.sh" --off' \
                resume 'bash "$HOME/.config/hypr/g14/idle.sh" --on' \
            timeout 900 'systemctl --check-inhibitors=yes --no-ask-password suspend' \
            before-sleep 'bash "$HOME/.config/hypr/g14/idle.sh" --lock' \
            after-resume 'bash "$HOME/.config/hypr/g14/idle.sh" --resume >/dev/null 2>&1 &'
        ;;
    *) exit 2 ;;
esac
