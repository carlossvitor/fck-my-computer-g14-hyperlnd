#!/usr/bin/env bash
set -euo pipefail

input="$HOME/.config/hypr/input.lua"
backup="$HOME/.local/state/folio-omarchy/backups/input-$(date +%Y%m%d-%H%M%S)-$$.lua"
mkdir -p "$(dirname "$input")" "$(dirname "$backup")"
if [[ -f "$input" ]]; then
    cp -p -- "$input" "$backup"
fi

# Keep the override minimal. A partially uncommented Omarchy example can
# prevent require("hypr.input") from loading at all.
cat > "$input" <<'LUA'
-- US International with dead keys: apostrophe + a = á.
hl.config({
  input = {
    kb_layout = "us",
    kb_variant = "intl",
  },
})
LUA

hyprctl reload
hyprctl configerrors
hyprctl getoption input:kb_layout
hyprctl getoption input:kb_variant
echo "Configuração anterior salva em: $backup"
