#!/usr/bin/env bash
set -euo pipefail

if ! command -v hyprpm >/dev/null; then
    sudo pacman -S --needed hyprpm
fi

hyprpm update
if ! hyprpm list | grep -q 'hymission'; then
    hyprpm add https://github.com/gfhdhytghd/hymission
fi
hyprpm enable hymission
hyprpm reload
hyprctl reload
if ! hyprctl plugin list | grep -qi hymission; then
    echo "Hymission não carregou. Confira a saída do hyprpm acima." >&2
    exit 1
fi
echo "Visão geral instalada. Pressione Win+T para abrir."
