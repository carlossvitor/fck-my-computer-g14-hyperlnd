#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
target="$HOME/.config/hypr/bindings.lua"
[[ -f "$target" ]] || { echo "Configuração Omarchy não encontrada: $target" >&2; exit 1; }
backup="$HOME/.local/state/folio-omarchy/backups/bindings-$(date +%Y%m%d-%H%M%S)-$$.lua"
mkdir -p "$(dirname "$backup")"
cp -p -- "$target" "$backup"

python3 - "$script_dir/folio-bindings.lua" "$target" <<'PY'
import pathlib, sys
source, target = map(pathlib.Path, sys.argv[1:])
block = source.read_text().rstrip()
old = target.read_text()
begin, end = "-- BEGIN FOLIO OMARCHY", "-- END FOLIO OMARCHY"
if begin in old:
    a = old.index(begin)
    b = old.index(end, a) + len(end)
    updated = old[:a] + block + old[b:]
else:
    updated = old.rstrip() + "\n\n" + block + "\n"
target.write_text(updated)
PY

hyprctl reload
hyprctl configerrors
echo "Atalhos anteriores salvos em: $backup"
