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
echo "Visão geral instalada. Pressione Win+T para abrir."
