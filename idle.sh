#!/usr/bin/env bash
set -euo pipefail

secure_lock() {
    local state
    state=$(timeout 0.4s qs ipc -c folio-hypr call suspendLock isSecure 2>/dev/null || true)
    [[ "$state" == true ]] && return
    if ! timeout 0.6s qs ipc -c folio-hypr call shell lock >/dev/null 2>&1; then
        timeout 2s swaylock -f
        return
    fi
    local deadline=$((SECONDS + 3))
    while (( SECONDS < deadline )); do
        state=$(timeout 0.4s qs ipc -c folio-hypr call suspendLock isSecure 2>/dev/null || true)
        [[ "$state" == true ]] && return
        sleep 0.1
    done
    echo "Folio did not confirm that the session locked." >&2
    return 1
}

case "${1:---run}" in
    --off)
        secure_lock
        session_id=${XDG_SESSION_ID:-$(loginctl show-session auto -p Id --value 2>/dev/null || true)}
        if [[ "$session_id" =~ ^[[:alnum:]]+$ ]]; then
            sudo -n /usr/bin/systemctl start "folio-idle-poweroff@$session_id.timer" || true
        fi
        hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })'
        ;;
    --on|--resume)
        timeout 2s hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })' || true
        session_id=${XDG_SESSION_ID:-$(loginctl show-session auto -p Id --value 2>/dev/null || true)}
        if [[ "$session_id" =~ ^[[:alnum:]]+$ ]]; then
            sudo -n /usr/bin/systemctl stop "folio-idle-poweroff@$session_id.timer" || true
        fi
        ;;
    --lock)
        secure_lock
        ;;
    --suspend)
        secure_lock
        systemctl --check-inhibitors=yes --no-ask-password --no-block suspend
        ;;
    --run)
        exec swayidle -w -C /dev/null \
            timeout 300 'bash "$HOME/.config/hypr/g14/idle.sh" --off' \
                resume 'bash "$HOME/.config/hypr/g14/idle.sh" --on' \
            timeout 900 'bash "$HOME/.config/hypr/g14/idle.sh" --suspend' \
            before-sleep 'bash "$HOME/.config/hypr/g14/idle.sh" --lock' \
            after-resume 'bash "$HOME/.config/hypr/g14/idle.sh" --on'
        ;;
    *) exit 2 ;;
esac
