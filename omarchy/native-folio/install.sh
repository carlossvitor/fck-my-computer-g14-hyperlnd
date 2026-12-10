#!/usr/bin/env bash
set -euo pipefail

# Apply Folio's visual palette through Omarchy's own theme and bar.
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
omarchy_dir=$(dirname -- "$script_dir")
theme_dir="$HOME/.config/omarchy/themes/folio-native"
plugin_dir="$HOME/.config/omarchy/plugins/carlos.folio-views"
backup_dir="$HOME/.local/state/folio-native/backups/$(date +%Y%m%d-%H%M%S)"

for tool in omarchy omarchy-shell base64 systemctl; do
    command -v "$tool" >/dev/null || { echo "Falta o programa: $tool" >&2; exit 1; }
done
[[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || {
    echo "Execute dentro da sessão Omarchy/Hyprland." >&2
    exit 1
}

mkdir -p "$backup_dir" "$theme_dir/backgrounds" "$plugin_dir"
if [[ -f "$HOME/.config/omarchy/shell.json" ]]; then
    cp -p -- "$HOME/.config/omarchy/shell.json" "$backup_dir/shell.json"
fi
if [[ -f "$theme_dir/colors.toml" ]]; then
    cp -a -- "$theme_dir" "$backup_dir/theme"
fi
if [[ -f "$plugin_dir/manifest.json" ]]; then
    cp -a -- "$plugin_dir" "$backup_dir/plugin"
fi

install -m 0644 "$omarchy_dir/theme/colors.toml" "$theme_dir/colors.toml"
install -m 0644 "$script_dir/shell.bar.toml" "$theme_dir/shell.bar.toml"
install -m 0644 "$script_dir/shell.font.toml" "$theme_dir/shell.font.toml"
base64 -d "$omarchy_dir/theme/backgrounds/folio.png.b64" > "$theme_dir/backgrounds/folio.png"
base64 -d "$omarchy_dir/theme/preview.png.b64" > "$theme_dir/preview.png"
for file in manifest.json Service.qml DesktopView.qml ViewWidget.qml; do
    install -m 0644 "$script_dir/plugin/$file" "$plugin_dir/$file"
done
omarchy plugin validate "$plugin_dir"

# The old Folio integration has its own Quickshell instance and replacement bar.
systemctl --user disable --now folio-bar-reconcile.timer folio-bar-resync.path 2>/dev/null || true
systemctl --user stop folio-omarchy.service 2>/dev/null || true
omarchy plugin enable omarchy.bar
omarchy toggle bar off
omarchy theme set folio-native
omarchy-shell shell rescanPlugins
omarchy plugin enable carlos.folio-views

echo "Tema Folio Native aplicado: fundo animado e barra original do Omarchy."
echo "Backup de configuracoes anteriores: $backup_dir"
