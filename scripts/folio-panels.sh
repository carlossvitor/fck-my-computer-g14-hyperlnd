#!/usr/bin/env bash
# Shared by the G14 installer and updater.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
folio="$HOME/.config/quickshell/folio-hypr"
state="$HOME/.local/state/g14-hypr-migration"
legacy_files=(TopLine.qml g14/G14Panel.qml g14/G14WifiPanel.qml g14/G14BatteryPanel.qml
       g14/G14DisplayPanel.qml g14/g14-display.py g14/g14-network.py platform/Machine.qml platform/HyprLogic.js Theme.qml
       Ask.qml BottomLine.qml Page.qml ShellState.qml Logic.js RailLogic.js
       FolioQuickCenter.qml FolioAppearance.qml ThemePreview.qml qmldir shell.qml)
files=("${legacy_files[@]:0:${#legacy_files[@]}-2}"
       Dial.qml DotView.qml Numeral.qml Orbit.qml Picture.qml Plate.qml Words.qml
       FolioPowerDrawer.qml FolioPowerMenu.qml FolioWallpaper.qml KeySheet.qml TouchpadOsd.qml platform/System.qml
       FolioDashboard.qml FolioDashboardData.qml FolioDashboardMedia.qml FolioDashboardReadings.qml
       FolioObsidian.qml FolioQuickBluetooth.qml FolioQuickFocus.qml FolioSideSliders.qml
       FolioWifiPanel.qml LockFace.qml folio_obsidian.py folio_painel.py qmldir shell.qml)

panel_source() {
    local override="$repo/overrides/$1"
    if [[ -f "$override" ]]; then
        printf '%s\n' "$override"
    else
        printf '%s\n' "$repo/omarchy/folio-base/$1"
    fi
}

put_file() {
    local source=$1 destination=$2 temp
    temp=$(mktemp -- "${destination}.XXXXXX") || return
    if ! install -m 0644 -- "$source" "$temp" || ! mv -fT -- "$temp" "$destination"; then
        rm -f -- "$temp"
        return 1
    fi
}

service=desktop-shell-hypr.service
restart=no
if [[ "${2:-}" != "--no-restart" ]] && systemctl --user is-active --quiet "$service"; then
    restart=yes
fi

restart_bar() {
    if [[ "$restart" == yes ]]; then
        systemctl --user restart "$service" || return
        sleep 0.5
        systemctl --user is-active --quiet "$service"
    fi
}

restore_files() {
    local file restore_list=("${legacy_files[@]}")
    if [[ -f "$backup/changed-panels" ]]; then
        mapfile -t restore_list < "$backup/changed-panels"
    fi
    for file in "${restore_list[@]}"; do
        [[ " ${files[*]} " == *" $file "* ]] || return 1
        if [[ -e "$backup/files/$file" || -L "$backup/files/$file" ]]; then
            rm -f -- "$folio/$file" || return
            cp -a -- "$backup/files/$file" "$folio/$file" || return
        else
            rm -f -- "$folio/$file" || return
        fi
    done
    rmdir -- "$folio/g14" 2>/dev/null || true
}

[[ -d "$folio/platform" && ! -L "$folio" && ! -L "$folio/platform" ]] || {
    echo "Instalação G14 não encontrada em $folio" >&2
    exit 1
}
if [[ "$folio" -ef "$HOME/.config/quickshell/folio" || -L "$folio/g14" ]]; then
    echo "Os painéis precisam de um diretório próprio dentro do folio-hypr." >&2
    exit 1
fi
mkdir -p -- "$state"
exec 9>"$state/folio-panels.lock"
flock 9

case "${1:-}" in
    install)
        for tool in qs hyprctl python3 brightnessctl asusctl systemd-run ip nmcli; do
            command -v "$tool" >/dev/null || { echo "Falta o programa: $tool" >&2; exit 1; }
        done
        for file in "${files[@]}"; do
            [[ -f "$(panel_source "$file")" && ! -d "$folio/$file" ]] || {
                echo "Arquivo de painel inválido: $file" >&2
                exit 1
            }
        done

        backup=$(mktemp -d -- "$state/folio-panels-XXXXXXXX")
        mkdir -p -- "$backup/files/platform" "$backup/files/g14"
        for file in "${files[@]}"; do
            if [[ -e "$folio/$file" || -L "$folio/$file" ]]; then
                cp -a -- "$folio/$file" "$backup/files/$file"
            fi
        done
        printf '%s\n' "${files[@]}" > "$backup/changed-panels"
        touch -- "$backup/folio-panels-backup"
        trap 'rc=$?; if (( rc != 0 )); then
            restore_files && restart_bar || echo "Reversão automática incompleta." >&2
            echo "Backup dos painéis: $backup" >&2
        fi' EXIT

        mkdir -p -- "$folio/g14"
        # Install referenced types first and let TopLine load them last.
        for file in "${files[@]:1}" TopLine.qml; do
            put_file "$(panel_source "$file")" "$folio/$file"
        done
        restart_bar
        trap - EXIT
        echo "Backup dos painéis: $backup"
        ;;
    restore)
        backup=${2:?Indique o diretório do backup dos painéis.}
        [[ -f "$backup/folio-panels-backup" ]] || {
            echo "Backup dos painéis inválido: $backup" >&2
            exit 1
        }
        restore_files
        restart_bar
        echo "Painéis revertidos a partir de $backup"
        ;;
    *)
        echo "Uso: $0 install [--no-restart] | restore DIRETÓRIO" >&2
        exit 2
        ;;
esac
