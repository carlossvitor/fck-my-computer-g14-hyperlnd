#!/usr/bin/env bash
set -euo pipefail

mode=${1:---full}
[[ "$mode" == "--full" || "$mode" == "--theme-only" ]] || {
    echo "Uso: bash install.sh [--full|--theme-only]" >&2
    exit 2
}
(( EUID != 0 )) || { echo "Execute sem sudo antes do script." >&2; exit 1; }
command -v omarchy >/dev/null || { echo "Omarchy não encontrado." >&2; exit 1; }
command -v base64 >/dev/null || { echo "base64 não encontrado." >&2; exit 1; }

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
package_dir=$(dirname -- "$script_dir")
theme_dir="$HOME/.config/omarchy/themes/folio"
backup="$HOME/.local/state/folio-omarchy/backups/$(date +%Y%m%d-%H%M%S)-$$"

if [[ "$mode" == "--full" ]]; then
    [[ -n "${OMARCHY_PATH:-}" && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || {
        echo "Execute --full dentro de uma sessão Omarchy/Hyprland. Para instalar só o tema, use --theme-only." >&2
        exit 1
    }
    [[ -f "$HOME/.config/quickshell/folio/shell.qml" ]] || {
        echo "A base do Folio não está em ~/.config/quickshell/folio." >&2
        exit 1
    }
    for tool in qs hyprctl hyprpm python3 grim vips wl-copy xdg-user-dir busctl; do
        command -v "$tool" >/dev/null || { echo "Falta o programa: $tool" >&2; exit 1; }
    done
    for file in "$HOME/.config/hypr/bindings.lua" "$HOME/.config/hypr/looknfeel.lua" "$HOME/.config/hypr/autostart.lua"; do
        [[ -f "$file" ]] || { echo "Configuração Omarchy não encontrada: $file" >&2; exit 1; }
    done
fi

mkdir -p "$backup" "$(dirname -- "$theme_dir")"
if [[ -d "$theme_dir" ]]; then
    cp -a -- "$theme_dir" "$backup/theme"
fi
mkdir -p "$theme_dir/backgrounds"
install -m 0644 "$script_dir/theme/colors.toml" "$theme_dir/colors.toml"
base64 -d "$script_dir/theme/backgrounds/folio.png.b64" > "$theme_dir/backgrounds/folio.png"
base64 -d "$script_dir/theme/preview.png.b64" > "$theme_dir/preview.png"

if [[ "$mode" == "--theme-only" ]]; then
    omarchy theme set folio
    echo "Tema Folio instalado. Ele está no seletor de temas do Omarchy."
    exit 0
fi

config_dir="$HOME/.config/quickshell"
folio_dest="$config_dir/folio-omarchy"
glyph_dest="$config_dir/glyph-shot-omarchy"
install -d "$config_dir" "$HOME/.config/systemd/user" "$HOME/.config/omarchy/folio"
for pair in "folio-omarchy:$folio_dest" "glyph-shot-omarchy:$glyph_dest"; do
    name=${pair%%:*}
    path=${pair#*:}
    if [[ -e "$path" ]]; then mv -- "$path" "$backup/$name"; fi
done
cp -a -- "$config_dir/folio" "$folio_dest"
cp -a -- "$package_dir/glyph-shot" "$glyph_dest"
base64 -d "$package_dir/glyph-shot/components/shaders/dots.frag.qsb.b64" > "$glyph_dest/components/shaders/dots.frag.qsb"
for name in Theme RingState FolioPowerMenu; do
    install -m 0644 "$package_dir/overrides/$name.qml" "$folio_dest/$name.qml"
done
for name in Desktop Dress System Tray; do
    install -m 0644 "$package_dir/overrides/platform/$name.qml" "$folio_dest/platform/$name.qml"
done

for name in folio-omarchy glyph-shot-omarchy; do
    unit="$HOME/.config/systemd/user/$name.service"
    if [[ -f "$unit" ]]; then cp -p -- "$unit" "$backup/$name.service"; fi
    install -m 0644 "$script_dir/$name.service" "$unit"
done
install -m 0755 "$script_dir/start.sh" "$HOME/.config/omarchy/folio/start.sh"

vault="$HOME/.config/systemd/user/desktop-shell.service.d/obsidian-vault.conf"
if [[ -f "$vault" ]]; then
    install -d "$HOME/.config/systemd/user/folio-omarchy.service.d"
    install -m 0644 "$vault" "$HOME/.config/systemd/user/folio-omarchy.service.d/obsidian-vault.conf"
fi

for name in bindings looknfeel autostart; do
    target="$HOME/.config/hypr/$name.lua"
    cp -p -- "$target" "$backup/$name.lua"
    python3 - "$script_dir/folio-$name.lua" "$target" <<'PY'
import pathlib, sys
source, target = map(pathlib.Path, sys.argv[1:])
block = source.read_text()
old = target.read_text()
begin, end = "-- BEGIN FOLIO OMARCHY", "-- END FOLIO OMARCHY"
if begin in old:
    a = old.index(begin)
    b = old.index(end, a) + len(end)
    updated = old[:a] + block.rstrip() + old[b:]
else:
    updated = old.rstrip() + "\n\n" + block
target.write_text(updated)
PY
done

systemctl --user daemon-reload
bash "$package_dir/install-overview.sh"
hyprctl reload
hyprctl configerrors
omarchy theme set folio

bash "$HOME/.config/omarchy/folio/start.sh"

# Omarchy keeps its panels, menus, notifications and lock screen running.
# Only its bar is hidden, so Folio can draw the bar without a duplicate.
bar_off="$HOME/.local/state/omarchy/toggles/bar-off"
if [[ ! -e "$bar_off" ]]; then
    install -d "$(dirname -- "$bar_off")"
    touch "$bar_off"
    touch "$HOME/.local/state/folio-omarchy/bar-was-visible"
fi
echo "Folio, Glyph e Win+T instalados no Omarchy. Backup: $backup"
