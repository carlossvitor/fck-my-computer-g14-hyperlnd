#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
case "${1:-}" in
    --panels-only) exec bash "$script_dir/scripts/folio-panels.sh" install ;;
    --restore-panels) exec bash "$script_dir/scripts/folio-panels.sh" restore "${2:-}" ;;
    "") ;;
    *) echo "Uso: $0 [--panels-only | --restore-panels DIRETÓRIO]" >&2; exit 2 ;;
esac
config="$HOME/.config/hypr/g14/hyprland.lua"
session="$HOME/.local/bin/g14-hypr-session"
desktop="$HOME/.config/quickshell/folio-hypr/platform/Desktop.qml"
tray="$HOME/.config/quickshell/folio-hypr/platform/Tray.qml"
ring="$HOME/.config/quickshell/folio-hypr/RingState.qml"
start="$HOME/.config/hypr/g14/start.sh"
idle="$HOME/.config/hypr/g14/idle.sh"
menu="$HOME/.local/bin/desktop-menu-hypr"
display_service="$HOME/.config/systemd/user/g14-display-watch.service"
shot="$HOME/.config/quickshell/glyph-shot"
shot_service="$HOME/.config/systemd/user/glyph-shot-hypr.service"
[[ -f "$config" && -f "$session" && -f "$desktop" && -f "$tray" && -f "$ring" && -f "$start" ]] || {
    echo "Sessão piloto não instalada. Execute install.sh primeiro." >&2
    exit 1
}
command -v start-hyprland >/dev/null || {
    echo "start-hyprland não encontrado no G14." >&2
    exit 1
}
for tool in qs grim vips wl-copy xdg-user-dir base64 python3 asusctl brightnessctl systemd-run flock; do
    command -v "$tool" >/dev/null || { echo "Falta o programa: $tool" >&2; exit 1; }
done
backup="$HOME/.local/state/g14-hypr-migration/update-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$backup"
cp -p -- "$config" "$backup/hyprland.lua"
cp -p -- "$session" "$backup/g14-hypr-session"
cp -p -- "$desktop" "$backup/Desktop.qml"
cp -p -- "$tray" "$backup/Tray.qml"
cp -p -- "$ring" "$backup/RingState.qml"
cp -p -- "$start" "$backup/start.sh"
for file in "$idle" "$menu" "$display_service"; do
    if [[ -f "$file" ]]; then cp -p -- "$file" "$backup/"; fi
done
if [[ -d "$shot" ]]; then mv -- "$shot" "$backup/glyph-shot"; fi
if [[ -f "$shot_service" ]]; then cp -p -- "$shot_service" "$backup/glyph-shot-hypr.service"; fi
cp -a -- "$script_dir/glyph-shot" "$shot"
base64 -d "$script_dir/glyph-shot/components/shaders/dots.frag.qsb.b64" > "$shot/components/shaders/dots.frag.qsb"
install -m 0644 "$script_dir/glyph-shot-hypr.service" "$shot_service"
install -m 0644 "$script_dir/g14-display-watch.service" "$display_service"
systemctl --user daemon-reload
bash "$script_dir/scripts/folio-appearance.sh"
install -m 0644 "$script_dir/hyprland.lua" "$config"
install -m 0755 "$script_dir/g14-hypr-session" "$session"
install -m 0755 "$script_dir/start.sh" "$start"
install -m 0755 "$script_dir/idle.sh" "$idle"
install -m 0755 "$script_dir/desktop-menu-hypr" "$menu"
install -m 0644 "$script_dir/overrides/platform/HyprLogic.js" "$(dirname "$desktop")/HyprLogic.js"
install -m 0644 "$script_dir/overrides/platform/Desktop.qml" "$desktop"
install -m 0644 "$script_dir/overrides/RingState.qml" "$ring"
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    if ! hyprctl reload; then
        cp -p -- "$backup/hyprland.lua" "$config"
        cp -p -- "$backup/Desktop.qml" "$desktop"
        cp -p -- "$backup/RingState.qml" "$ring"
        hyprctl reload || true
        echo "Configuração anterior restaurada. Backup: $backup" >&2
        exit 1
    fi
    hyprctl configerrors
fi
install -m 0644 "$script_dir/overrides/platform/Tray.qml" "$tray"
if systemctl --user is-active --quiet desktop-shell-hypr.service; then
    if ! systemctl --user restart desktop-shell-hypr.service; then
        cp -p -- "$backup/Desktop.qml" "$desktop"
        cp -p -- "$backup/RingState.qml" "$ring"
        cp -p -- "$backup/Tray.qml" "$tray"
        systemctl --user restart desktop-shell-hypr.service || true
        echo "Folio anterior restaurado. Backup: $backup" >&2
        exit 1
    fi
fi
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    systemctl --user reset-failed glyph-shot-hypr.service || true
    if ! systemctl --user restart glyph-shot-hypr.service; then
        echo "Espaçamento aplicado, mas a captura não iniciou. Veja: journalctl --user -u glyph-shot-hypr.service -n 30" >&2
        exit 1
    fi
    sleep 1
    if ! systemctl --user is-active --quiet glyph-shot-hypr.service; then
        echo "Espaçamento aplicado, mas a captura parou. Veja: journalctl --user -u glyph-shot-hypr.service -n 30" >&2
        exit 1
    fi
fi
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    bash "$script_dir/install-overview.sh"
fi
bash "$script_dir/scripts/folio-panels.sh" install
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    systemctl --user restart g14-hypr-idle.service g14-display-watch.service
fi
echo "Configuração atualizada. Saia e entre novamente para iniciar o Shiftray na bandeja."
echo "Backup: $backup"
