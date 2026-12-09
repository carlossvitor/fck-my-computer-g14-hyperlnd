#!/usr/bin/env bash
set -euo pipefail

state_dir="$HOME/.local/state/folio-omarchy"
theme_name_file="$HOME/.local/state/omarchy/current/theme.name"
bar_off="$HOME/.local/state/omarchy/toggles/bar-off"
bar_was_visible="$state_dir/bar-was-visible"

mkdir -p "$state_dir"
exec 9>"$state_dir/theme-bar.lock"
flock 9

# A prior theme change may still have a hook running. Always follow the theme
# that is active now, rather than the hook's possibly stale argument.
theme_name=$(cat "$theme_name_file" 2>/dev/null || true)
if [[ "$theme_name" == "folio" ]]; then
    if [[ ! -e "$bar_off" ]]; then
        touch "$bar_was_visible"
    fi
    # Hide the stock bar before Folio appears. Repeat the command even when the
    # flag exists, so Omarchy's shell re-reads it after a theme/shell restart.
    omarchy toggle bar on
    if ! systemctl --user start folio-omarchy.service ||
       ! systemctl --user is-active --quiet folio-omarchy.service; then
        systemctl --user stop folio-omarchy.service || true
        if [[ -e "$bar_was_visible" ]]; then
            omarchy toggle bar off
            rm -f -- "$bar_was_visible"
        fi
        echo "A barra Folio não iniciou; a barra Omarchy continua disponível." >&2
        exit 1
    fi
else
    systemctl --user stop folio-omarchy.service || true
    if [[ -e "$bar_was_visible" ]]; then
        omarchy toggle bar off
        rm -f -- "$bar_was_visible"
    fi
fi
