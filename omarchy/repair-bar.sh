#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
target="$HOME/.config/systemd/user"
[[ -x "$HOME/.config/omarchy/folio/theme-bar.sh" ]] || {
    echo "Instale a barra Folio antes de executar este reparo." >&2
    exit 1
}
install -d "$target"
plugin_dest="$HOME/.config/omarchy/plugins/folio.empty-bar"
omarchy plugin validate "$script_dir/empty-bar"
install -d "$plugin_dest"
install -m 0644 "$script_dir/empty-bar/manifest.json" "$plugin_dest/manifest.json"
install -m 0644 "$script_dir/empty-bar/Bar.qml" "$plugin_dest/Bar.qml"
install -m 0755 "$script_dir/theme-bar.sh" "$HOME/.config/omarchy/folio/theme-bar.sh"
install -m 0644 "$script_dir/folio-bar-reconcile.service" "$target/folio-bar-reconcile.service"
install -m 0644 "$script_dir/folio-bar-reconcile.timer" "$target/folio-bar-reconcile.timer"
systemctl --user daemon-reload
systemctl --user enable --now folio-bar-reconcile.timer
rm -f -- "$HOME/.local/state/folio-omarchy/bar-failed-boot"
"$HOME/.config/omarchy/folio/theme-bar.sh"
echo "Barra Folio selecionada no shell do Omarchy."
