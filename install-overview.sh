#!/usr/bin/env bash
set -euo pipefail

if ! command -v hyprpm >/dev/null; then
    sudo pacman -S --needed hyprpm
fi

# The G14's Git configuration rewrites public GitHub URLs to SSH.
# Keep the public plugin build on HTTPS without changing the user's Git setup.
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1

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
