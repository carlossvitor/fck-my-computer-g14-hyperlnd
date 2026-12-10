#!/usr/bin/env bash
set -euo pipefail

state_dir="$HOME/.local/state/folio-omarchy"
theme_name_file="$HOME/.local/state/omarchy/current/theme.name"
bar_off="$HOME/.local/state/omarchy/toggles/bar-off"
bar_was_visible="$state_dir/bar-was-visible"
previous_bar="$state_dir/previous-bar-id"
shell_config="$HOME/.config/omarchy/shell.json"
empty_bar_id="folio.empty-bar"
failed_boot="$state_dir/bar-failed-boot"
boot_id=$(cat /proc/sys/kernel/random/boot_id)

mkdir -p "$state_dir"
exec 9>"$state_dir/theme-bar.lock"
flock 9

# User systemd units need the same Omarchy path as interactive commands.
if [[ -z "${OMARCHY_PATH:-}" && -r /etc/omarchy.conf ]]; then
    # shellcheck source=/dev/null
    source /etc/omarchy.conf
fi
export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"

current_bar() {
    if [[ -f "$shell_config" ]]; then
        jq -r '.bar.id // "omarchy.bar"' "$shell_config"
    else
        printf '%s\n' omarchy.bar
    fi
}

restore_previous_bar() {
    if [[ $(current_bar) == "$empty_bar_id" ]]; then
        local restore_bar
        restore_bar=$(cat "$previous_bar" 2>/dev/null || printf '%s' omarchy.bar)
        omarchy plugin enable "$restore_bar"
        [[ $(current_bar) == "$restore_bar" ]] || {
            echo "O Omarchy não restaurou a barra anterior: $restore_bar" >&2
            return 1
        }
        rm -f -- "$previous_bar"
    fi
}

# A prior theme change may still have a hook running. Always follow the theme
# that is active now, rather than the hook's possibly stale argument.
theme_name=$(cat "$theme_name_file" 2>/dev/null || true)
if [[ "$theme_name" == "folio" ]]; then
    # A failed start restores Omarchy's bar. Do not retry on the flag change
    # that restoration itself creates; a new boot, reinstall or theme switch
    # permits another attempt.
    if [[ $(cat "$failed_boot" 2>/dev/null || true) == "$boot_id" ]]; then
        exit 0
    fi
    if [[ ! -e "$bar_off" ]]; then
        touch "$bar_was_visible"
    fi
    # Omarchy's hidden bar can reappear after monitor/scale changes. Replace its
    # QML bar plugin instead; the replacement has no layer surface.
    active_bar=$(current_bar)
    if [[ "$active_bar" != "$empty_bar_id" ]]; then
        [[ -f "$HOME/.config/omarchy/plugins/$empty_bar_id/manifest.json" ]] || {
            echo "Plugin da barra Folio ausente. Execute repair-bar.sh." >&2
            exit 1
        }
        printf '%s\n' "$active_bar" > "$previous_bar"
        omarchy-shell shell rescanPlugins >/dev/null
        omarchy plugin enable "$empty_bar_id"
        [[ $(current_bar) == "$empty_bar_id" ]] || {
            echo "O Omarchy não selecionou a barra vazia Folio." >&2
            exit 1
        }
    fi
    if ! systemctl --user start folio-omarchy.service ||
       ! systemctl --user is-active --quiet folio-omarchy.service; then
        systemctl --user stop folio-omarchy.service || true
        printf '%s\n' "$boot_id" > "$failed_boot"
        restore_previous_bar
        if [[ -e "$bar_was_visible" ]]; then
            omarchy toggle bar off
            rm -f -- "$bar_was_visible"
        fi
        echo "A barra Folio não iniciou; a barra Omarchy continua disponível." >&2
        exit 1
    fi
else
    rm -f -- "$failed_boot"
    systemctl --user stop folio-omarchy.service || true
    restore_previous_bar
    if [[ -e "$bar_was_visible" ]]; then
        omarchy toggle bar off
        rm -f -- "$bar_was_visible"
    fi
fi
