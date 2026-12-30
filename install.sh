#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 )); then
    echo "Execute como Carlos, sem sudo antes do script." >&2
    exit 1
fi
for tool in Hyprland start-hyprland hyprctl qs swayidle swaylock wpctl brightnessctl grim vips wl-copy xdg-user-dir base64 python3 asusctl systemd-run flock; do
    command -v "$tool" >/dev/null || { echo "Falta o programa: $tool" >&2; exit 1; }
done
source_dir="$HOME/.config/quickshell/folio"
folio="$HOME/.config/quickshell/folio-hypr"
[[ -d "$source_dir/platform" && ! -L "$source_dir/platform" ]] || {
    echo "Folio atual não encontrado em $source_dir, ou platform é um link." >&2
    exit 1
}
if [[ "$source_dir" -ef "$folio" ]]; then
    echo "O Folio original e o da sessão G14 precisam de diretórios próprios." >&2
    exit 1
fi
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
state="$HOME/.local/state/g14-hypr-migration"
mkdir -p "$state" "$HOME/.config/quickshell" "$HOME/.config/hypr"
backup=$(mktemp -d -- "$state/install-XXXXXXXX")

if [[ -e "$folio" || -L "$folio" ]]; then
    mv -- "$folio" "$backup/folio-hypr"
fi
if [[ -e "$HOME/.config/quickshell/glyph-shot" ]]; then
    mv -- "$HOME/.config/quickshell/glyph-shot" "$backup/glyph-shot"
fi
mkdir -- "$folio"
cp -a -- "$source_dir/." "$folio"
cp -a -- "$script_dir/glyph-shot" "$HOME/.config/quickshell/glyph-shot"
base64 -d "$script_dir/glyph-shot/components/shaders/dots.frag.qsb.b64" > "$HOME/.config/quickshell/glyph-shot/components/shaders/dots.frag.qsb"
install -m 0644 "$script_dir/overrides/Theme.qml" "$HOME/.config/quickshell/folio-hypr/Theme.qml"
install -m 0644 "$script_dir/overrides/RingState.qml" "$HOME/.config/quickshell/folio-hypr/RingState.qml"
install -m 0644 "$script_dir/overrides/FolioPowerMenu.qml" "$HOME/.config/quickshell/folio-hypr/FolioPowerMenu.qml"
for name in Desktop Dress System Tray; do
    install -m 0644 "$script_dir/overrides/platform/$name.qml" "$HOME/.config/quickshell/folio-hypr/platform/$name.qml"
done

bash "$script_dir/scripts/folio-panels.sh" install --no-restart

if [[ -e "$HOME/.config/hypr/g14" ]]; then
    cp -a -- "$HOME/.config/hypr/g14" "$backup/g14-config"
fi
install -d "$HOME/.config/hypr/g14" "$HOME/.config/systemd/user"
bash "$script_dir/scripts/folio-appearance.sh"
install -m 0644 "$script_dir/hyprland.lua" "$HOME/.config/hypr/g14/hyprland.lua"
install -m 0755 "$script_dir/start.sh" "$HOME/.config/hypr/g14/start.sh"
install -m 0755 "$script_dir/idle.sh" "$HOME/.config/hypr/g14/idle.sh"
install -m 0755 "$script_dir/g14-hypr-session" "$HOME/.local/bin/g14-hypr-session"
install -m 0755 "$script_dir/desktop-menu-hypr" "$HOME/.local/bin/desktop-menu-hypr"
install -m 0644 "$script_dir/desktop-shell-hypr.service" "$HOME/.config/systemd/user/desktop-shell-hypr.service"
install -m 0644 "$script_dir/glyph-shot-hypr.service" "$HOME/.config/systemd/user/glyph-shot-hypr.service"
install -m 0644 "$script_dir/g14-hypr-idle.service" "$HOME/.config/systemd/user/g14-hypr-idle.service"
install -m 0644 "$script_dir/g14-display-watch.service" "$HOME/.config/systemd/user/g14-display-watch.service"

vault="$HOME/.config/systemd/user/desktop-shell.service.d/obsidian-vault.conf"
if [[ -f "$vault" ]]; then
    install -d "$HOME/.config/systemd/user/desktop-shell-hypr.service.d"
    install -m 0644 "$vault" "$HOME/.config/systemd/user/desktop-shell-hypr.service.d/obsidian-vault.conf"
fi
systemctl --user daemon-reload
sudo install -m 0644 "$script_dir/g14-hypr-amd.desktop" "$script_dir/g14-hypr-hdmi.desktop" /usr/share/wayland-sessions/
echo "Sessões de teste instaladas. O SwayFX e o Folio original continuam disponíveis."
echo "Escolha Hyprland G14 (AMD), ou Hyprland G14 (HDMI) com Standard/Hybrid."
echo "Após entrar no Hyprland, execute update.sh para instalar a visão geral Win+T."
echo "Cópia anterior, se existia: $backup"
