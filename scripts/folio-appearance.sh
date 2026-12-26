#!/usr/bin/env bash
set -euo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
config=${XDG_CONFIG_HOME:-"$HOME/.config"}
data=${XDG_DATA_HOME:-"$HOME/.local/share"}
install -d "$HOME/.local/bin" "$HOME/.config/hypr/g14" "$config/folio/themes/original" "$data/applications"
install -m 0755 "$repo/appearance/folio-theme" "$HOME/.local/bin/folio-theme"
install -m 0644 "$repo/codex-workspace.lua" "$HOME/.config/hypr/g14/codex-workspace.lua"
install -m 0644 "$repo/appearance/folio-appearance.desktop" "$data/applications/folio-appearance.desktop"
baseline="$config/folio/themes/original/theme.json"
if [[ ! -e "$baseline" ]]; then
    install -m 0644 "$repo/appearance/themes/original/theme.json" "$baseline"
fi
manager="$HOME/.local/bin/folio-theme"
active=$("$manager" current)
"$manager" set "$active" --no-reload
