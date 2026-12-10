#!/usr/bin/env bash
set -euo pipefail

mode=${1:---full}
[[ "$mode" == "--full" || "$mode" == "--with-bar" || "$mode" == "--theme-only" ]] || {
    echo "Uso: bash install.sh [--full|--with-bar|--theme-only]" >&2
    exit 2
}
(( EUID != 0 )) || { echo "Execute sem sudo antes do script." >&2; exit 1; }
command -v omarchy >/dev/null || { echo "Omarchy não encontrado." >&2; exit 1; }
command -v base64 >/dev/null || { echo "base64 não encontrado." >&2; exit 1; }

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
package_dir=$(dirname -- "$script_dir")
theme_dir="$HOME/.config/omarchy/themes/folio"
backup="$HOME/.local/state/folio-omarchy/backups/$(date +%Y%m%d-%H%M%S)-$$"

if [[ "$mode" != "--theme-only" ]]; then
    [[ -n "${OMARCHY_PATH:-}" && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || {
        echo "Execute $mode dentro de uma sessão Omarchy/Hyprland. Para instalar só o tema, use --theme-only." >&2
        exit 1
    }
    [[ -f "$script_dir/folio-base/shell.qml" ]] || {
        echo "A base do Folio não está no clone do GitHub." >&2
        exit 1
    }
    for tool in qs omarchy-shell flock systemctl sed jq; do
        command -v "$tool" >/dev/null || { echo "Falta o programa: $tool" >&2; exit 1; }
    done
fi
if [[ "$mode" == "--full" ]]; then
    for tool in hyprctl python3 grim vips wl-copy xdg-user-dir busctl; do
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
plugin_dest="$HOME/.config/omarchy/plugins/folio.empty-bar"
omarchy plugin validate "$script_dir/empty-bar"
install -d "$plugin_dest"
install -m 0644 "$script_dir/empty-bar/manifest.json" "$plugin_dest/manifest.json"
install -m 0644 "$script_dir/empty-bar/Bar.qml" "$plugin_dest/Bar.qml"
install -d "$config_dir" "$HOME/.config/systemd/user" "$HOME/.config/omarchy/folio" \
    "$HOME/.config/omarchy/hooks/theme-set.d" "$HOME/.config/omarchy/hooks/post-boot.d"
systemctl --user stop folio-omarchy.service 2>/dev/null || true
if [[ -e "$folio_dest" ]]; then mv -- "$folio_dest" "$backup/folio-omarchy"; fi
cp -a -- "$script_dir/folio-base" "$folio_dest"
for shader in "$folio_dest"/*.qsb.b64; do
    base64 -d "$shader" > "${shader%.b64}"
done
printf '{}\n' > "$folio_dest/who.json"
for name in Theme RingState FolioPowerMenu; do
    install -m 0644 "$package_dir/overrides/$name.qml" "$folio_dest/$name.qml"
done
for name in Desktop Dress System Tray; do
    install -m 0644 "$package_dir/overrides/platform/$name.qml" "$folio_dest/platform/$name.qml"
done
for qml in "$folio_dest"/*.qml "$folio_dest"/platform/*.qml; do
    sed -i 's@/quickshell/folio/@/quickshell/folio-omarchy/@g' "$qml"
done

unit="$HOME/.config/systemd/user/folio-omarchy.service"
if [[ -f "$unit" ]]; then cp -p -- "$unit" "$backup/folio-omarchy.service"; fi
install -m 0644 "$script_dir/folio-omarchy.service" "$unit"
install -m 0755 "$script_dir/theme-bar.sh" "$HOME/.config/omarchy/folio/theme-bar.sh"
install -m 0755 "$script_dir/folio-menu.sh" "$HOME/.config/omarchy/folio/menu.sh"
install -m 0755 "$script_dir/folio-bar-resync.sh" "$HOME/.config/omarchy/folio/bar-resync.sh"
for name in folio-bar-resync.path folio-bar-resync.service folio-bar-reconcile.timer folio-bar-reconcile.service; do
    target="$HOME/.config/systemd/user/$name"
    if [[ -f "$target" ]]; then cp -p -- "$target" "$backup/$name"; fi
    install -m 0644 "$script_dir/$name" "$target"
done
hook="$HOME/.config/omarchy/hooks/theme-set.d/folio-bar"
if [[ -f "$hook" ]]; then cp -p -- "$hook" "$backup/folio-bar-hook"; fi
install -m 0755 "$script_dir/theme-set-hook.sh" "$hook"
boot_hook="$HOME/.config/omarchy/hooks/post-boot.d/folio-bar"
if [[ -f "$boot_hook" ]]; then cp -p -- "$boot_hook" "$backup/folio-bar-post-boot-hook"; fi
install -m 0755 "$script_dir/theme-set-hook.sh" "$boot_hook"

systemctl --user daemon-reload
systemctl --user enable folio-bar-resync.path
systemctl --user restart folio-bar-resync.path
systemctl --user enable --now folio-bar-reconcile.timer
rm -f -- "$HOME/.local/state/folio-omarchy/bar-failed-boot"
if [[ "$mode" == "--with-bar" ]]; then
    omarchy theme set folio
    bash "$HOME/.config/omarchy/folio/theme-bar.sh"
    echo "A barra Folio agora acompanha o tema. Backup: $backup"
    exit 0
fi

glyph_dest="$config_dir/glyph-shot-omarchy"
if [[ -e "$glyph_dest" ]]; then mv -- "$glyph_dest" "$backup/glyph-shot-omarchy"; fi
cp -a -- "$package_dir/glyph-shot" "$glyph_dest"
base64 -d "$package_dir/glyph-shot/components/shaders/dots.frag.qsb.b64" > "$glyph_dest/components/shaders/dots.frag.qsb"
unit="$HOME/.config/systemd/user/glyph-shot-omarchy.service"
if [[ -f "$unit" ]]; then cp -p -- "$unit" "$backup/glyph-shot-omarchy.service"; fi
install -m 0644 "$script_dir/glyph-shot-omarchy.service" "$unit"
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
echo "Folio, Glyph e Win+T instalados no Omarchy. A barra acompanha o tema. Backup: $backup"
