#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 )); then
    echo "Execute como usuário normal, sem sudo antes do script." >&2
    exit 1
fi

if ! pacman -Q folio >/dev/null 2>&1; then
    if pacman -Si folio >/dev/null 2>&1; then
        sudo pacman -S --needed folio
    else
        if [[ "$(uname -m)" != x86_64 ]]; then
            echo "O pacote deste instalador é para x86_64." >&2
            exit 1
        fi
        package=folio-0.8.7-1-x86_64.pkg.tar.zst
        digest=420c84ab32c51546725f5d952c22872a98a47a1ce33c1ee87b42b34bddff84da
        download_dir=$(mktemp -d)
        trap 'rm -rf -- "$download_dir"' EXIT
        curl -fL "https://pkgs.omarchy.org/stable/x86_64/$package" -o "$download_dir/$package"
        printf '%s  %s\n' "$digest" "$download_dir/$package" | sha256sum -c -
        sudo pacman -U "$download_dir/$package"
    fi
fi

if [[ ! -x /usr/bin/folio || ! -r /usr/share/applications/folio.desktop ]]; then
    echo "O executável ou o atalho do Folio está ausente. Confira a instalação." >&2
    exit 1
fi

xdg-mime default folio.desktop inode/directory
if [[ "$(xdg-mime query default inode/directory)" != folio.desktop ]]; then
    echo "A associação do gerenciador de arquivos não foi aplicada." >&2
    exit 1
fi
echo "Folio (Files) é o gerenciador de arquivos padrão."
