#!/usr/bin/env bash
set -euo pipefail

if hyprctl plugin list 2>/dev/null | grep -qi hymission; then
    echo "Hymission já está ativo."
    exit 0
fi

sudo pacman -S --needed hyprpm gtk4-layer-shell

# The G14's Git configuration rewrites public GitHub URLs to SSH.
# Keep the public plugin build on HTTPS without changing the user's Git setup.
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1

hyprpm update
if hyprpm list | grep -q 'hymission'; then
    hyprpm update -f
else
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
