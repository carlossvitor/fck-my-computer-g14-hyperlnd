#!/usr/bin/env bash
set -euo pipefail

command -v hyprpm >/dev/null || {
    echo "hyprpm não encontrado. Instale o gerenciador de plugins do Hyprland." >&2
    exit 1
}

hyprpm update
if ! hyprpm list | grep -q 'hymission'; then
    hyprpm add https://github.com/gfhdhytghd/hymission
fi
hyprpm enable hymission
hyprpm reload
echo "Visão geral instalada. Pressione Win+T para abrir."
